import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:xml/xml.dart';

import '../l10n/app_strings.dart';

/// RSS を読んだ結果。正は Swift 版 `FeedParserService` / `ParsedFeed`。
class ParsedFeed {
  const ParsedFeed({
    required this.title,
    this.artworkURL,
    required this.episodes,
  });

  final String title;
  final String? artworkURL;
  final List<ParsedEpisode> episodes;
}

class ParsedEpisode {
  const ParsedEpisode({
    required this.title,
    required this.audioURL,
    this.artworkURL,
    this.publishedAt,
    this.summary = '',
    this.number,
  });

  final String title;
  final String audioURL;
  final String? artworkURL;
  final DateTime? publishedAt;
  final String summary;
  final int? number;
}

enum FeedParseErrorKind {
  invalidURL,
  httpError,
  networkError,
  malformedXML,
  invalidXML,
  missingChannelTitle,
}

class FeedParseException implements Exception {
  const FeedParseException(this.kind, {this.statusCode, this.cause});

  final FeedParseErrorKind kind;
  final int? statusCode;
  final Object? cause;

  /// 画面に出す文言（Swift `FeedParseError.errorDescription`）。
  String message(AppStrings s) => switch (kind) {
    FeedParseErrorKind.invalidURL => s.feedParseInvalidURL,
    FeedParseErrorKind.httpError => s.feedParseHTTPError(statusCode ?? 0),
    FeedParseErrorKind.networkError => s.feedParseNetworkError('$cause'),
    FeedParseErrorKind.malformedXML => s.feedParseMalformedXML('$cause'),
    FeedParseErrorKind.invalidXML => s.feedParseInvalidXML,
    FeedParseErrorKind.missingChannelTitle => s.feedParseMissingChannelTitle,
  };

  @override
  String toString() =>
      'FeedParseException(${kind.name}${statusCode == null ? '' : ' $statusCode'}: $cause)';
}

/// フィードを取って読む。番組追加・更新・取り込みが同じものを使う。テストでは差し替える。
abstract interface class FeedFetcher {
  Future<ParsedFeed> fetch(String feedURL);
}

class HttpFeedFetcher implements FeedFetcher {
  HttpFeedFetcher({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;

  @override
  Future<ParsedFeed> fetch(String feedURL) async {
    final uri = Uri.tryParse(feedURL);
    if (uri == null || (uri.scheme != 'http' && uri.scheme != 'https')) {
      throw const FeedParseException(FeedParseErrorKind.invalidURL);
    }
    final http.Response response;
    try {
      response = await _client.get(uri);
    } catch (error) {
      throw FeedParseException(FeedParseErrorKind.networkError, cause: error);
    }
    if (response.statusCode < 200 || response.statusCode > 299) {
      throw FeedParseException(
        FeedParseErrorKind.httpError,
        statusCode: response.statusCode,
      );
    }
    return FeedParser.parse(response.bodyBytes);
  }
}

/// RSS の読み方。Swift 版の `XMLParser`（名前空間を解決）と同じ規則で、要素の開始と終了ごとに文字を区切る。
abstract final class FeedParser {
  static const _itunes = 'http://www.itunes.com/dtds/podcast-1.0.dtd';

  static ParsedFeed parse(List<int> bytes) {
    final XmlDocument document;
    try {
      document = XmlDocument.parse(_decode(bytes));
    } on XmlException catch (error) {
      throw FeedParseException(FeedParseErrorKind.malformedXML, cause: error);
    }
    final state = _State();
    document.rootElement.let(state.walk);
    final title = state.channelTitle;
    if (title == null || title.isEmpty) {
      throw const FeedParseException(FeedParseErrorKind.missingChannelTitle);
    }
    return ParsedFeed(
      title: title,
      artworkURL: state.channelArtworkURL,
      episodes: state.episodes,
    );
  }

  static String _decode(List<int> bytes) {
    try {
      return utf8.decode(bytes);
    } on FormatException {
      return latin1.decode(bytes);
    }
  }

  // ---- 日付（Swift の DateFormatter 5種と同じものを受ける） ----

  static final _rfc2822 = RegExp(
    r'^(?:[A-Za-z]{3},\s*)?(\d{1,2})\s+([A-Za-z]{3})\s+(\d{4})\s+(\d{1,2}):(\d{2}):(\d{2})\s+(\S+)$',
  );
  static final _iso8601 = RegExp(
    r'^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}(\.\d{1,3})?(Z|[+-]\d{2}:?\d{2})$',
  );
  static const _months = [
    'jan',
    'feb',
    'mar',
    'apr',
    'may',
    'jun',
    'jul',
    'aug',
    'sep',
    'oct',
    'nov',
    'dec',
  ];
  static const _zones = {
    'GMT': 0,
    'UT': 0,
    'UTC': 0,
    'Z': 0,
    'EST': -300,
    'EDT': -240,
    'CST': -360,
    'CDT': -300,
    'MST': -420,
    'MDT': -360,
    'PST': -480,
    'PDT': -420,
    'JST': 540,
    'BST': 60,
    'CET': 60,
    'CEST': 120,
  };

  static DateTime? parseDate(String text) {
    final s = text.trim();
    final m = _rfc2822.firstMatch(s);
    if (m != null) {
      final month = _months.indexOf(m[2]!.toLowerCase()) + 1;
      final offset = _zoneMinutes(m[7]!);
      if (month == 0 || offset == null) return null;
      final utc = DateTime.utc(
        int.parse(m[3]!),
        month,
        int.parse(m[1]!),
        int.parse(m[4]!),
        int.parse(m[5]!),
        int.parse(m[6]!),
      );
      return utc.subtract(Duration(minutes: offset));
    }
    if (_iso8601.hasMatch(s)) return DateTime.tryParse(s)?.toUtc();
    return null;
  }

  static int? _zoneMinutes(String zone) {
    final numeric = RegExp(r'^(?:GMT|UTC)?([+-])(\d{2}):?(\d{2})$')
        .firstMatch(zone);
    if (numeric != null) {
      final minutes = int.parse(numeric[2]!) * 60 + int.parse(numeric[3]!);
      return numeric[1] == '-' ? -minutes : minutes;
    }
    return _zones[zone.toUpperCase()];
  }
}

class _PartialEpisode {
  String title = '';
  String audioURL = '';
  String? artworkURL;
  DateTime? publishedAt;
  String summary = '';
  int? number;
}

class _State {
  String? channelTitle;
  String? channelArtworkURL;
  final episodes = <ParsedEpisode>[];

  var _text = StringBuffer();
  var _inItem = false;
  var _inChannelImage = false;
  _PartialEpisode? _episode;

  void walk(XmlElement element) {
    _start(element);
    for (final node in element.children) {
      switch (node) {
        case XmlElement child:
          walk(child);
        case XmlCDATA cdata:
          _text.write(cdata.value);
        case XmlText text:
          _text.write(text.value);
        default:
          break;
      }
    }
    _end(element);
  }

  bool _isItunes(XmlElement e) => e.name.namespaceUri == FeedParser._itunes;

  void _start(XmlElement e) {
    _text = StringBuffer();
    final itunes = _isItunes(e);
    switch (e.name.local) {
      case 'item' when !itunes:
        _inItem = true;
        _episode = _PartialEpisode();
      case 'image' when !_inItem && itunes:
        final href = e.getAttribute('href');
        if (href != null && href.isNotEmpty) channelArtworkURL = href;
      case 'image' when !_inItem:
        _inChannelImage = true;
      case 'enclosure' when _inItem:
        final url = e.getAttribute('url');
        if (url != null && url.isNotEmpty) _episode?.audioURL = url;
      case 'image' when _inItem && itunes:
        final href = e.getAttribute('href');
        if (href != null && href.isNotEmpty) _episode?.artworkURL = href;
      case 'thumbnail' when _inItem:
        final url = e.getAttribute('url');
        if (url != null && url.isNotEmpty) _episode?.artworkURL = url;
    }
  }

  void _end(XmlElement e) {
    final text = _text.toString().trim();
    final itunes = _isItunes(e);
    switch (e.name.local) {
      case 'item' when !itunes:
        final ep = _episode;
        if (ep != null && ep.audioURL.isNotEmpty) {
          episodes.add(
            ParsedEpisode(
              title: ep.title,
              audioURL: ep.audioURL,
              artworkURL: ep.artworkURL,
              publishedAt: ep.publishedAt,
              summary: ep.summary,
              number: ep.number,
            ),
          );
        }
        _episode = null;
        _inItem = false;
      case 'image' when !itunes:
        _inChannelImage = false;
      case 'title' when !itunes:
        if (_inItem) {
          _episode?.title = text;
        } else {
          channelTitle ??= text;
        }
      case 'url' when !itunes && _inChannelImage:
        channelArtworkURL ??= text;
      case 'pubDate' when _inItem:
        _episode?.publishedAt = FeedParser.parseDate(text);
      case 'description' when _inItem:
        if (_episode?.summary.isEmpty ?? false) _episode?.summary = text;
      case 'summary' when itunes && _inItem:
        _episode?.summary = text;
      case 'episode' when itunes && _inItem:
        _episode?.number = int.tryParse(text);
    }
    _text = StringBuffer();
  }
}

extension<T> on T {
  void let(void Function(T) f) => f(this);
}
