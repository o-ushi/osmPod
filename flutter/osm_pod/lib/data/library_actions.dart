import '../l10n/app_strings.dart';
import '../settings/app_settings.dart';
import 'library_sorting.dart';
import 'library_store.dart';
import 'models.dart';
import 'plan_limits.dart';

/// ライブラリ画面からの操作と、表示用の集計。正は Swift 版の
/// `FavoriteFolderService` / `FolderReorderService` / `ModelSorting` / `GroupSectionView` の各処理。
/// 書き換えは [LibraryStore] の関数だけを通す。
extension LibraryActions on LibraryStore {
  // ---------------------------------------------------------------- 表示用

  /// 「親 / 子」の道筋（Swift `Folder.displayPath`）。
  String displayPath(Folder folder) {
    final parent = folder.parentId == null
        ? null
        : this.folder(folder.parentId!);
    return parent == null
        ? folder.name
        : '${displayPath(parent)} / ${folder.name}';
  }

  /// 開閉の記憶のキー（Swift `folderStateID`）。名前が変わると記憶も変わるのは Swift と同じ。
  String folderStateID(Folder folder) =>
      '${displayPath(folder)}|${folder.createdAt.millisecondsSinceEpoch / 1000}';

  /// 番組に新着（🟢）があるか。Swift は `Show.isNew` に写して持つが、ここではその元
  /// （エピソードの `isNew`）から毎回数える（写しの同期処理を持たない）。
  bool showHasNew(int showId) => episodesOfShow(showId).any((e) => e.isNew);

  /// フォルダの下（子フォルダ・番組・直下のエピソード）に新着があるか（Swift `Folder.hasNewEpisodes`）。
  bool folderHasNew(int folderId) =>
      episodesIn(folderId).any((e) => e.isNew) ||
      showsIn(folderId).any((s) => showHasNew(s.id)) ||
      children(folderId).any((c) => folderHasNew(c.id));

  /// 途中まで聴いた回があるか（🟡）。
  static bool isInProgress(Episode e) => e.playbackPosition > 0 && !e.isPlayed;

  bool showHasInProgress(int showId) =>
      episodesOfShow(showId).any(isInProgress);

  /// フォルダ直下（直下のエピソードと、直下の番組）だけを見る。子フォルダは各行が自分で出す。
  bool folderHasDirectInProgress(int folderId) =>
      episodesIn(folderId).any(isInProgress) ||
      showsIn(folderId).any((s) => showHasInProgress(s.id));

  /// 番組の代表画像（Swift `Show.representativeArtworkURL`）。
  String? showArtwork(Show show, AppSettings settings) {
    if (_nonEmpty(show.artworkURL) case final url?) return url;
    for (final e in sortedEpisodesOfShow(show.id, settings)) {
      if (_nonEmpty(e.artworkURL) case final url?) return url;
    }
    return null;
  }

  /// フォルダの代表画像（Swift `Folder.representativeArtworkURL`）。
  String? folderArtwork(Folder folder, AppSettings settings) {
    for (final s in sortedShowsIn(folder.id, settings)) {
      if (_nonEmpty(s.artworkURL) case final url?) return url;
    }
    final oldestFirst = episodesIn(folder.id)
      ..sort((a, b) {
        final l = a.publishedAt?.millisecondsSinceEpoch ?? 0;
        final r = b.publishedAt?.millisecondsSinceEpoch ?? 0;
        return l.compareTo(r);
      });
    for (final e in oldestFirst) {
      if (_nonEmpty(e.artworkURL) case final url?) return url;
      if (_nonEmpty(show(e.showId)?.artworkURL) case final url?) return url;
    }
    for (final c in sortedChildren(folder.id, settings)) {
      if (folderArtwork(c, settings) case final url?) return url;
    }
    return null;
  }

  static String? _nonEmpty(String? s) {
    final t = s?.trim();
    return t == null || t.isEmpty ? null : t;
  }

  /// 再生済みを隠す設定の反映（Swift `filteredForLibraryDisplay`）。
  /// お気に入り（⭐️）の回は、再生済みでも隠さない（残しておきたいから⭐️を付けている。
  /// Swift 版は隠していた。2026-12-26 利用者の指示）。
  static List<Episode> visible(List<Episode> episodes, AppSettings settings) =>
      settings.hidePlayedEpisodes
      ? episodes.where((e) => !e.isPlayed || e.isFavorite).toList()
      : episodes;

  /// ルートから深さ優先に並べたフォルダ（Swift `[Folder].flattened`）。フォルダを選ぶ一覧に使う。
  List<({Folder folder, int depth})> flattenedFolders(AppSettings settings) {
    final out = <({Folder folder, int depth})>[];
    void walk(Folder f, int depth) {
      out.add((folder: f, depth: depth));
      for (final c in sortedChildren(f.id, settings)) {
        walk(c, depth + 1);
      }
    }

    for (final r in rootFolders) {
      walk(r, 0);
    }
    return out;
  }

  /// ライブラリの検索。題・概要・番組名に、大文字小文字を区別せず効く。
  /// 並びは新しい順、同じ日付は題の順（Swift `MainView` の `allEpisodes` の並び）。
  List<Episode> searchEpisodes(String query) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return const [];
    final hits = episodes.where((e) {
      if (e.title.toLowerCase().contains(q)) return true;
      if (e.summary.toLowerCase().contains(q)) return true;
      return show(e.showId)?.title.toLowerCase().contains(q) ?? false;
    }).toList();
    return sortNewestFirst(hits);
  }

  static List<Episode> sortNewestFirst(List<Episode> list) =>
      list..sort((a, b) {
        final l = a.publishedAt?.millisecondsSinceEpoch ?? -1;
        final r = b.publishedAt?.millisecondsSinceEpoch ?? -1;
        if (l != r) return r.compareTo(l);
        return a.title.compareTo(b.title);
      });

  // ---------------------------------------------------------------- お気に入り

  /// ルートの「お気に入り」フォルダ（無ければ作る）。Swift `ensureFavoriteRootFolder`。
  /// FREE の上限で作れないときは、Swift と同じく最初のルートを代わりに使う。
  Future<Folder> ensureFavoriteRootFolder({
    required bool isPaid,
    required AppStrings strings,
  }) async {
    final roots = rootFolders;
    if (roots.where((f) => f.isFavoriteRoot).firstOrNull case final f?) {
      return f;
    }
    final legacy = roots
        .where((f) => LibraryStore.legacyFavoriteFolderNames.contains(f.name))
        .firstOrNull;
    if (legacy != null) {
      legacy.isFavoriteRoot = true;
      await saveFolder(legacy);
      return legacy;
    }
    final canCreate = PlanLimits.canCreateAnotherFolder(
      isPaid: isPaid,
      folderCount: folderCount,
    );
    if (!canCreate && roots.isNotEmpty) return roots.first;
    return createFolder(
      name: strings.defaultFolderFavorites,
      iconName: 'star',
      isFavoriteRoot: true,
      isPaid: true,
    );
  }

  /// お気に入りに留めたフォルダ（並びはピンの順）。
  List<Folder> pinnedTargets(Folder host) => [
    for (final p in pinsOfHost(host.id)) ?folder(p.targetId),
  ];

  /// フォルダの⭐️を切り替える（お気に入りにショートカットを置く／外す）。
  Future<void> toggleFolderFavorite(
    Folder target, {
    required bool isPaid,
    required AppStrings strings,
  }) async {
    final host = await ensureFavoriteRootFolder(
      isPaid: isPaid,
      strings: strings,
    );
    if (host.id == target.id) return;
    if (target.isFavorite) {
      target.isFavorite = false;
      await removePins(hostId: host.id, targetId: target.id);
    } else {
      target.isFavorite = true;
      await addPin(hostId: host.id, targetId: target.id);
    }
    await saveFolder(target);
  }

  /// エピソードの⭐️を切り替える。付けるとお気に入りフォルダへ入り、外すと出る。
  Future<void> toggleEpisodeFavorite(
    Episode episode, {
    required bool isPaid,
    required AppStrings strings,
  }) async {
    episode.isFavorite = !episode.isFavorite;
    final host = await ensureFavoriteRootFolder(
      isPaid: isPaid,
      strings: strings,
    );
    if (episode.isFavorite) {
      await linkEpisodeToFolder(episode.id, host.id);
    } else {
      await unlinkEpisodeFromFolder(episode.id, host.id);
    }
    await saveEpisode(episode);
  }

  // ---------------------------------------------------------------- 並び替え・移動

  /// ルートのフォルダを1つ上／下へ（Swift `FolderReorderService.move`）。子フォルダは
  /// 名前か日付で並ぶので、動かせるのはルートだけ。
  bool canMoveRootFolder(Folder f, {required bool up}) {
    if (!f.isRoot) return false;
    final roots = rootFolders;
    final i = roots.indexWhere((r) => r.id == f.id);
    return up ? i > 0 : i >= 0 && i < roots.length - 1;
  }

  Future<void> moveRootFolder(Folder f, {required bool up}) async {
    if (!canMoveRootFolder(f, up: up)) return;
    final roots = rootFolders;
    final i = roots.indexWhere((r) => r.id == f.id);
    final j = up ? i - 1 : i + 1;
    roots[i] = roots[j];
    roots[j] = f;
    for (final (order, r) in roots.indexed) {
      if (r.sortOrder != order) {
        r.sortOrder = order;
        await saveFolder(r);
      }
    }
  }

  /// 番組をフォルダへ入れる（ドラッグ）。元のフォルダが分かっていれば、そこからは出す
  /// （Swift `moveShow`）。同じフォルダへ落としたら何もしない。
  Future<void> moveShow(
    int showId, {
    int? fromFolderId,
    required int toFolderId,
  }) async {
    if (fromFolderId == toFolderId) return;
    if (fromFolderId != null) await unlinkShowFromFolder(showId, fromFolderId);
    await linkShowToFolder(showId, toFolderId);
  }

  /// エピソードをフォルダへ入れる（ドラッグ）。フォルダ直下から持ってきたときは元から出す。
  /// 番組の回の一覧から持ってきたときは、入れるだけ。
  Future<void> moveEpisode(
    int episodeId, {
    int? fromFolderId,
    required int toFolderId,
  }) async {
    if (fromFolderId == toFolderId) return;
    if (fromFolderId != null) {
      await unlinkEpisodeFromFolder(episodeId, fromFolderId);
    }
    await linkEpisodeToFolder(episodeId, toFolderId);
  }

  /// 番組を、このフォルダから外す。どのフォルダにも残らなければ、番組（とその回）を消す。
  /// Swift は「フォルダから外す」で、他のフォルダに入っていても番組ごと消していた。
  /// 名前どおりの動きにし、一覧から見えなくなる番組だけを消す。
  Future<void> removeShowFromFolder(int showId, int folderId) async {
    await unlinkShowFromFolder(showId, folderId);
    if (foldersOfShow(showId).isEmpty) await deleteShow(showId);
  }

  /// 選んだエピソードが全部そのフォルダに入っていれば全部出し、そうでなければ足りないものを入れる
  /// （Swift `AddEpisodeToGroupSheet.toggleEpisodes`）。
  Future<void> toggleEpisodesInFolder(List<Episode> list, Folder target) async {
    final inFolder = episodesIn(target.id).map((e) => e.id).toSet();
    final allIn = list.isNotEmpty && list.every((e) => inFolder.contains(e.id));
    for (final e in list) {
      if (allIn) {
        await unlinkEpisodeFromFolder(e.id, target.id);
      } else if (!inFolder.contains(e.id)) {
        await linkEpisodeToFolder(e.id, target.id);
      }
    }
  }

  // ---------------------------------------------------------------- 再生の印

  /// 長押しで「再生済み」（Swift `markAsPlayedManually`）。
  Future<void> markPlayed(Episode e) async {
    e.isPlayed = true;
    e.isNew = false;
    await saveEpisode(e);
  }

  /// 長押しで「未再生」。次は最初から（Swift `markAsUnplayedManually`）。
  Future<void> markUnplayed(Episode e) async {
    e.isPlayed = false;
    e.playbackPosition = 0;
    await saveEpisode(e);
  }

  /// 行を押したら新着の印を消す（Swift `clearNewIndicator`）。
  Future<void> clearNew(Episode e) async {
    if (!e.isNew) return;
    e.isNew = false;
    await saveEpisode(e);
  }
}
