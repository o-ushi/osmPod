import 'package:flutter/foundation.dart';
import 'package:sqflite/sqflite.dart';

import '../l10n/app_language.dart';
import '../l10n/app_strings.dart';
import 'feed_url.dart';
import 'models.dart';
import 'plan_limits.dart';

/// 新しく入れるエピソード（id はまだ無い）。
class EpisodeDraft {
  const EpisodeDraft({
    required this.title,
    required this.audioURL,
    this.number,
    this.artworkURL,
    this.publishedAt,
    this.summary = '',
    this.sortOrder = 0,
    this.isNew = false,
    this.downloadedAudioPath,
  });

  final String title;
  final String audioURL;
  final int? number;
  final String? artworkURL;
  final DateTime? publishedAt;
  final String summary;
  final int sortOrder;
  final bool isNew;
  final String? downloadedAudioPath;
}

/// ライブラリ（番組・エピソード・フォルダ・ピン）の正。データベースの中身をメモリに持ち、
/// 書き換えはここの関数だけで行う（画面から SQL を書かない）。変わったら知らせる。
class LibraryStore extends ChangeNotifier {
  LibraryStore._(this._db);

  final Database _db;

  final _shows = <int, Show>{};
  final _episodes = <int, Episode>{};
  final _folders = <int, Folder>{};
  final _pins = <int, FavoriteFolderPin>{};

  /// フォルダ id → 入っている番組 id（入れた順）。
  final _folderShows = <int, List<int>>{};

  /// フォルダ id → フォルダ直下のエピソード id（入れた順）。
  final _folderEpisodes = <int, List<int>>{};

  static Future<LibraryStore> load(Database db) async {
    final store = LibraryStore._(db);
    await store._reload();
    return store;
  }

  Future<void> close() => _db.close();

  // ---------------------------------------------------------------- 読む

  Iterable<Show> get shows => _shows.values;
  Iterable<Episode> get episodes => _episodes.values;
  Iterable<Folder> get folders => _folders.values;

  int get showCount => _shows.length;
  int get folderCount => _folders.length;

  Show? show(int id) => _shows[id];
  Episode? episode(int id) => _episodes[id];
  Folder? folder(int id) => _folders[id];

  Show? showByFeedURL(String feedURL) {
    final key = FeedURL.normalize(feedURL);
    return _shows.values.where((s) => s.feedURL == key).firstOrNull;
  }

  Episode? episodeByAudioURL(String audioURL) =>
      _episodes.values.where((e) => e.audioURL == audioURL).firstOrNull;

  Set<String> get existingFeedURLs => {
    for (final s in _shows.values) s.feedURL,
  };

  /// ルートのフォルダ。並びは常に `sortOrder`（Swift `FolderReorderService.orderedRootFolders`）。
  List<Folder> get rootFolders =>
      _folders.values.where((f) => f.isRoot).toList()
        ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));

  /// 子フォルダ（並びは画面側の設定で並べる）。
  List<Folder> children(int folderId) =>
      _folders.values.where((f) => f.parentId == folderId).toList();

  List<Show> showsIn(int folderId) => [
    for (final id in _folderShows[folderId] ?? const <int>[]) ?_shows[id],
  ];

  List<Episode> episodesIn(int folderId) => [
    for (final id in _folderEpisodes[folderId] ?? const <int>[]) ?_episodes[id],
  ];

  List<Episode> episodesOfShow(int showId) =>
      _episodes.values.where((e) => e.showId == showId).toList();

  List<Folder> foldersOfShow(int showId) => [
    for (final MapEntry(key: folderId, value: ids) in _folderShows.entries)
      if (ids.contains(showId)) ?_folders[folderId],
  ];

  List<Folder> foldersOfEpisode(int episodeId) => [
    for (final MapEntry(key: folderId, value: ids) in _folderEpisodes.entries)
      if (ids.contains(episodeId)) ?_folders[folderId],
  ];

  /// そのフォルダを指しているピン（どの「お気に入り」に留められているか）。
  List<FavoriteFolderPin> pinsToTarget(int targetId) =>
      _pins.values.where((p) => p.targetId == targetId).toList();

  List<FavoriteFolderPin> pinsOfHost(int hostId) =>
      _pins.values.where((p) => p.hostId == hostId).toList()
        ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));

  // ---------------------------------------------------------------- フォルダ

  /// フォルダを作る。FREE の上限は [isPaid] とフォルダの総数（既定の3件も入る）で判定する。
  Future<Folder> createFolder({
    required String name,
    String iconName = 'folder',
    int? parentId,
    int? sortOrder,
    bool isFavoriteRoot = false,
    required bool isPaid,
    DateTime? createdAt,
  }) async {
    if (!PlanLimits.canCreateAnotherFolder(
      isPaid: isPaid,
      folderCount: folderCount,
    )) {
      throw const PlanLimitExceeded(PlanLimitKind.folderCreation);
    }
    final order = sortOrder ?? _nextRootSortOrder();
    final created = createdAt ?? DateTime.now();
    final id = await _db.insert('folders', {
      'name': name,
      'icon_name': iconName,
      'sort_order': order,
      'created_at': created.millisecondsSinceEpoch,
      'is_favorite_root': isFavoriteRoot ? 1 : 0,
      'parent_id': parentId,
    });
    final folder = Folder(
      id: id,
      name: name,
      iconName: iconName,
      sortOrder: order,
      createdAt: created,
      isFavoriteRoot: isFavoriteRoot,
      parentId: parentId,
    );
    _folders[id] = folder;
    notifyListeners();
    return folder;
  }

  int _nextRootSortOrder() {
    final orders = [
      for (final f in _folders.values)
        if (f.isRoot) f.sortOrder,
    ];
    return orders.isEmpty ? 0 : orders.reduce((a, b) => a > b ? a : b) + 1;
  }

  /// フォルダの項目（名前・アイコン・順序・印）を保存する。
  Future<void> saveFolder(Folder folder) async {
    await _db.update(
      'folders',
      {
        'name': folder.name,
        'icon_name': folder.iconName,
        'sort_order': folder.sortOrder,
        'is_favorite': folder.isFavorite ? 1 : 0,
        'is_new': folder.isNew ? 1 : 0,
        'is_favorite_root': folder.isFavoriteRoot ? 1 : 0,
        'parent_id': folder.parentId,
      },
      where: 'id = ?',
      whereArgs: [folder.id],
    );
    notifyListeners();
  }

  /// フォルダを消す。子フォルダ、そのフォルダが持つピン、番組・エピソードとのつながりも消える。
  /// 番組とエピソード自体は消えない。消えるフォルダを置き場にしていたピンの先は、⭐️ を外す
  /// （Swift `FavoriteFolderService.removePinsInvolving`）。
  Future<void> deleteFolder(int folderId) async {
    final doomed = _subtree(folderId);
    final unpinnedTargets = <Folder>[
      for (final pin in _pins.values)
        if (doomed.contains(pin.hostId) && !doomed.contains(pin.targetId))
          ?_folders[pin.targetId],
    ];
    await _db.transaction((txn) async {
      for (final target in unpinnedTargets) {
        await txn.update(
          'folders',
          {'is_favorite': 0},
          where: 'id = ?',
          whereArgs: [target.id],
        );
      }
      await txn.delete('folders', where: 'id = ?', whereArgs: [folderId]);
    });
    for (final target in unpinnedTargets) {
      target.isFavorite = false;
    }
    for (final id in doomed) {
      _folders.remove(id);
      _folderShows.remove(id);
      _folderEpisodes.remove(id);
    }
    _pins.removeWhere(
      (_, p) => doomed.contains(p.hostId) || doomed.contains(p.targetId),
    );
    notifyListeners();
  }

  Set<int> _subtree(int folderId) {
    final ids = {folderId};
    var grew = true;
    while (grew) {
      grew = false;
      for (final f in _folders.values) {
        if (f.parentId != null && ids.contains(f.parentId) && ids.add(f.id)) {
          grew = true;
        }
      }
    }
    return ids;
  }

  /// 初回だけ、既定のルートフォルダ3件を作る（Swift `DefaultLibrarySeed`）。
  /// フォルダが1件でもあれば何もしない。名前はそのときの表示言語の既定名。
  /// 既定フォルダは FREE の上限に関係なく作る（0件からの3件なので上限内）。
  Future<bool> seedDefaultFoldersIfEmpty(AppStrings strings) async {
    if (_folders.isNotEmpty) return false;
    final defaults = [
      (strings.defaultFolderFavorites, 'star', true),
      (strings.defaultFolderListenLater, 'clock', false),
      (strings.defaultFolderStudy, 'book.closed', false),
    ];
    for (final (i, (name, icon, isFavoriteRoot)) in defaults.indexed) {
      await createFolder(
        name: name,
        iconName: icon,
        sortOrder: i,
        isFavoriteRoot: isFavoriteRoot,
        isPaid: true,
      );
    }
    return true;
  }

  /// 「お気に入り」特別ルートか。フラグが無い古いデータ向けに、言語別の既定名でも判定する
  /// （Swift `FavoriteFolderService.isFavoriteLibrarySection`）。
  static bool isFavoriteLibrarySection(Folder folder) =>
      folder.isRoot &&
      (folder.isFavoriteRoot ||
          legacyFavoriteFolderNames.contains(folder.name));

  static final legacyFavoriteFolderNames = {
    for (final language in AppLanguage.values)
      AppStrings(language).defaultFolderFavorites,
  };

  // ---------------------------------------------------------------- 番組

  /// 番組を登録する。同じ feedURL の番組が既にあれば作らず、フォルダへのつながりだけ足して
  /// それを返す（Swift `PodcastShowRegistration.register`）。新しく作るときだけ FREE の上限を見る。
  Future<({Show show, bool created})> addShow({
    required String title,
    required String feedURL,
    String? artworkURL,
    bool isNew = false,
    int? folderId,
    required bool isPaid,
    DateTime? createdAt,
  }) async {
    final key = FeedURL.normalize(feedURL);
    final existing = showByFeedURL(key);
    if (existing != null) {
      if (folderId != null) await linkShowToFolder(existing.id, folderId);
      return (show: existing, created: false);
    }
    if (!PlanLimits.canRegisterAnotherShow(
      isPaid: isPaid,
      showCount: showCount,
    )) {
      throw const PlanLimitExceeded(PlanLimitKind.showRegistration);
    }
    final created = createdAt ?? DateTime.now();
    final id = await _db.insert('shows', {
      'title': title,
      'feed_url': key,
      'artwork_url': artworkURL,
      'created_at': created.millisecondsSinceEpoch,
      'is_new': isNew ? 1 : 0,
    });
    final show = Show(
      id: id,
      title: title,
      feedURL: key,
      artworkURL: artworkURL,
      createdAt: created,
      isNew: isNew,
    );
    _shows[id] = show;
    if (folderId != null) {
      await linkShowToFolder(id, folderId);
    } else {
      notifyListeners();
    }
    return (show: show, created: true);
  }

  Future<void> saveShow(Show show) async {
    await _db.update(
      'shows',
      {
        'title': show.title,
        'artwork_url': show.artworkURL,
        'is_new': show.isNew ? 1 : 0,
      },
      where: 'id = ?',
      whereArgs: [show.id],
    );
    notifyListeners();
  }

  Future<void> linkShowToFolder(int showId, int folderId) async {
    final ids = _folderShows.putIfAbsent(folderId, () => []);
    if (ids.contains(showId)) return;
    await _db.insert('folder_shows', {
      'folder_id': folderId,
      'show_id': showId,
      'position': ids.length,
    });
    ids.add(showId);
    notifyListeners();
  }

  Future<void> unlinkShowFromFolder(int showId, int folderId) async {
    await _db.delete(
      'folder_shows',
      where: 'folder_id = ? AND show_id = ?',
      whereArgs: [folderId, showId],
    );
    _folderShows[folderId]?.remove(showId);
    notifyListeners();
  }

  /// 番組を消す。エピソードも消える（フォルダへ入れたエピソードのつながりも）。
  Future<void> deleteShow(int showId) async {
    await _db.delete('shows', where: 'id = ?', whereArgs: [showId]);
    final episodeIds = {
      for (final e in _episodes.values)
        if (e.showId == showId) e.id,
    };
    _shows.remove(showId);
    _episodes.removeWhere((id, _) => episodeIds.contains(id));
    for (final ids in _folderShows.values) {
      ids.remove(showId);
    }
    for (final ids in _folderEpisodes.values) {
      ids.removeWhere(episodeIds.contains);
    }
    notifyListeners();
  }

  // ---------------------------------------------------------------- エピソード

  /// エピソードを入れる。audioURL は全体で一意なので、既にあるものは入れない（他番組のものも）。
  /// 入れたものを返す。
  Future<List<Episode>> insertEpisodes(
    int showId,
    Iterable<EpisodeDraft> drafts,
  ) async {
    final known = {for (final e in _episodes.values) e.audioURL};
    final inserted = <Episode>[];
    await _db.transaction((txn) async {
      for (final d in drafts) {
        if (!known.add(d.audioURL)) continue;
        final id = await txn.insert('episodes', {
          'show_id': showId,
          'number': d.number,
          'title': d.title,
          'audio_url': d.audioURL,
          'artwork_url': d.artworkURL,
          'published_at': d.publishedAt?.millisecondsSinceEpoch,
          'summary': d.summary,
          'sort_order': d.sortOrder,
          'is_new': d.isNew ? 1 : 0,
          'downloaded_audio_path': d.downloadedAudioPath,
        });
        inserted.add(
          Episode(
            id: id,
            showId: showId,
            number: d.number,
            title: d.title,
            audioURL: d.audioURL,
            artworkURL: d.artworkURL,
            publishedAt: d.publishedAt,
            summary: d.summary,
            sortOrder: d.sortOrder,
            isNew: d.isNew,
            downloadedAudioPath: d.downloadedAudioPath,
          ),
        );
      }
    });
    for (final e in inserted) {
      _episodes[e.id] = e;
    }
    if (inserted.isNotEmpty) notifyListeners();
    return inserted;
  }

  /// エピソードの項目を保存する。
  Future<void> saveEpisode(Episode episode) async {
    await _db.update(
      'episodes',
      _episodeColumns(episode),
      where: 'id = ?',
      whereArgs: [episode.id],
    );
    notifyListeners();
  }

  /// 何件かまとめて保存する（再生位置の定期保存など）。
  Future<void> saveEpisodes(Iterable<Episode> episodes) async {
    final batch = _db.batch();
    for (final e in episodes) {
      batch.update(
        'episodes',
        _episodeColumns(e),
        where: 'id = ?',
        whereArgs: [e.id],
      );
    }
    await batch.commit(noResult: true);
    notifyListeners();
  }

  static Map<String, Object?> _episodeColumns(Episode e) => {
    'number': e.number,
    'title': e.title,
    'artwork_url': e.artworkURL,
    'published_at': e.publishedAt?.millisecondsSinceEpoch,
    'summary': e.summary,
    'playback_position': e.playbackPosition,
    'total_duration': e.totalDuration,
    'sort_order': e.sortOrder,
    'is_played': e.isPlayed ? 1 : 0,
    'is_favorite': e.isFavorite ? 1 : 0,
    'is_new': e.isNew ? 1 : 0,
    'downloaded_audio_path': e.downloadedAudioPath,
  };

  Future<void> deleteEpisode(int episodeId) async {
    await _db.delete('episodes', where: 'id = ?', whereArgs: [episodeId]);
    _episodes.remove(episodeId);
    for (final ids in _folderEpisodes.values) {
      ids.remove(episodeId);
    }
    notifyListeners();
  }

  Future<void> linkEpisodeToFolder(int episodeId, int folderId) async {
    final ids = _folderEpisodes.putIfAbsent(folderId, () => []);
    if (ids.contains(episodeId)) return;
    await _db.insert('folder_episodes', {
      'folder_id': folderId,
      'episode_id': episodeId,
      'position': ids.length,
    });
    ids.add(episodeId);
    notifyListeners();
  }

  Future<void> unlinkEpisodeFromFolder(int episodeId, int folderId) async {
    await _db.delete(
      'folder_episodes',
      where: 'folder_id = ? AND episode_id = ?',
      whereArgs: [folderId, episodeId],
    );
    _folderEpisodes[folderId]?.remove(episodeId);
    notifyListeners();
  }

  // ---------------------------------------------------------------- ピン

  Future<FavoriteFolderPin> addPin({
    required int hostId,
    required int targetId,
  }) async {
    final order = pinsOfHost(hostId).length;
    final id = await _db.insert('favorite_folder_pins', {
      'sort_order': order,
      'host_id': hostId,
      'target_id': targetId,
    });
    final pin = FavoriteFolderPin(
      id: id,
      sortOrder: order,
      hostId: hostId,
      targetId: targetId,
    );
    _pins[id] = pin;
    notifyListeners();
    return pin;
  }

  Future<void> removePins({required int hostId, required int targetId}) async {
    await _db.delete(
      'favorite_folder_pins',
      where: 'host_id = ? AND target_id = ?',
      whereArgs: [hostId, targetId],
    );
    _pins.removeWhere((_, p) => p.hostId == hostId && p.targetId == targetId);
    notifyListeners();
  }

  /// エピソードを別の番組へ移す（重複番組をまとめるとき）。フォルダとのつながりはそのまま。
  Future<void> moveEpisodesToShow(Iterable<int> episodeIds, int showId) async {
    final ids = episodeIds.toList();
    if (ids.isEmpty) return;
    final batch = _db.batch();
    for (final id in ids) {
      batch.update(
        'episodes',
        {'show_id': showId},
        where: 'id = ?',
        whereArgs: [id],
      );
    }
    await batch.commit(noResult: true);
    for (final id in ids) {
      final e = _episodes[id];
      if (e == null) continue;
      _episodes[id] = Episode(
        id: e.id,
        showId: showId,
        number: e.number,
        title: e.title,
        audioURL: e.audioURL,
        artworkURL: e.artworkURL,
        publishedAt: e.publishedAt,
        summary: e.summary,
        playbackPosition: e.playbackPosition,
        totalDuration: e.totalDuration,
        sortOrder: e.sortOrder,
        isPlayed: e.isPlayed,
        isFavorite: e.isFavorite,
        isNew: e.isNew,
        downloadedAudioPath: e.downloadedAudioPath,
      );
    }
    notifyListeners();
  }

  /// ライブラリを全部消す（購入時の状態へ戻す）。既定フォルダは呼び出し側で入れ直す。
  Future<void> deleteEverything() async {
    await _db.transaction((txn) async {
      for (final table in const [
        'favorite_folder_pins',
        'folder_episodes',
        'folder_shows',
        'episodes',
        'shows',
        'folders',
      ]) {
        await txn.delete(table);
      }
    });
    _shows.clear();
    _episodes.clear();
    _folders.clear();
    _pins.clear();
    _folderShows.clear();
    _folderEpisodes.clear();
    notifyListeners();
  }

  // ---------------------------------------------------------------- 読み込み

  Future<void> _reload() async {
    _shows.clear();
    _episodes.clear();
    _folders.clear();
    _pins.clear();
    _folderShows.clear();
    _folderEpisodes.clear();
    DateTime date(Object? ms) =>
        DateTime.fromMillisecondsSinceEpoch(ms! as int);
    DateTime? optionalDate(Object? ms) => ms == null ? null : date(ms);
    bool flag(Object? v) => v == 1;

    for (final r in await _db.query('shows')) {
      final id = r['id']! as int;
      _shows[id] = Show(
        id: id,
        title: r['title']! as String,
        feedURL: r['feed_url']! as String,
        artworkURL: r['artwork_url'] as String?,
        createdAt: date(r['created_at']),
        isNew: flag(r['is_new']),
      );
    }
    for (final r in await _db.query('episodes')) {
      final id = r['id']! as int;
      _episodes[id] = Episode(
        id: id,
        showId: r['show_id']! as int,
        number: r['number'] as int?,
        title: r['title']! as String,
        audioURL: r['audio_url']! as String,
        artworkURL: r['artwork_url'] as String?,
        publishedAt: optionalDate(r['published_at']),
        summary: r['summary']! as String,
        playbackPosition: (r['playback_position']! as num).toDouble(),
        totalDuration: (r['total_duration']! as num).toDouble(),
        sortOrder: r['sort_order']! as int,
        isPlayed: flag(r['is_played']),
        isFavorite: flag(r['is_favorite']),
        isNew: flag(r['is_new']),
        downloadedAudioPath: r['downloaded_audio_path'] as String?,
      );
    }
    for (final r in await _db.query('folders')) {
      final id = r['id']! as int;
      _folders[id] = Folder(
        id: id,
        name: r['name']! as String,
        iconName: r['icon_name']! as String,
        sortOrder: r['sort_order']! as int,
        createdAt: date(r['created_at']),
        isFavorite: flag(r['is_favorite']),
        isNew: flag(r['is_new']),
        isFavoriteRoot: flag(r['is_favorite_root']),
        parentId: r['parent_id'] as int?,
      );
    }
    for (final r in await _db.query('folder_shows', orderBy: 'position')) {
      _folderShows
          .putIfAbsent(r['folder_id']! as int, () => [])
          .add(r['show_id']! as int);
    }
    for (final r in await _db.query('folder_episodes', orderBy: 'position')) {
      _folderEpisodes
          .putIfAbsent(r['folder_id']! as int, () => [])
          .add(r['episode_id']! as int);
    }
    for (final r in await _db.query('favorite_folder_pins')) {
      final id = r['id']! as int;
      _pins[id] = FavoriteFolderPin(
        id: id,
        sortOrder: r['sort_order']! as int,
        hostId: r['host_id']! as int,
        targetId: r['target_id']! as int,
      );
    }
  }
}
