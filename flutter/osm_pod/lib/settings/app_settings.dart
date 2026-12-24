import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../l10n/date_display.dart';

enum FolderOrderOption { name, date }

enum EpisodeOrderOption { name, date }

enum HapticIntensity { light, medium, strong }

enum AutoPlayOrder { newest, oldest, random }

/// 設定値。キーと既定値は Swift 版 `Services/AppSettings.swift` に合わせる。
/// 言語は [LanguageSettings]、プランは [PlanStore]、起動画面の2つは [StartupSettings] にある。
class AppSettings extends ChangeNotifier {
  AppSettings._(this._prefs, this._values);

  final SharedPreferencesAsync _prefs;
  final Map<String, Object?> _values;

  static const dateFormatKey = 'dateFormat';
  static const shakeRewindKey = 'shakeRewindSeconds';

  /// Flutter 版で足した設定（Swift 版に無い）。ネイティブの PlayerEngine も同じキーを読む。
  static const shakeRewindEnabledKey = 'shakeRewindEnabled';
  static const folderOrderKey = 'folderOrderOption';
  static const episodeOrderKey = 'episodeOrderOption';
  static const folderSortAscendingKey = 'folderSortAscending';
  static const episodeSortAscendingKey = 'episodeSortAscending';
  static const enableHapticKey = 'enableHapticFeedback';
  static const hapticIntensityKey = 'hapticIntensity';
  static const enableSoundKey = 'enableSoundFeedback';
  static const soundVolumeKey = 'soundVolume';
  static const folderExpansionStatesKey = 'folderExpansionStates';
  static const folderExpandedShowsKey = 'folderExpandedShows';
  static const skipPlayedEpisodesKey = 'skipPlayedEpisodes';
  static const hidePlayedEpisodesKey = 'hidePlayedEpisodes';
  static const autoPlayEnabledKey = 'autoPlayEnabled';
  static const autoPlayOrderKey = 'autoPlayOrder';
  static const autoPlayExcludedShowFeedURLsKey = 'autoPlayExcludedShowFeedURLs';
  static const randomModeEnabledKey = 'randomModeEnabled';
  static const lastPlayingEpisodeAudioURLKey = 'lastPlayingEpisodeAudioURL';
  static const cloudSyncEnabledKey = 'cloudSyncEnabled';
  static const lastCloudSyncDateKey = 'lastCloudSyncDate';
  static const developerModeEnabledKey = 'developerModeEnabled';
  static const developerModeEnabledAtKey = 'developerModeEnabledAt';

  /// シェイクの秒数の範囲（設定画面は 5 秒刻み）。
  static const shakeRewindRange = (min: 5.0, max: 180.0, step: 5.0);

  static const _boolKeys = [
    shakeRewindEnabledKey,
    folderSortAscendingKey,
    episodeSortAscendingKey,
    enableHapticKey,
    enableSoundKey,
    skipPlayedEpisodesKey,
    hidePlayedEpisodesKey,
    autoPlayEnabledKey,
    randomModeEnabledKey,
    cloudSyncEnabledKey,
    developerModeEnabledKey,
  ];
  static const _doubleKeys = [
    shakeRewindKey,
    soundVolumeKey,
    lastCloudSyncDateKey,
    developerModeEnabledAtKey,
  ];
  static const _stringKeys = [
    dateFormatKey,
    folderOrderKey,
    episodeOrderKey,
    hapticIntensityKey,
    autoPlayOrderKey,
    lastPlayingEpisodeAudioURLKey,
    folderExpansionStatesKey,
    folderExpandedShowsKey,
  ];
  static const _listKeys = [autoPlayExcludedShowFeedURLsKey];

  static Future<AppSettings> load(SharedPreferencesAsync prefs) async {
    final values = <String, Object?>{};
    for (final key in _boolKeys) {
      values[key] = await prefs.getBool(key);
    }
    for (final key in _doubleKeys) {
      values[key] = await prefs.getDouble(key);
    }
    for (final key in _stringKeys) {
      values[key] = await prefs.getString(key);
    }
    for (final key in _listKeys) {
      values[key] = await prefs.getStringList(key);
    }
    return AppSettings._(prefs, values);
  }

  /// 購入時の状態へ戻す（Swift `resetLibraryAndPreferences`）。この画面の設定と、
  /// もう使わない古いテーマのキーを消す。消すと各値は既定に戻る。
  static const legacyKeys = [
    'osmPod.colorTheme',
    'osmPod.rowStyle',
    'osmPod.sceneCustom',
    'osmPod.sceneR',
    'osmPod.sceneG',
    'osmPod.sceneB',
  ];

  Future<void> resetToDefaults() async {
    for (final key in [
      ..._boolKeys,
      ..._doubleKeys,
      ..._stringKeys,
      ..._listKeys,
      ...legacyKeys,
    ]) {
      _values[key] = null;
      await _prefs.remove(key);
    }
    notifyListeners();
  }

  void _set(String key, Object? value) {
    _values[key] = value;
    notifyListeners();
    switch (value) {
      case null:
        _prefs.remove(key);
      case bool v:
        _prefs.setBool(key, v);
      case double v:
        _prefs.setDouble(key, v);
      case String v:
        _prefs.setString(key, v);
      case List<String> v:
        _prefs.setStringList(key, v);
    }
  }

  bool _bool(String key, bool fallback) => _values[key] as bool? ?? fallback;

  T _enum<T extends Enum>(String key, List<T> values, T fallback) {
    final raw = _values[key] as String?;
    return values.where((v) => v.name == raw).firstOrNull ?? fallback;
  }

  DateFormatSetting get dateFormat =>
      DateFormatSetting.fromRaw(_values[dateFormatKey] as String?);
  set dateFormat(DateFormatSetting v) => _set(dateFormatKey, v.rawValue);

  /// 既定 15。0 以下の保存値も 15 として読む（Swift 版と同じ）。
  double get shakeRewindSeconds {
    final v = _values[shakeRewindKey] as double?;
    return v != null && v > 0 ? v : 15;
  }

  set shakeRewindSeconds(double v) => _set(
    shakeRewindKey,
    v.clamp(shakeRewindRange.min, shakeRewindRange.max).toDouble(),
  );

  /// シェイクで巻き戻すか。既定はオン（Swift 版と同じく振れば戻る）。
  bool get shakeRewindEnabled => _bool(shakeRewindEnabledKey, true);
  set shakeRewindEnabled(bool v) => _set(shakeRewindEnabledKey, v);

  /// サブフォルダの並び。古い値 `manual` は `name` として読む。ルートの並びは常に `sortOrder`。
  FolderOrderOption get folderOrderOption => _values[folderOrderKey] == 'manual'
      ? FolderOrderOption.name
      : _enum(folderOrderKey, FolderOrderOption.values, FolderOrderOption.name);
  set folderOrderOption(FolderOrderOption v) => _set(folderOrderKey, v.name);

  EpisodeOrderOption get episodeOrderOption => _enum(
    episodeOrderKey,
    EpisodeOrderOption.values,
    EpisodeOrderOption.date,
  );
  set episodeOrderOption(EpisodeOrderOption v) => _set(episodeOrderKey, v.name);

  bool get folderSortAscending => _bool(folderSortAscendingKey, true);
  set folderSortAscending(bool v) => _set(folderSortAscendingKey, v);

  bool get episodeSortAscending => _bool(episodeSortAscendingKey, true);
  set episodeSortAscending(bool v) => _set(episodeSortAscendingKey, v);

  bool get enableHapticFeedback => _bool(enableHapticKey, false);
  set enableHapticFeedback(bool v) => _set(enableHapticKey, v);

  HapticIntensity get hapticIntensity =>
      _enum(hapticIntensityKey, HapticIntensity.values, HapticIntensity.medium);
  set hapticIntensity(HapticIntensity v) => _set(hapticIntensityKey, v.name);

  bool get enableSoundFeedback => _bool(enableSoundKey, false);
  set enableSoundFeedback(bool v) => _set(enableSoundKey, v);

  double get soundVolume => _values[soundVolumeKey] as double? ?? 0.5;
  set soundVolume(double v) => _set(soundVolumeKey, v);

  bool get skipPlayedEpisodes => _bool(skipPlayedEpisodesKey, false);
  set skipPlayedEpisodes(bool v) => _set(skipPlayedEpisodesKey, v);

  bool get hidePlayedEpisodes => _bool(hidePlayedEpisodesKey, false);
  set hidePlayedEpisodes(bool v) => _set(hidePlayedEpisodesKey, v);

  bool get autoPlayEnabled => _bool(autoPlayEnabledKey, false);
  set autoPlayEnabled(bool v) => _set(autoPlayEnabledKey, v);

  AutoPlayOrder get autoPlayOrder =>
      _enum(autoPlayOrderKey, AutoPlayOrder.values, AutoPlayOrder.newest);
  set autoPlayOrder(AutoPlayOrder v) => _set(autoPlayOrderKey, v.name);

  Set<String> get autoPlayExcludedShowFeedURLs => {
    ...?_values[autoPlayExcludedShowFeedURLsKey] as List<String>?,
  };
  set autoPlayExcludedShowFeedURLs(Set<String> v) =>
      _set(autoPlayExcludedShowFeedURLsKey, v.toList());

  bool get randomModeEnabled => _bool(randomModeEnabledKey, false);
  set randomModeEnabled(bool v) => _set(randomModeEnabledKey, v);

  /// 最後に再生していたエピソード（終了後の復元用）。
  String? get lastPlayingEpisodeAudioURL =>
      _values[lastPlayingEpisodeAudioURLKey] as String?;
  set lastPlayingEpisodeAudioURL(String? v) =>
      _set(lastPlayingEpisodeAudioURLKey, v);

  /// iCloud 同期。既定オフ。
  bool get cloudSyncEnabled => _bool(cloudSyncEnabledKey, false);
  set cloudSyncEnabled(bool v) => _set(cloudSyncEnabledKey, v);

  /// 秒（1970 年起点）で保存する（Swift 版と同じ）。
  DateTime? get lastCloudSyncDate => _date(lastCloudSyncDateKey);
  set lastCloudSyncDate(DateTime? v) => _set(lastCloudSyncDateKey, _seconds(v));

  bool get developerModeEnabled => _bool(developerModeEnabledKey, false);
  set developerModeEnabled(bool v) => _set(developerModeEnabledKey, v);

  DateTime? get developerModeEnabledAt => _date(developerModeEnabledAtKey);
  set developerModeEnabledAt(DateTime? v) =>
      _set(developerModeEnabledAtKey, _seconds(v));

  DateTime? _date(String key) {
    final seconds = _values[key] as double?;
    return seconds == null
        ? null
        : DateTime.fromMillisecondsSinceEpoch(
            (seconds * 1000).round(),
            isUtc: true,
          );
  }

  static double? _seconds(DateTime? date) =>
      date == null ? null : date.millisecondsSinceEpoch / 1000;

  // ---- フォルダの開閉の記憶（Swift は辞書。ここでは同じキーに JSON で持つ） ----

  bool isFolderExpanded(String folderID, {required bool defaultValue}) =>
      _jsonMap(folderExpansionStatesKey)[folderID] as bool? ?? defaultValue;

  void setFolderExpanded(bool isExpanded, String folderID) =>
      _setJsonEntry(folderExpansionStatesKey, folderID, isExpanded);

  Set<String> expandedShowIDs(String folderID) => {
    ...?(_jsonMap(folderExpandedShowsKey)[folderID] as List?)?.cast<String>(),
  };

  void setExpandedShowIDs(Set<String> ids, String folderID) =>
      _setJsonEntry(folderExpandedShowsKey, folderID, ids.toList());

  Map<String, Object?> _jsonMap(String key) {
    final raw = _values[key] as String?;
    if (raw == null) return {};
    try {
      return (jsonDecode(raw) as Map).cast<String, Object?>();
    } on FormatException {
      return {};
    }
  }

  void _setJsonEntry(String key, String entry, Object value) {
    final map = _jsonMap(key)..[entry] = value;
    _set(key, jsonEncode(map));
  }
}

/// 起動画面の設定（Swift: `OsmStartupSettings`）。スタートアップをオフにすると、使い方もオフになる。
class StartupSettings extends ChangeNotifier {
  StartupSettings._(this._prefs, this._showStartup, this._showUsage);

  static const showStartupKey = 'showStartupScreen';
  static const showUsageKey = 'showUsageScreen';

  final SharedPreferencesAsync _prefs;
  bool _showStartup;
  bool _showUsage;

  static Future<StartupSettings> load(SharedPreferencesAsync prefs) async =>
      StartupSettings._(
        prefs,
        await prefs.getBool(showStartupKey) ?? true,
        await prefs.getBool(showUsageKey) ?? true,
      );

  bool get showStartup => _showStartup;
  bool get showUsage => _showUsage;

  set showStartup(bool value) {
    _showStartup = value;
    _prefs.setBool(showStartupKey, value);
    if (!value) {
      _showUsage = false;
      _prefs.setBool(showUsageKey, false);
    }
    notifyListeners();
  }

  set showUsage(bool value) {
    _showUsage = value;
    _prefs.setBool(showUsageKey, value);
    notifyListeners();
  }
}

/// 検索の同意（Swift: `ThirdPartyDataConsent`）。保存は符号付きの版番号:
/// `+currentVersion` = 同意、`-currentVersion` = 拒否、0 / 未設定 = 未決定。
class SearchConsent extends ChangeNotifier {
  SearchConsent._(this._prefs, this._stored);

  static const currentVersion = 1;
  static const storageKey = 'privacy.searchConsent.version';

  final SharedPreferencesAsync _prefs;
  int _stored;

  static Future<SearchConsent> load(SharedPreferencesAsync prefs) async =>
      SearchConsent._(prefs, await prefs.getInt(storageKey) ?? 0);

  bool get hasCurrentDecision => _stored.abs() == currentVersion;
  bool get isGranted => _stored == currentVersion;

  void grant() => _store(currentVersion);
  void deny() => _store(-currentVersion);

  void reset() {
    _stored = 0;
    _prefs.remove(storageKey);
    notifyListeners();
  }

  void _store(int value) {
    _stored = value;
    _prefs.setInt(storageKey, value);
    notifyListeners();
  }
}
