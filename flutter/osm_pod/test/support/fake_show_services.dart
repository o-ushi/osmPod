import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:osm_pod/data/feed_parser.dart';
import 'package:osm_pod/data/local_files.dart';
import 'package:osm_pod/data/models.dart';

/// 読むたびに数える、手元のフィード。無い URL はネットワークの失敗にする。
class FakeFeeds implements FeedFetcher {
  final feeds = <String, ParsedFeed>{};
  final fetched = <String>[];

  void add(String url, String title, {int episodes = 3, String? artwork}) {
    feeds[url] = ParsedFeed(
      title: title,
      artworkURL: artwork,
      episodes: [
        for (var i = 0; i < episodes; i++)
          ParsedEpisode(
            title: '$title #${i + 1}',
            audioURL: '$url/ep${i + 1}.mp3',
            publishedAt: DateTime.utc(2026, 1, 1).subtract(Duration(days: i)),
            summary: '<p>$title の回 ${i + 1}</p>',
          ),
      ],
    );
  }

  @override
  Future<ParsedFeed> fetch(String feedURL) async {
    fetched.add(feedURL);
    final feed = feeds[feedURL];
    if (feed == null) {
      throw const FeedParseException(FeedParseErrorKind.networkError);
    }
    return feed;
  }
}

/// iTunes の代わり。届いた要求を残す。
class FakeITunes {
  final requests = <Uri>[];

  /// 検索語 → 結果。
  final searchResults = <String, List<Map<String, Object?>>>{};

  /// 人気番組（今日の1本の候補）。
  List<Map<String, Object?>> top = [];

  static Map<String, Object?> result(
    int id,
    String name,
    String feedUrl, {
    String artist = '作者',
    String genre = 'Education',
  }) => {
    'collectionId': id,
    'collectionName': name,
    'artistName': artist,
    'feedUrl': feedUrl,
    'primaryGenreName': genre,
  };

  late final client = MockClient((request) async {
    requests.add(request.url);
    final path = request.url.path;
    if (path == '/search') {
      final term = request.url.queryParameters['term']!;
      return _json({'results': searchResults[term] ?? const []});
    }
    if (path.endsWith('/json')) {
      return _json({
        'feed': {
          'entry': [
            for (final r in top)
              {
                'id': {
                  'attributes': {'im:id': '${r['collectionId']}'},
                },
              },
          ],
        },
      });
    }
    if (path == '/lookup') {
      final ids = request.url.queryParameters['id']!.split(',');
      return _json({
        'results': [
          for (final r in top)
            if (ids.contains('${r['collectionId']}')) r,
        ],
      });
    }
    return http.Response('not found', 404);
  });

  static http.Response _json(Object body) => http.Response.bytes(
    utf8.encode(jsonEncode(body)),
    200,
    headers: {'content-type': 'application/json; charset=utf-8'},
  );
}

/// ファイルを選ぶ画面と、ファイルを開く処理の代わり。
class FakeLocalFiles implements LocalFileAccess {
  PickedAudio? nextPick;
  final picks = <bool>[];
  final deletedBookmarks = <String>[];

  /// エピソードの audioURL → 開いたときの場所。
  final paths = <String, String>{};

  /// 取り寄せが要る場所。
  final needsPrep = <String>{};
  LocalFilePrepFailed? prepFailure;

  /// 置くと、取り寄せが半分のところで止まる（完了させるまで）。
  Completer<void>? holdPreparation;
  final prepared = <String>[];

  @override
  Future<PickedAudio?> pick({required bool copy}) async {
    picks.add(copy);
    return nextPick;
  }

  @override
  Future<String?> resolve(Episode episode) async => paths[episode.audioURL];

  @override
  Future<bool> needsPreparation(String path) async => needsPrep.contains(path);

  @override
  Future<void> prepare(
    String path, {
    void Function(double?)? onProgress,
  }) async {
    onProgress?.call(null);
    await Future<void>.delayed(Duration.zero);
    onProgress?.call(0.5);
    if (holdPreparation case final hold?) await hold.future;
    if (prepFailure case final failure?) throw failure;
    prepared.add(path);
  }

  @override
  Future<void> deleteBookmark(String key) async => deletedBookmarks.add(key);
}
