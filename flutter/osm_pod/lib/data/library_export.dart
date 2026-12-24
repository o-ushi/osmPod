import 'dart:convert';

/// 書き出し JSON `OsmPodLibraryExport`。正は Swift 版 `Models/LibraryExportModels.swift`。
/// 必須・省略可の区別も Swift の `Codable` と同じにする（Swift で読めない形を作らないため）。
class LibraryExport {
  LibraryExport({
    this.version = currentVersion,
    required this.exportedAt,
    required this.rootFolders,
    this.orphanShowFeedURLs = const [],
    this.showAssignments = const [],
    this.episodeStates = const [],
    this.settings,
  });

  static const currentVersion = 2;

  final int version;
  final DateTime exportedAt;
  final List<ExportedFolderBranch> rootFolders;
  final List<String> orphanShowFeedURLs;
  final List<ExportedShowAssignment> showAssignments;
  final List<ExportedEpisodeState> episodeStates;
  final ExportedSettings? settings;

  /// 版は見ない（Swift 版の取り込みも見ていない）。形が合わなければ [FormatException]。
  factory LibraryExport.fromJson(Object? json) {
    final m = _map(json);
    return LibraryExport(
      version: _req<int>(m, 'version'),
      exportedAt: ExportDate.parse(_req<String>(m, 'exportedAt')),
      rootFolders: _list(
        m,
        'rootFolders',
        ExportedFolderBranch.fromJson,
        required: true,
      ),
      orphanShowFeedURLs: _list(
        m,
        'orphanShowFeedURLs',
        (v) => _cast<String>(v, 'orphanShowFeedURLs'),
      ),
      showAssignments: _list(
        m,
        'showAssignments',
        ExportedShowAssignment.fromJson,
      ),
      episodeStates: _list(m, 'episodeStates', ExportedEpisodeState.fromJson),
      settings: m['settings'] == null
          ? null
          : ExportedSettings.fromJson(m['settings']),
    );
  }

  static LibraryExport decode(String text) =>
      LibraryExport.fromJson(jsonDecode(text));

  Map<String, Object?> toJson() => {
    'version': version,
    'exportedAt': ExportDate.format(exportedAt),
    'rootFolders': [for (final f in rootFolders) f.toJson()],
    'orphanShowFeedURLs': orphanShowFeedURLs,
    'showAssignments': [for (final a in showAssignments) a.toJson()],
    'episodeStates': [for (final s in episodeStates) s.toJson()],
    if (settings != null) 'settings': settings!.toJson(),
  };

  /// Swift 版と同じく、キーを並べて字下げした JSON。
  String encode() =>
      const JsonEncoder.withIndent('  ').convert(_sortKeys(toJson()));

  /// iCloud 用。Swift の同期と同じく、キーを並べて字下げしない（`.sortedKeys` だけ）。
  String encodeCompact() => jsonEncode(_sortKeys(toJson()));

  static Object? _sortKeys(Object? v) => switch (v) {
    Map<String, Object?> m => {
      for (final k in m.keys.toList()..sort()) k: _sortKeys(m[k]),
    },
    List l => [for (final e in l) _sortKeys(e)],
    _ => v,
  };
}

class ExportedFolderBranch {
  ExportedFolderBranch({
    required this.name,
    required this.iconName,
    required this.sortOrder,
    this.children = const [],
    this.assignedShowFeedURLs = const [],
    this.folderEpisodeRefs = const [],
  });

  final String name;
  final String iconName;
  final int sortOrder;
  final List<ExportedFolderBranch> children;
  final List<String> assignedShowFeedURLs;
  final List<ExportedFolderEpisodeRef> folderEpisodeRefs;

  factory ExportedFolderBranch.fromJson(Object? json) {
    final m = _map(json);
    return ExportedFolderBranch(
      name: _req(m, 'name'),
      iconName: _req(m, 'iconName'),
      sortOrder: _req(m, 'sortOrder'),
      children: _list(
        m,
        'children',
        ExportedFolderBranch.fromJson,
        required: true,
      ),
      assignedShowFeedURLs: _list(
        m,
        'assignedShowFeedURLs',
        (v) => _cast<String>(v, 'assignedShowFeedURLs'),
        required: true,
      ),
      folderEpisodeRefs: _list(
        m,
        'folderEpisodeRefs',
        ExportedFolderEpisodeRef.fromJson,
        required: true,
      ),
    );
  }

  Map<String, Object?> toJson() => {
    'name': name,
    'iconName': iconName,
    'sortOrder': sortOrder,
    'children': [for (final c in children) c.toJson()],
    'assignedShowFeedURLs': assignedShowFeedURLs,
    'folderEpisodeRefs': [for (final r in folderEpisodeRefs) r.toJson()],
  };
}

class ExportedFolderEpisodeRef {
  const ExportedFolderEpisodeRef({
    required this.showFeedURL,
    required this.audioURL,
  });

  final String showFeedURL;
  final String audioURL;

  factory ExportedFolderEpisodeRef.fromJson(Object? json) {
    final m = _map(json);
    return ExportedFolderEpisodeRef(
      showFeedURL: _req(m, 'showFeedURL'),
      audioURL: _req(m, 'audioURL'),
    );
  }

  Map<String, Object?> toJson() => {
    'showFeedURL': showFeedURL,
    'audioURL': audioURL,
  };
}

class ExportedShowAssignment {
  const ExportedShowAssignment({
    required this.feedURL,
    required this.pathFromRoot,
  });

  final String feedURL;
  final List<String> pathFromRoot;

  factory ExportedShowAssignment.fromJson(Object? json) {
    final m = _map(json);
    return ExportedShowAssignment(
      feedURL: _req(m, 'feedURL'),
      pathFromRoot: _list(
        m,
        'pathFromRoot',
        (v) => _cast<String>(v, 'pathFromRoot'),
        required: true,
      ),
    );
  }

  Map<String, Object?> toJson() => {
    'feedURL': feedURL,
    'pathFromRoot': pathFromRoot,
  };
}

class ExportedEpisodeState {
  const ExportedEpisodeState({
    required this.showFeedURL,
    required this.audioURL,
    required this.isPlayed,
    required this.playbackPosition,
    required this.totalDuration,
    required this.isNew,
    required this.isFavorite,
  });

  final String showFeedURL;
  final String audioURL;
  final bool isPlayed;
  final double playbackPosition;
  final double totalDuration;
  final bool isNew;
  final bool isFavorite;

  factory ExportedEpisodeState.fromJson(Object? json) {
    final m = _map(json);
    return ExportedEpisodeState(
      showFeedURL: _req(m, 'showFeedURL'),
      audioURL: _req(m, 'audioURL'),
      isPlayed: _req(m, 'isPlayed'),
      playbackPosition: _req<num>(m, 'playbackPosition').toDouble(),
      totalDuration: _req<num>(m, 'totalDuration').toDouble(),
      isNew: _req(m, 'isNew'),
      isFavorite: _req(m, 'isFavorite'),
    );
  }

  Map<String, Object?> toJson() => {
    'showFeedURL': showFeedURL,
    'audioURL': audioURL,
    'isPlayed': isPlayed,
    'playbackPosition': playbackPosition,
    'totalDuration': totalDuration,
    'isNew': isNew,
    'isFavorite': isFavorite,
  };
}

/// 書き出す設定。`hidePlayedEpisodes` だけ省略可（Swift と同じ）。
class ExportedSettings {
  const ExportedSettings({
    required this.language,
    required this.shakeRewindSeconds,
    required this.folderOrderOption,
    required this.episodeOrderOption,
    required this.folderSortAscending,
    required this.episodeSortAscending,
    required this.enableHapticFeedback,
    required this.hapticIntensity,
    required this.enableSoundFeedback,
    required this.soundVolume,
    required this.skipPlayedEpisodes,
    this.hidePlayedEpisodes,
  });

  final String language;
  final double shakeRewindSeconds;
  final String folderOrderOption;
  final String episodeOrderOption;
  final bool folderSortAscending;
  final bool episodeSortAscending;
  final bool enableHapticFeedback;
  final String hapticIntensity;
  final bool enableSoundFeedback;
  final double soundVolume;
  final bool skipPlayedEpisodes;
  final bool? hidePlayedEpisodes;

  factory ExportedSettings.fromJson(Object? json) {
    final m = _map(json);
    return ExportedSettings(
      language: _req(m, 'language'),
      shakeRewindSeconds: _req<num>(m, 'shakeRewindSeconds').toDouble(),
      folderOrderOption: _req(m, 'folderOrderOption'),
      episodeOrderOption: _req(m, 'episodeOrderOption'),
      folderSortAscending: _req(m, 'folderSortAscending'),
      episodeSortAscending: _req(m, 'episodeSortAscending'),
      enableHapticFeedback: _req(m, 'enableHapticFeedback'),
      hapticIntensity: _req(m, 'hapticIntensity'),
      enableSoundFeedback: _req(m, 'enableSoundFeedback'),
      soundVolume: _req<num>(m, 'soundVolume').toDouble(),
      skipPlayedEpisodes: _req(m, 'skipPlayedEpisodes'),
      hidePlayedEpisodes: m['hidePlayedEpisodes'] as bool?,
    );
  }

  Map<String, Object?> toJson() => {
    'language': language,
    'shakeRewindSeconds': shakeRewindSeconds,
    'folderOrderOption': folderOrderOption,
    'episodeOrderOption': episodeOrderOption,
    'folderSortAscending': folderSortAscending,
    'episodeSortAscending': episodeSortAscending,
    'enableHapticFeedback': enableHapticFeedback,
    'hapticIntensity': hapticIntensity,
    'enableSoundFeedback': enableSoundFeedback,
    'soundVolume': soundVolume,
    'skipPlayedEpisodes': skipPlayedEpisodes,
    if (hidePlayedEpisodes != null) 'hidePlayedEpisodes': hidePlayedEpisodes,
  };
}

/// 日時は ISO 8601、秒まで、UTC の `Z`。Swift の `.iso8601` は小数秒を読めないので書かない。
/// 読むときは小数秒やオフセット付きも受ける。
abstract final class ExportDate {
  static String format(DateTime date) {
    final u = date.toUtc();
    String two(int n) => n.toString().padLeft(2, '0');
    return '${u.year.toString().padLeft(4, '0')}-${two(u.month)}-${two(u.day)}'
        'T${two(u.hour)}:${two(u.minute)}:${two(u.second)}Z';
  }

  static DateTime parse(String text) {
    final ok = RegExp(
      r'^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}(\.\d+)?(Z|[+-]\d{2}:?\d{2})$',
    ).hasMatch(text);
    final date = ok ? DateTime.tryParse(text) : null;
    if (date == null) throw FormatException('exportedAt is not ISO 8601', text);
    return date.toUtc();
  }

  /// ファイル名用（Swift と同じく `:` を `-` に）。例 `osmPod-2026-12-23T09-48-00Z.json`。
  static String fileName(DateTime date) =>
      'osmPod-${format(date).replaceAll(':', '-')}.json';
}

Map<String, Object?> _map(Object? json) {
  if (json is Map<String, Object?>) return json;
  throw FormatException('expected an object', '$json');
}

T _req<T>(Map<String, Object?> m, String key) {
  final v = m[key];
  if (v is T) return v;
  throw FormatException('missing or invalid "$key"', '$v');
}

T _cast<T>(Object? v, String key) {
  if (v is T) return v;
  throw FormatException('invalid element in "$key"', '$v');
}

List<T> _list<T>(
  Map<String, Object?> m,
  String key,
  T Function(Object?) read, {
  bool required = false,
}) {
  final v = m[key];
  if (v == null && !required) return [];
  if (v is! List) throw FormatException('missing or invalid "$key"', '$v');
  return [for (final e in v) read(e)];
}
