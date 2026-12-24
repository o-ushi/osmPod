import '../l10n/app_strings.dart';
import 'feed_parser.dart';
import 'feed_url.dart';
import 'library_store.dart';
import 'models.dart';
import 'podcast_search.dart';

/// 入力された URL が使えない（Swift `RegistrationError.invalidURL`）。
class InvalidFeedURL implements Exception {
  const InvalidFeedURL();
}

/// 番組の登録。検索・RSS 直接入力・Google AI・共有の取り込みが、すべてここを通る
/// （Swift `PodcastShowRegistration`）。
///
/// - 同じ feedURL の番組が既にあれば、作らずに登録先フォルダへのつながりだけ足す（二重登録しない）。
/// - 新しく作るときだけ FREE の上限を見る（[PlanLimitExceeded]）。
/// - エピソードは新しい順に最初の [initialEpisodeImportLimit] 件。残りは番組の更新で入る。
class ShowRegistration {
  ShowRegistration({required this.store, required this.fetcher});

  final LibraryStore store;
  final FeedFetcher fetcher;

  static const initialEpisodeImportLimit = 50;

  Set<String> knownFeedURLs() => {for (final s in store.shows) s.feedURL};

  bool isRegistered(String? feedURL) =>
      feedURL != null && FeedURL.isRegistered(feedURL, knownFeedURLs());

  /// 検索結果から登録する。[parsedFeed] はプレビューで読んだものがあれば使い回す。
  Future<({Show show, bool created})> registerSearchResult(
    PodcastSearchResult result, {
    ParsedFeed? parsedFeed,
    required int? folderId,
    required bool isPaid,
    required AppStrings strings,
  }) async {
    final feedURL = result.feedUrl;
    if (feedURL == null || Uri.tryParse(feedURL) == null) {
      throw const InvalidFeedURL();
    }
    if (_existing(feedURL) case final existing?) {
      return _link(existing, folderId);
    }
    final feed = parsedFeed ?? await fetcher.fetch(feedURL);
    final title = feed.title.isEmpty
        ? (result.collectionName ?? strings.untitledShow)
        : feed.title;
    return _create(
      feedURL: feedURL,
      feed: feed,
      title: title,
      artworkURL: result.artworkUrl600 ?? feed.artworkURL,
      folderId: folderId,
      isPaid: isPaid,
      strings: strings,
    );
  }

  /// URL から登録する（RSS 直接入力・Google AI・共有）。題と画像は空なら RSS のものを使う。
  Future<({Show show, bool created})> registerFeedURL(
    String rawURL, {
    String? titleOverride,
    String? artworkOverride,
    ParsedFeed? parsedFeed,
    required int? folderId,
    required bool isPaid,
    required AppStrings strings,
  }) async {
    final feedURL = rawURL.trim();
    final uri = Uri.tryParse(feedURL);
    if (feedURL.isEmpty ||
        uri == null ||
        !(uri.scheme == 'http' || uri.scheme == 'https') ||
        uri.host.isEmpty) {
      throw const InvalidFeedURL();
    }
    if (_existing(feedURL) case final existing?) {
      return _link(existing, folderId);
    }
    final feed = parsedFeed ?? await fetcher.fetch(feedURL);
    final title = _nonEmpty(titleOverride) ?? feed.title;
    return _create(
      feedURL: feedURL,
      feed: feed,
      title: title.isEmpty ? strings.untitledShow : title,
      artworkURL: _nonEmpty(artworkOverride) ?? feed.artworkURL,
      folderId: folderId,
      isPaid: isPaid,
      strings: strings,
    );
  }

  Show? _existing(String feedURL) =>
      store.showByFeedURL(FeedURL.normalize(feedURL));

  Future<({Show show, bool created})> _link(Show show, int? folderId) async {
    if (folderId != null) await store.linkShowToFolder(show.id, folderId);
    return (show: show, created: false);
  }

  Future<({Show show, bool created})> _create({
    required String feedURL,
    required ParsedFeed feed,
    required String title,
    required String? artworkURL,
    required int? folderId,
    required bool isPaid,
    required AppStrings strings,
  }) async {
    // フィードを読んでいる間に、同じ番組が別の経路で入ったかもしれない（addShow がまとめて見る）。
    final added = await store.addShow(
      title: title,
      feedURL: feedURL,
      artworkURL: artworkURL,
      isNew: true,
      folderId: folderId,
      isPaid: isPaid,
    );
    if (!added.created) return added;
    await store.insertEpisodes(added.show.id, [
      for (final (index, item)
          in feed.episodes.take(initialEpisodeImportLimit).indexed)
        EpisodeDraft(
          title: strings.resolvedEpisodeTitle(item.title),
          audioURL: item.audioURL,
          number: item.number,
          artworkURL: item.artworkURL,
          publishedAt: item.publishedAt,
          summary: item.summary,
          sortOrder: index,
        ),
    ]);
    return added;
  }

  static String? _nonEmpty(String? s) {
    final t = s?.trim();
    return t == null || t.isEmpty ? null : t;
  }
}

/// プレビューに出す「最新の回」（日付が最も新しいもの。無ければ先頭）。
ParsedEpisode? latestEpisode(ParsedFeed feed) {
  if (feed.episodes.isEmpty) return null;
  ParsedEpisode? best;
  for (final e in feed.episodes) {
    if (best == null) {
      best = e;
      continue;
    }
    final a = e.publishedAt, b = best.publishedAt;
    if (a != null && (b == null || a.isAfter(b))) best = e;
  }
  return best;
}
