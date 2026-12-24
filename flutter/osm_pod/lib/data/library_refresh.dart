import 'package:flutter/foundation.dart';

import '../l10n/app_strings.dart';
import 'feed_parser.dart';
import 'library_store.dart';
import 'local_audio_url.dart';
import 'models.dart';

/// 全番組の更新結果（Swift `LibraryImportExportService.RefreshResult`）。
class RefreshResult {
  const RefreshResult({
    required this.refreshedShows,
    required this.updatedEpisodes,
    required this.addedEpisodes,
    required this.failedShows,
  });

  final int refreshedShows;
  final int updatedEpisodes;
  final int addedEpisodes;
  final int failedShows;

  String message(AppStrings s) => s.refreshResultMessage(
    shows: refreshedShows,
    updated: updatedEpisodes,
    added: addedEpisodes,
    failed: failedShows,
  );
}

/// 全番組のフィードを読み直す。「…」メニュー・引っ張って更新（Swift `refreshAllShows`）と、
/// 起動時・前面に戻ったとき・使っている間の自動の更新（Swift `FeedRefreshService`）が、同じこれを使う。
/// 同時に2回は走らせない: 走っている間に呼ばれたら、同じ結果を待つ。
///
/// 新しく入った回の新着（🟢）は、Swift の自動の更新と同じ決め方: その番組の既存の回で
/// いちばん新しい日付より後か、日付が無いなら新着。Swift の手動の更新は新着を付けていなかったが、
/// 2つの道で結果が変わらないよう、ここでは両方とも付ける。
///
/// Swift の引っ張って更新は、インジケータが消えると処理ごと取り消されて件数が 0 になる問題があり、
/// 回避していた。Dart の Future は取り消されないので、インジケータの終わりに関係なく最後まで走る。
class LibraryRefresher extends ChangeNotifier {
  LibraryRefresher(this._store, this._fetcher);

  final LibraryStore _store;
  final FeedFetcher _fetcher;
  Future<RefreshResult>? _running;

  bool get isRefreshing => _running != null;

  DateTime? _lastStartedAt;

  /// 自動の更新。前に始めてから [minimumInterval] 経っていなければ何もしない（Swift `refreshIfNeeded`）。
  /// 起動直後は 0、前面に戻ったときは 30 秒、使っている間の繰り返しは 600 秒。
  Future<RefreshResult?> refreshIfNeeded(
    AppStrings strings, {
    Duration minimumInterval = const Duration(seconds: 30),
    DateTime Function() now = DateTime.now,
  }) async {
    final last = _lastStartedAt;
    if (last != null && now().difference(last) < minimumInterval) return null;
    if (isRefreshing) return null;
    return refreshAll(strings, now: now);
  }

  Future<RefreshResult> refreshAll(
    AppStrings strings, {
    DateTime Function() now = DateTime.now,
  }) {
    if (_running case final running?) return running;
    _lastStartedAt = now();
    final run = _refresh(strings).whenComplete(() {
      _running = null;
      notifyListeners();
    });
    _running = run;
    notifyListeners();
    return run;
  }

  Future<RefreshResult> _refresh(AppStrings strings) async {
    var refreshed = 0, updated = 0, added = 0, failed = 0;
    for (final show in _store.shows.toList()) {
      // ローカル番組には読み直すフィードが無い。
      if (LocalAudioURL.isLocalShowFeedURL(show.feedURL)) continue;
      if (Uri.tryParse(show.feedURL) == null) {
        failed++;
        continue;
      }
      final ParsedFeed feed;
      try {
        feed = await _fetcher.fetch(show.feedURL);
      } on Object {
        failed++;
        continue;
      }
      if (_store.show(show.id) == null) continue; // 読んでいる間に消された
      refreshed++;

      // 題は利用者が直しているかもしれないので残す。画像だけフィードの最新にする。
      final artwork = feed.artworkURL?.trim();
      if (artwork != null && artwork.isNotEmpty && artwork != show.artworkURL) {
        show.artworkURL = artwork;
        await _store.saveShow(show);
      }

      final existing = {
        for (final e in _store.episodesOfShow(show.id)) e.audioURL: e,
      };
      final baseline = existing.values
          .map((e) => e.publishedAt)
          .nonNulls
          .fold<DateTime?>(null, (a, b) => a == null || b.isAfter(a) ? b : a);
      final changed = <Episode>[];
      final drafts = <EpisodeDraft>[];
      for (final (index, item) in feed.episodes.indexed) {
        final title = strings.resolvedEpisodeTitle(item.title);
        final itemArtwork = item.artworkURL?.trim();
        if (existing[item.audioURL] case final e?) {
          e
            ..number = item.number
            ..title = title
            ..publishedAt = item.publishedAt
            ..summary = item.summary
            ..sortOrder = index;
          if (itemArtwork != null && itemArtwork.isNotEmpty) {
            e.artworkURL = itemArtwork;
          }
          changed.add(e);
        } else {
          drafts.add(
            EpisodeDraft(
              title: title,
              audioURL: item.audioURL,
              number: item.number,
              artworkURL: item.artworkURL,
              publishedAt: item.publishedAt,
              summary: item.summary,
              sortOrder: index,
              isNew: isNewArrival(item.publishedAt, baseline),
            ),
          );
        }
      }
      if (changed.isNotEmpty) await _store.saveEpisodes(changed);
      updated += changed.length;
      added += (await _store.insertEpisodes(show.id, drafts)).length;
    }
    return RefreshResult(
      refreshedShows: refreshed,
      updatedEpisodes: updated,
      addedEpisodes: added,
      failedShows: failed,
    );
  }
}

/// 更新で入った回を新着にするか（Swift `shouldMarkAsNew`）。
bool isNewArrival(DateTime? publishedAt, DateTime? baseline) {
  if (publishedAt == null || baseline == null) return true;
  return publishedAt.isAfter(baseline);
}
