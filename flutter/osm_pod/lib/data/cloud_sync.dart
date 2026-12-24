import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../l10n/app_strings.dart';
import '../settings/app_settings.dart';
import '../settings/language_settings.dart';
import '../settings/plan_store.dart';
import 'feed_parser.dart';
import 'library_export.dart';
import 'library_store.dart';
import 'library_transfer.dart';
import 'plan_limits.dart';

/// iCloud のキー値への窓口（`osm_pod/icloud`）。テストでは差し替える。
abstract class CloudKeyValueStore {
  Future<bool> isAvailable();

  /// 同期データと、送った時刻（2001年起点の秒。Swift `timeIntervalSinceReferenceDate`）。
  Future<({Uint8List? data, double timestamp})> read();
  Future<double> readTimestamp();
  Future<void> write(Uint8List data, double timestamp);
  Future<void> remove();

  /// 他の端末が同期データを変えた。
  Stream<void> get externalChanges;
}

class ChannelCloudKeyValueStore implements CloudKeyValueStore {
  static const _channel = MethodChannel('osm_pod/icloud');
  static const _events = EventChannel('osm_pod/icloud/changes');

  @override
  Future<bool> isAvailable() async =>
      await _channel.invokeMethod<bool>('isAvailable') ?? false;

  @override
  Future<({Uint8List? data, double timestamp})> read() async {
    final m = await _channel.invokeMapMethod<String, Object?>('read') ?? {};
    return (
      data: m['data'] as Uint8List?,
      timestamp: (m['timestamp'] as num?)?.toDouble() ?? 0,
    );
  }

  @override
  Future<double> readTimestamp() async =>
      (await _channel.invokeMethod<num>('readTimestamp'))?.toDouble() ?? 0;

  @override
  Future<void> write(Uint8List data, double timestamp) =>
      _channel.invokeMethod('write', {'data': data, 'timestamp': timestamp});

  @override
  Future<void> remove() => _channel.invokeMethod('remove');

  @override
  Stream<void> get externalChanges => _events.receiveBroadcastStream();
}

enum CloudSyncStatus { idle, uploading, downloading, unavailable, error }

/// iCloud 同期（Swift `ICloudSyncManager`）。同じキー・同じ JSON・同じ 1 MB の上限。
/// - 既定はオフ。オフの間は何も送らず、何も受けない。
/// - 起動時と前面に戻ったときに受け（相手の方が新しければ）、裏へ回ったときに送る。
/// - 送るのはライブラリの全部（フォルダ・番組の URL・再生の状態）。設定・ダウンロードした音声・
///   画像は送らない。
/// - 受けた分は足して合わせる（[LibraryTransfer.syncImport]）。消さない。
class CloudSync extends ChangeNotifier {
  CloudSync({
    required this._cloud,
    required this._store,
    required this._settings,
    required this._language,
    required this._plan,
    required this._fetcher,
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now;

  final CloudKeyValueStore _cloud;
  final LibraryStore _store;
  final AppSettings _settings;
  final LanguageSettings _language;
  final PlanStore _plan;
  final FeedFetcher _fetcher;
  final DateTime Function() _now;
  StreamSubscription<void>? _sub;

  /// iCloud の値 1 つの上限（Swift と同じく 1,000,000 バイト未満）。
  static const maxBytes = 1000000;

  /// 2001-01-01 UTC（Swift `Date.timeIntervalSinceReferenceDate` の起点）。
  static final referenceDate = DateTime.utc(2001);

  CloudSyncStatus _status = CloudSyncStatus.idle;
  CloudSyncStatus get status => _status;
  String? _errorMessage;
  String? get errorMessage => _errorMessage;
  bool get isWorking =>
      _status == CloudSyncStatus.uploading ||
      _status == CloudSyncStatus.downloading;

  bool? _isAvailable;

  /// iCloud にサインイン済みか（まだ見ていなければ null）。
  bool? get isAvailable => _isAvailable;

  bool get isEnabled => _settings.cloudSyncEnabled;
  set isEnabled(bool value) {
    _settings.cloudSyncEnabled = value;
    notifyListeners();
    if (value) unawaited(checkAvailability());
  }

  DateTime? get lastSyncDate => _settings.lastCloudSyncDate;

  static double secondsSinceReference(DateTime t) =>
      t.difference(referenceDate).inMicroseconds / 1e6;

  void _set(CloudSyncStatus status, [String? error]) {
    _status = status;
    _errorMessage = error;
    notifyListeners();
  }

  Future<bool> checkAvailability() async {
    try {
      _isAvailable = await _cloud.isAvailable();
    } on Object {
      _isAvailable = false;
    }
    notifyListeners();
    return _isAvailable!;
  }

  /// 起動時に一度。他の端末からの変更を受ける（Swift `startObserving`）。
  void startObserving() {
    _sub ??= _cloud.externalChanges.listen((_) {
      if (isEnabled && !isWorking) unawaited(_download());
    });
  }

  Future<bool> _ready() async {
    if (!isEnabled) return false;
    if (!await checkAvailability()) {
      _set(CloudSyncStatus.unavailable);
      return false;
    }
    return !isWorking;
  }

  Future<bool> _remoteIsNewer() async {
    final remote = await _cloud.readTimestamp();
    final last = lastSyncDate;
    final local = last == null ? 0.0 : secondsSinceReference(last);
    return remote > local;
  }

  /// 前面に戻ったとき（Swift `syncOnForeground`）。相手の方が新しければ受ける。
  Future<void> syncOnForeground() async {
    if (!await _ready()) return;
    if (await _remoteIsNewer()) await _download();
  }

  /// 裏へ回ったとき（Swift `syncToCloud`）。
  Future<void> syncToCloud() async {
    if (!await _ready()) return;
    await _upload();
  }

  /// 「今すぐ同期」（Swift `manualSync`）。相手の方が新しければ受け、そうでなければ送る。
  Future<void> manualSync() async {
    if (!await _ready()) return;
    if (await _remoteIsNewer()) {
      await _download();
    } else {
      await _upload();
    }
  }

  /// iCloud の同期データを全部消し、同期をオフにする（Swift `deleteCloudData`）。
  Future<void> deleteCloudData() async {
    await _cloud.remove();
    _settings.cloudSyncEnabled = false;
    _settings.lastCloudSyncDate = null;
    _set(CloudSyncStatus.idle);
  }

  /// 送る中身（テストで中身を確かめるため公開）。
  Uint8List buildPayload() {
    final export = LibraryTransfer.buildSyncPayload(
      store: _store,
      settings: _settings,
      language: _language.language,
      now: _now(),
    );
    return Uint8List.fromList(utf8.encode(export.encodeCompact()));
  }

  Future<void> _upload() async {
    _set(CloudSyncStatus.uploading);
    try {
      final data = buildPayload();
      if (data.length >= maxBytes) {
        _set(CloudSyncStatus.error, _strings.cloudSyncTooLarge(data.length));
        return;
      }
      final now = _now();
      await _cloud.write(data, secondsSinceReference(now));
      _settings.lastCloudSyncDate = now;
      _set(CloudSyncStatus.idle);
    } on Object catch (e) {
      _set(CloudSyncStatus.error, '$e');
    }
  }

  Future<void> _download() async {
    _set(CloudSyncStatus.downloading);
    try {
      final remote = await _cloud.read();
      final data = remote.data;
      if (data == null) {
        _set(CloudSyncStatus.idle);
        return;
      }
      await LibraryTransfer.syncImport(
        payload: LibraryExport.decode(utf8.decode(data)),
        store: _store,
        settings: _settings,
        strings: _strings,
        fetcher: _fetcher,
        isPaid: _plan.isPaid,
      );
      _settings.lastCloudSyncDate = _now();
      _set(CloudSyncStatus.idle);
    } on LibraryImportFeedException catch (e) {
      _set(CloudSyncStatus.error, e.message(_strings));
    } on PlanLimitExceeded catch (e) {
      _set(CloudSyncStatus.error, e.message(_strings));
    } on Object catch (e) {
      _set(CloudSyncStatus.error, '$e');
    }
  }

  AppStrings get _strings => _language.strings;

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }
}
