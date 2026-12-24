import '../settings/app_settings.dart';
import 'library_store.dart';
import 'models.dart';

/// 並びの規則。正は Swift 版 `Models/ModelSorting.swift` と `FolderReorderService`。
/// ライブラリ画面、書き出し、次のエピソード選びが同じものを使う。
abstract final class LibrarySorting {
  /// Swift の `localizedCaseInsensitiveCompare` の代わり（大文字小文字を区別しない比較）。
  static int compareNames(String a, String b) {
    final r = a.toLowerCase().compareTo(b.toLowerCase());
    return r != 0 ? r : a.compareTo(b);
  }

  /// フォルダ内の番組（`Folder.sortedShows`）。並びはフォルダの設定に従う。
  static List<Show> shows(Iterable<Show> shows, AppSettings settings) {
    final asc = settings.folderSortAscending;
    final list = shows.toList();
    switch (settings.folderOrderOption) {
      case FolderOrderOption.name:
        list.sort(
          (a, b) => asc
              ? compareNames(a.title, b.title)
              : compareNames(b.title, a.title),
        );
      case FolderOrderOption.date:
        list.sort(
          (a, b) => asc
              ? a.createdAt.compareTo(b.createdAt)
              : b.createdAt.compareTo(a.createdAt),
        );
    }
    return list;
  }

  /// エピソード（`Folder.sortedEpisodes` / `Show.sortedEpisodes`）。日付が無いものは最も新しい扱い。
  static List<Episode> episodes(
    Iterable<Episode> episodes,
    AppSettings settings,
  ) {
    final asc = settings.episodeSortAscending;
    final list = episodes.toList();
    switch (settings.episodeOrderOption) {
      case EpisodeOrderOption.name:
        list.sort(
          (a, b) => asc
              ? compareNames(a.title, b.title)
              : compareNames(b.title, a.title),
        );
      case EpisodeOrderOption.date:
        list.sort((a, b) {
          final l = a.publishedAt?.millisecondsSinceEpoch ?? _distantFuture;
          final r = b.publishedAt?.millisecondsSinceEpoch ?? _distantFuture;
          if (l != r) return asc ? l.compareTo(r) : r.compareTo(l);
          return compareNames(a.title, b.title);
        });
    }
    return list;
  }

  static const _distantFuture = 1 << 62;

  /// 子フォルダ（`Folder.sortedChildren`）。ルートは常に `sortOrder`（[LibraryStore.rootFolders]）。
  static List<Folder> children(Iterable<Folder> folders, AppSettings settings) {
    final asc = settings.folderSortAscending;
    final list = folders.toList();
    switch (settings.folderOrderOption) {
      case FolderOrderOption.name:
        list.sort(
          (a, b) =>
              asc ? compareNames(a.name, b.name) : compareNames(b.name, a.name),
        );
      case FolderOrderOption.date:
        list.sort(
          (a, b) => asc
              ? a.createdAt.compareTo(b.createdAt)
              : b.createdAt.compareTo(a.createdAt),
        );
    }
    return list;
  }
}

extension LibrarySortedViews on LibraryStore {
  List<Show> sortedShowsIn(int folderId, AppSettings settings) =>
      LibrarySorting.shows(showsIn(folderId), settings);

  List<Episode> sortedEpisodesIn(int folderId, AppSettings settings) =>
      LibrarySorting.episodes(episodesIn(folderId), settings);

  List<Episode> sortedEpisodesOfShow(int showId, AppSettings settings) =>
      LibrarySorting.episodes(episodesOfShow(showId), settings);

  List<Folder> sortedChildren(int folderId, AppSettings settings) =>
      LibrarySorting.children(children(folderId), settings);
}
