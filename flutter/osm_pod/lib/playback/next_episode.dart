import 'dart:math';

import '../data/library_sorting.dart';
import '../data/library_store.dart';
import '../data/models.dart';
import '../settings/app_settings.dart';

/// 次に鳴らすエピソードを選ぶ。終わったとき（自動）と「次へ」ボタンで同じものを使う
/// （Swift `enqueueNextEpisode` / `skipToNextEpisode` と、作業C の直し）。
///
/// - ランダム再生オン: 全番組の未再生からランダム（自動再生から外した番組を除く）。
/// - オフ: 今の番組の中で、ライブラリの並びの隣。再生した経路（フォルダ・検索・復元）に関係なく、
///   別の番組には飛ばない。`publishedAt` が無くても並びの位置で決める。
/// - その番組に次が無いときだけ、設定「別のエピソードを自動再生する」がオンなら、その選び方に任せる。
///   オフなら null（止まる）。
Episode? nextEpisode(
  LibraryStore store,
  AppSettings settings,
  Episode current, {
  Random? random,
}) {
  final rng = random ?? Random();
  if (settings.randomModeEnabled) {
    return randomModeNext(store, settings, current, rng);
  }
  return nextInShow(store, settings, current) ??
      globalAutoPlayNext(store, settings, current, rng);
}

/// 同じ番組の並びで隣（再生済みを飛ばす設定なら、再生済みを飛ばす）。
Episode? nextInShow(LibraryStore store, AppSettings settings, Episode current) {
  final ordered = store.sortedEpisodesOfShow(current.showId, settings);
  final index = ordered.indexWhere((e) => e.id == current.id);
  if (index < 0) return null;
  for (final e in ordered.skip(index + 1)) {
    if (!settings.skipPlayedEpisodes || !e.isPlayed) return e;
  }
  return null;
}

Episode? randomModeNext(
  LibraryStore store,
  AppSettings settings,
  Episode current,
  Random rng,
) {
  final excluded = settings.autoPlayExcludedShowFeedURLs;
  final candidates = [
    for (final show in store.shows)
      if (!excluded.contains(show.feedURL))
        for (final e in store.episodesOfShow(show.id))
          if (e.id != current.id && !e.isPlayed) e,
  ];
  if (candidates.isEmpty) return null;
  return candidates[rng.nextInt(candidates.length)];
}

/// 設定「別のエピソードを自動再生する」（Swift `globalAutoPlayNextEpisode`）。
/// 新着 → 途中 → 未再生 → 再生済みの順に、同じ番組を先に探す。
Episode? globalAutoPlayNext(
  LibraryStore store,
  AppSettings settings,
  Episode current,
  Random rng,
) {
  if (!settings.autoPlayEnabled) return null;
  final excluded = settings.autoPlayExcludedShowFeedURLs;
  final currentShow = store.show(current.showId);
  final sameShow = currentShow == null || excluded.contains(currentShow.feedURL)
      ? const <Episode>[]
      : [
          for (final e in store.episodesOfShow(current.showId))
            if (e.id != current.id) e,
        ];
  final others = [
    for (final show in store.shows)
      if (show.id != current.showId && !excluded.contains(show.feedURL))
        ...store.episodesOfShow(show.id),
  ];

  Episode? pick(List<Episode> list) {
    if (list.isEmpty) return null;
    int date(Episode e) => e.publishedAt?.millisecondsSinceEpoch ?? -(1 << 62);
    switch (settings.autoPlayOrder) {
      case AutoPlayOrder.newest:
        return list.reduce((a, b) => date(b) > date(a) ? b : a);
      case AutoPlayOrder.oldest:
        return list.reduce((a, b) => date(b) < date(a) ? b : a);
      case AutoPlayOrder.random:
        return list[rng.nextInt(list.length)];
    }
  }

  bool isNew(Episode e) => e.isNew;
  bool inProgress(Episode e) => e.playbackPosition > 0 && !e.isPlayed;
  bool unplayed(Episode e) =>
      !e.isPlayed && e.playbackPosition == 0 && !e.isNew;
  bool played(Episode e) => e.isPlayed;
  for (final test in [isNew, inProgress, unplayed, played]) {
    final found =
        pick(sameShow.where(test).toList()) ??
        pick(others.where(test).toList());
    if (found != null) return found;
  }
  return null;
}
