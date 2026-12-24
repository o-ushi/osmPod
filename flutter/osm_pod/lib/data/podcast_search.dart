import 'dart:convert';
import 'dart:math';

import 'package:http/http.dart' as http;

import '../l10n/app_language.dart';
import '../l10n/app_strings.dart';

/// iTunes Search API の1件（Swift `PodcastSearchResult`）。
class PodcastSearchResult {
  const PodcastSearchResult({
    this.trackId,
    this.collectionId,
    this.collectionName,
    this.artistName,
    this.artworkUrl600,
    this.feedUrl,
    this.primaryGenreName,
  });

  factory PodcastSearchResult.fromJson(Map<String, Object?> json) =>
      PodcastSearchResult(
        trackId: (json['trackId'] as num?)?.toInt(),
        collectionId: (json['collectionId'] as num?)?.toInt(),
        collectionName: json['collectionName'] as String?,
        artistName: json['artistName'] as String?,
        artworkUrl600: json['artworkUrl600'] as String?,
        feedUrl: json['feedUrl'] as String?,
        primaryGenreName: json['primaryGenreName'] as String?,
      );

  final int? trackId;
  final int? collectionId;
  final String? collectionName;
  final String? artistName;
  final String? artworkUrl600;
  final String? feedUrl;
  final String? primaryGenreName;

  int get id => trackId ?? collectionId ?? 0;

  @override
  bool operator ==(Object other) =>
      other is PodcastSearchResult &&
      other.id == id &&
      other.feedUrl == feedUrl;

  @override
  int get hashCode => Object.hash(id, feedUrl);
}

/// ムードのボタン（Swift `DiscoveryMood`）。
enum DiscoveryMood {
  english('globe'),
  business('briefcase'),
  news('newspaper'),
  comedy('face.smiling'),
  trueCrime('magnifyingglass'),
  relax('moon.zzz');

  const DiscoveryMood(this.symbol);

  final String symbol;

  String label(AppStrings s) => switch (this) {
    english => s.discoverMoodEnglish,
    business => s.discoverMoodBusiness,
    news => s.discoverMoodNews,
    comedy => s.discoverMoodComedy,
    trueCrime => s.discoverMoodTrueCrime,
    relax => s.discoverMoodRelax,
  };

  String searchTerm(AppLanguage language) => switch ((this, language)) {
    (english, AppLanguage.japanese) => '英語学習 ポッドキャスト',
    (english, AppLanguage.vietnamese) => 'podcast học tiếng Anh',
    (english, _) => 'english learning podcast',
    (business, AppLanguage.japanese) => 'ビジネス ポッドキャスト',
    (business, AppLanguage.vietnamese) => 'podcast kinh doanh',
    (business, _) => 'business podcast',
    (news, AppLanguage.japanese) => 'ニュース ポッドキャスト',
    (news, AppLanguage.vietnamese) => 'podcast tin tức',
    (news, _) => 'news podcast',
    (comedy, AppLanguage.japanese) => 'お笑い トーク ポッドキャスト',
    (comedy, AppLanguage.vietnamese) => 'podcast hài hước',
    (comedy, _) => 'comedy podcast',
    (trueCrime, AppLanguage.japanese) => '犯罪 ミステリー ポッドキャスト',
    (trueCrime, AppLanguage.vietnamese) => 'podcast tội phạm',
    (trueCrime, _) => 'true crime podcast',
    (relax, AppLanguage.japanese) => '眠れる リラックス ポッドキャスト',
    (relax, AppLanguage.vietnamese) => 'podcast thư giãn ngủ',
    (relax, _) => 'sleep relaxation podcast',
  };
}

/// 同意が無いのに検索しようとした（Swift `PodcastSearchConsentError`）。
class SearchConsentRequired implements Exception {
  const SearchConsentRequired();
}

/// 検索先の HTTP が 2xx 以外だった。
class PodcastSearchFailed implements Exception {
  const PodcastSearchFailed(this.detail);

  final String detail;

  @override
  String toString() => detail;
}

/// iTunes の検索・人気番組・関連番組（Swift `ITunesPodcastSearchService` と `RelatedShowsService`）。
/// 同意が無いときは、どれも送信せずに [SearchConsentRequired] を投げる。
class PodcastDirectory {
  PodcastDirectory({
    required this._isConsentGranted,
    http.Client? client,
    Uri? baseURL,
  }) : _client = client ?? http.Client(),
       _base = baseURL ?? Uri.parse('https://itunes.apple.com');

  final bool Function() _isConsentGranted;
  final http.Client _client;
  final Uri _base;

  void _requireConsent() {
    if (!_isConsentGranted()) throw const SearchConsentRequired();
  }

  Future<List<PodcastSearchResult>> search(
    String term, {
    required String country,
    int limit = 20,
  }) async {
    _requireConsent();
    final trimmed = term.trim();
    if (trimmed.isEmpty) return const [];
    final url = _base.replace(
      path: '/search',
      queryParameters: {
        'term': trimmed,
        'entity': 'podcast',
        'limit': '$limit',
        'country': country,
      },
    );
    return _results(await _getJson(url));
  }

  /// 人気番組（今日の1本の候補）。
  Future<List<PodcastSearchResult>> topPodcasts({
    required String country,
    int limit = 50,
  }) async {
    _requireConsent();
    final chart = await _getJson(
      _base.replace(path: '/$country/rss/toppodcasts/limit=$limit/json'),
    );
    final ids = _topChartIDs(chart);
    if (ids.isEmpty) return const [];
    return lookup(ids, country: country);
  }

  Future<List<PodcastSearchResult>> lookup(
    List<int> ids, {
    String country = 'us',
  }) async {
    _requireConsent();
    if (ids.isEmpty) return const [];
    final url = _base.replace(
      path: '/lookup',
      queryParameters: {
        'id': ids.join(','),
        'entity': 'podcast',
        'country': country,
      },
    );
    return _results(await _getJson(url))
        .where((r) => r.feedUrl != null)
        .toList();
  }

  /// ジャンル名と作者名で探した、似た番組（自分と登録済みは除く）。
  Future<List<PodcastSearchResult>> relatedShows(
    PodcastSearchResult result, {
    required String country,
    required Set<String> excludingFeedURLs,
    int limit = 6,
  }) async {
    final queries = [
      if (result.primaryGenreName?.trim() case final g? when g.isNotEmpty)
        '$g podcast',
      if (result.artistName?.trim() case final a? when a.isNotEmpty)
        '$a podcast',
    ];
    final byID = <int, PodcastSearchResult>{};
    for (final query in queries.take(2)) {
      final List<PodcastSearchResult> batch;
      try {
        batch = await search(query, country: country, limit: 15);
      } on Object {
        continue;
      }
      for (final candidate in batch) {
        final feed = candidate.feedUrl;
        if (feed == null || feed == result.feedUrl) continue;
        if (excludingFeedURLs.contains(feed)) continue;
        byID[candidate.id] = candidate;
      }
    }
    return byID.values.take(limit).toList();
  }

  Future<Object?> _getJson(Uri url) async {
    final response = await _client.get(url);
    if (response.statusCode < 200 || response.statusCode > 299) {
      throw PodcastSearchFailed('HTTP ${response.statusCode}');
    }
    return jsonDecode(utf8.decode(response.bodyBytes));
  }

  static List<PodcastSearchResult> _results(Object? json) {
    if (json is! Map<String, Object?>) return const [];
    final list = json['results'];
    if (list is! List) return const [];
    return [
      for (final item in list)
        if (item is Map<String, Object?>) PodcastSearchResult.fromJson(item),
    ];
  }

  static List<int> _topChartIDs(Object? json) {
    if (json is! Map<String, Object?>) return const [];
    final feed = json['feed'];
    if (feed is! Map<String, Object?>) return const [];
    final entry = feed['entry'];
    final entries = switch (entry) {
      final List<Object?> list => list,
      final Map<String, Object?> single => [single],
      _ => const <Object?>[],
    };
    return [
      for (final item in entries)
        if (item case {'id': {'attributes': {'im:id': final String id}}})
          ?int.tryParse(id),
    ];
  }
}

/// 今日の1本を選ぶ。登録済みでない候補を優先する（Swift `pickRandom`）。
PodcastSearchResult? pickTodayPick(
  List<PodcastSearchResult> pool,
  Set<String> knownFeedURLs, {
  Random? random,
}) {
  if (pool.isEmpty) return null;
  final candidates = pool
      .where((r) => r.feedUrl != null && !knownFeedURLs.contains(r.feedUrl))
      .toList();
  final source = candidates.isEmpty ? pool : candidates;
  return source[(random ?? Random()).nextInt(source.length)];
}

/// 文から http(s) の URL を取り出す。重複は1つにし、末尾の句読点は外す（Swift `RSSURLExtractor`）。
List<String> extractFeedURLs(String text) {
  final seen = <String>{};
  final ordered = <String>[];
  for (final match in _urlPattern.allMatches(text)) {
    var raw = match.group(0)!;
    raw = _trimEdges(raw);
    final uri = Uri.tryParse(raw);
    if (uri == null || uri.host.isEmpty) continue;
    final scheme = uri.scheme.toLowerCase();
    if (scheme != 'http' && scheme != 'https') continue;
    if (seen.add(raw)) ordered.add(raw);
  }
  return ordered;
}

// Swift の式に、全角の括弧・句読点・空白を足した（AI の答えは「（URL）、」のように続くことが多い）。
final _urlPattern = RegExp(r'''https?://[^\s\]\)"'<>（）「」『』【】、。，　]+''');
const _edgeChars = '.,;:!?）】」"\'';

String _trimEdges(String s) {
  var start = 0, end = s.length;
  while (start < end && _edgeChars.contains(s[start])) {
    start++;
  }
  while (end > start && _edgeChars.contains(s[end - 1])) {
    end--;
  }
  return s.substring(start, end);
}
