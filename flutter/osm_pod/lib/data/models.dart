/// ライブラリのデータ。項目は Swift 版のモデル（`Models/Show.swift` / `Episode.swift` / `Group.swift`）に合わせる。
/// 関係（番組⇔フォルダ、エピソード⇔フォルダ、親子、ピン）は [LibraryStore] が id で持つ。
library;

class Show {
  Show({
    required this.id,
    required this.title,
    required this.feedURL,
    this.artworkURL,
    required this.createdAt,
    this.isNew = false,
  });

  final int id;
  String title;

  /// 一意。番組の識別子（RSS の URL、またはローカル番組の `local://` など）。
  final String feedURL;
  String? artworkURL;
  final DateTime createdAt;
  bool isNew;
}

class Episode {
  Episode({
    required this.id,
    required this.showId,
    this.number,
    required this.title,
    required this.audioURL,
    this.artworkURL,
    this.publishedAt,
    this.summary = '',
    this.playbackPosition = 0,
    this.totalDuration = 0,
    this.sortOrder = 0,
    this.isPlayed = false,
    this.isFavorite = false,
    this.isNew = false,
    this.downloadedAudioPath,
  });

  final int id;
  final int showId;
  int? number;
  String title;

  /// 一意（番組をまたいでも二重にしない）。
  final String audioURL;
  String? artworkURL;
  DateTime? publishedAt;
  String summary;

  /// 秒。
  double playbackPosition;

  /// 秒。
  double totalDuration;
  int sortOrder;
  bool isPlayed;
  bool isFavorite;
  bool isNew;
  String? downloadedAudioPath;
}

class Folder {
  Folder({
    required this.id,
    required this.name,
    this.iconName = 'folder',
    this.sortOrder = 0,
    required this.createdAt,
    this.isFavorite = false,
    this.isNew = false,
    this.isFavoriteRoot = false,
    this.parentId,
  });

  final int id;
  String name;
  String iconName;
  int sortOrder;
  final DateTime createdAt;

  /// お気に入りへピン留めされているか（⭐️）。
  bool isFavorite;
  bool isNew;

  /// 「お気に入り」特別ルートか。表示名は言語で変わるので、名前ではなくこれで識別する。
  bool isFavoriteRoot;
  int? parentId;

  bool get isRoot => parentId == null;
}

/// 「お気に入り」フォルダから別フォルダへのショートカット。
class FavoriteFolderPin {
  FavoriteFolderPin({
    required this.id,
    required this.sortOrder,
    required this.hostId,
    required this.targetId,
  });

  final int id;
  int sortOrder;
  final int hostId;
  final int targetId;
}
