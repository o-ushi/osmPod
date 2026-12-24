import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'library_store.dart';
import 'models.dart';

/// 端末内に置いたファイルの場所（ダウンロード・取り込んだコピー）を、今の場所で引き直す。
///
/// 保存しているのは絶対パス（Swift 版と同じ）。アプリを入れ直す・更新すると、アプリの入れ物の
/// 場所が変わり、古いパスでは見つからなくなる。`Application Support/` から後ろは変わらないので、
/// 今の `Application Support` に付け直して探す。見つからなければ null。
String? resolveStoredFilePath(String? stored, {String? supportDirectory}) {
  if (stored == null || stored.isEmpty) return null;
  if (File(stored).existsSync()) return stored;
  final support = supportDirectory ?? EpisodeDownloads.supportDirectoryCache;
  if (support == null) return null;
  const marker = '/Library/Application Support/';
  final i = stored.indexOf(marker);
  if (i < 0) return null;
  final rebased = p.join(support, stored.substring(i + marker.length));
  return File(rebased).existsSync() ? rebased : null;
}

/// エピソードのダウンロード（Swift `EpisodeDownloadService`）。
/// 置き場所は `Application Support/EpisodeDownloads`、名前は URL から作る（Swift と同じ）。
/// 再生はダウンロード済みのファイルを先に使う（[NowPlaying.playableURL]）。
class EpisodeDownloads extends ChangeNotifier {
  EpisodeDownloads(
    this._store, {
    http.Client? client,
    Future<String> Function()? supportDirectory,
  }) : _client = client ?? http.Client(),
       _supportDirectory = supportDirectory ?? _defaultSupportDirectory;

  final LibraryStore _store;
  final http.Client _client;
  final Future<String> Function() _supportDirectory;

  /// 起動時に一度読んでおく（パスの引き直しを同期で行うため）。
  static String? supportDirectoryCache;

  static Future<String> _defaultSupportDirectory() async =>
      (await getApplicationSupportDirectory()).path;

  /// 起動時に呼ぶ。
  Future<void> prepare() async {
    supportDirectoryCache = await _supportDirectory();
  }

  final _progress = <int, double?>{};

  bool isDownloading(Episode e) => _progress.containsKey(e.id);

  /// 0〜1。大きさが分からないときは null。
  double? progress(Episode e) => _progress[e.id];

  bool isDownloaded(Episode e) =>
      resolveStoredFilePath(e.downloadedAudioPath) != null;

  /// ネットの音声だけダウンロードできる（ローカルファイルは端末にある）。
  static bool canDownload(Episode e) {
    final uri = Uri.tryParse(e.audioURL.trim());
    return uri != null && (uri.isScheme('http') || uri.isScheme('https'));
  }

  Future<void> toggle(Episode e) => isDownloaded(e) ? remove(e) : download(e);

  /// 落とし終えてから名前を付け替える（途中で失敗しても、半端なファイルを再生しない）。
  Future<void> download(Episode e) async {
    if (isDownloading(e)) return;
    if (!canDownload(e)) throw const DownloadException.invalidSourceURL();
    _progress[e.id] = null;
    notifyListeners();
    File? partial;
    try {
      final dir = Directory(
        p.join(await _supportDirectory(), 'EpisodeDownloads'),
      );
      await dir.create(recursive: true);
      final destination = File(p.join(dir.path, safeFileName(e.audioURL)));
      partial = File('${destination.path}.part');
      final response = await _client.send(
        http.Request('GET', Uri.parse(e.audioURL.trim())),
      );
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw DownloadException.http(response.statusCode);
      }
      final total = response.contentLength;
      var received = 0;
      var lastNotified = 0.0;
      final sink = partial.openWrite();
      try {
        await for (final chunk in response.stream) {
          sink.add(chunk);
          received += chunk.length;
          if (total != null && total > 0) {
            final value = received / total;
            // 1% ごとに知らせる（行が作り直されすぎないように）。
            if (value - lastNotified >= 0.01 || value >= 1) {
              lastNotified = value;
              _progress[e.id] = value;
              notifyListeners();
            }
          }
        }
      } finally {
        await sink.close();
      }
      if (await destination.exists()) await destination.delete();
      await partial.rename(destination.path);
      partial = null;
      // 消されていたら保存しない（ファイルも片付ける）。
      final current = _store.episode(e.id);
      if (current == null) {
        await destination.delete();
        return;
      }
      current.downloadedAudioPath = destination.path;
      await _store.saveEpisode(current);
    } finally {
      if (partial != null && await partial.exists()) await partial.delete();
      _progress.remove(e.id);
      notifyListeners();
    }
  }

  Future<void> remove(Episode e) async {
    final path = resolveStoredFilePath(e.downloadedAudioPath);
    if (path != null) await File(path).delete();
    e.downloadedAudioPath = null;
    await _store.saveEpisode(e);
    notifyListeners();
  }

  /// URL からファイル名を作る（Swift `localStorageURL(for:)` と同じ置き換え）。
  /// ただし URL に `?` などが付くと、名前の末尾が `.m4a_f=1` のようになり、iOS が音声と分からず
  /// 開けない（シミュレータで確かめた）。Swift 版と違い、元の拡張子を末尾にもう一度付ける。
  static String safeFileName(String url) {
    final base = url
        .replaceAll('https://', '')
        .replaceAll('http://', '')
        .replaceAll('/', '_')
        .replaceAll('?', '_')
        .replaceAll('&', '_');
    final ext = p.extension(Uri.tryParse(url)?.path ?? '');
    if (ext.length < 2 || ext.length > 6 || base.endsWith(ext)) return base;
    return '$base$ext';
  }
}

class DownloadException implements Exception {
  const DownloadException.invalidSourceURL() : statusCode = null;
  const DownloadException.http(this.statusCode);

  final int? statusCode;

  @override
  String toString() => statusCode == null
      ? 'DownloadException(invalid URL)'
      : 'DownloadException(HTTP $statusCode)';
}
