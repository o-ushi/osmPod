import '../settings/app_settings.dart';
import 'library_store.dart';
import 'local_audio_url.dart';
import 'models.dart';

/// 題が同じ番組のまとまり。古い順。
class DuplicateShowGroup {
  const DuplicateShowGroup(this.title, this.shows);

  final String title;
  final List<Show> shows;
}

class ShowMergeResult {
  const ShowMergeResult({
    required this.keptShowTitle,
    required this.removedShowCount,
    required this.movedEpisodeCount,
    required this.removedDuplicateEpisodeCount,
  });

  final String keptShowTitle;
  final int removedShowCount;
  final int movedEpisodeCount;
  final int removedDuplicateEpisodeCount;
}

/// 重複した番組をまとめる。正は Swift 版 `ShowDuplicateMergeService`。
class ShowMerge {
  ShowMerge(this.store, this.settings, {this.deleteBookmark});

  final LibraryStore store;
  final AppSettings settings;

  /// ブックマークを消す（ローカル番組をまとめたとき）。
  final Future<void> Function(String key)? deleteBookmark;

  /// 題が同じ番組が2件以上あるまとまり。題の順。
  static List<DuplicateShowGroup> duplicateGroups(Iterable<Show> shows) {
    final grouped = <String, List<Show>>{};
    for (final s in shows) {
      grouped.putIfAbsent(s.title, () => []).add(s);
    }
    final groups = [
      for (final e in grouped.entries)
        if (e.value.length > 1)
          DuplicateShowGroup(
            e.key,
            e.value..sort((a, b) => a.createdAt.compareTo(b.createdAt)),
          ),
    ];
    groups.sort(
      (a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()),
    );
    return groups;
  }

  Future<List<ShowMergeResult>> mergeAll() async {
    final results = <ShowMergeResult>[];
    for (final g in duplicateGroups(store.shows)) {
      if (await mergeShows(g.shows) case final r?) results.add(r);
    }
    return results;
  }

  /// 回の多い番組（同じなら古い番組）を残し、ほかの回を移す。同じ音声・同じ中身の回は重ねず、
  /// 再生位置・再生済み・お気に入りなどを残すほうへ寄せる。
  Future<ShowMergeResult?> mergeShows(List<Show> shows) async {
    if (shows.length < 2) return null;
    final sorted = [...shows]
      ..sort((a, b) {
        final ca = store.episodesOfShow(a.id).length;
        final cb = store.episodesOfShow(b.id).length;
        if (ca != cb) return cb.compareTo(ca);
        return a.createdAt.compareTo(b.createdAt);
      });
    final keeper = sorted.first;
    final duplicates = sorted.skip(1).toList();

    final keeperEpisodes = store.episodesOfShow(keeper.id);
    final audioURLs = {for (final e in keeperEpisodes) e.audioURL};
    final contentKeys = {for (final e in keeperEpisodes) _contentKey(e): e};
    var moved = 0;
    var removedEpisodes = 0;
    final removedFeedURLs = <String>[];
    final toMove = <int>[];
    final touched = <Episode>{};

    for (final dup in duplicates) {
      removedFeedURLs.add(dup.feedURL);
      for (final e in store.episodesOfShow(dup.id)) {
        final key = _contentKey(e);
        if (audioURLs.contains(e.audioURL)) {
          await _deleteEpisodeBookmark(e);
          removedEpisodes++;
          continue;
        }
        if (contentKeys[key] case final existing?) {
          _mergeState(e, existing);
          touched.add(existing);
          await _deleteEpisodeBookmark(e);
          removedEpisodes++;
          continue;
        }
        toMove.add(e.id);
        audioURLs.add(e.audioURL);
        contentKeys[key] = e;
        moved++;
      }
    }
    if (touched.isNotEmpty) await store.saveEpisodes(touched);
    await store.moveEpisodesToShow(toMove, keeper.id);
    for (final dup in duplicates) {
      // 移さなかった回は番組と一緒に消える。フォルダとのつながりも消える。
      await store.deleteShow(dup.id);
      if (dup.feedURL.startsWith(LocalAudioURL.folderPrefix)) {
        await deleteBookmark?.call(
          dup.feedURL.substring(LocalAudioURL.folderPrefix.length),
        );
      }
    }
    await _normalizeSortOrders(keeper.id);
    _reconcileExclusions(removedFeedURLs, keeper.feedURL);
    return ShowMergeResult(
      keptShowTitle: keeper.title,
      removedShowCount: duplicates.length,
      movedEpisodeCount: moved,
      removedDuplicateEpisodeCount: removedEpisodes,
    );
  }

  static String _contentKey(Episode e) {
    final url = e.audioURL;
    if (url.startsWith(LocalAudioURL.folderPrefix)) {
      return 'file:${url.split('/').last.toLowerCase()}';
    }
    if (url.startsWith(LocalAudioURL.filePrefix)) {
      return 'title:${e.title.trim().toLowerCase()}';
    }
    return 'url:$url';
  }

  static void _mergeState(Episode from, Episode into) {
    if (from.playbackPosition > into.playbackPosition) {
      into.playbackPosition = from.playbackPosition;
    }
    if (from.isPlayed) into.isPlayed = true;
    if (from.isFavorite) into.isFavorite = true;
    if (from.totalDuration > into.totalDuration) {
      into.totalDuration = from.totalDuration;
    }
    into.downloadedAudioPath ??= from.downloadedAudioPath;
  }

  Future<void> _normalizeSortOrders(int showId) async {
    final ordered = store.episodesOfShow(showId)
      ..sort((a, b) {
        final da = a.publishedAt ?? DateTime.utc(1);
        final db = b.publishedAt ?? DateTime.utc(1);
        if (da != db) return da.compareTo(db);
        return a.title.toLowerCase().compareTo(b.title.toLowerCase());
      });
    for (final (i, e) in ordered.indexed) {
      e.sortOrder = i;
    }
    await store.saveEpisodes(ordered);
  }

  void _reconcileExclusions(List<String> removed, String keeperFeedURL) {
    final excluded = {...settings.autoPlayExcludedShowFeedURLs};
    final stay = excluded.any(removed.contains);
    excluded.removeAll(removed);
    if (stay) excluded.add(keeperFeedURL);
    settings.autoPlayExcludedShowFeedURLs = excluded;
  }

  Future<void> _deleteEpisodeBookmark(Episode e) async {
    if (LocalAudioRef.parse(e.audioURL) case BookmarkedLocalFile(
      :final bookmarkKey,
    )) {
      await deleteBookmark?.call(bookmarkKey);
    }
  }
}
