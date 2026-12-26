import 'package:flutter_test/flutter_test.dart';
import 'package:osm_pod/data/library_database.dart';
import 'package:osm_pod/data/library_store.dart';
import 'package:osm_pod/data/local_files.dart';
import 'package:osm_pod/data/models.dart';
import 'package:osm_pod/data/plan_limits.dart';
import 'package:osm_pod/data/podcast_search.dart';
import 'package:osm_pod/data/show_registration.dart';
import 'package:osm_pod/playback/now_playing.dart';
import 'package:osm_pod/state/show_services.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'support/app_harness.dart';
import 'support/fake_player_engine.dart';
import 'support/fake_show_services.dart';

/// 番組追加の中身（ステップ11）。画面は add_show_screen_test.dart。
void main() {
  final dir = useTestEnvironment();
  var n = 0;

  Future<LibraryStore> openStore() async {
    final store = await LibraryStore.load(
      await LibraryDatabase.open(
        path: '${dir().path}/d${n++}.sqlite',
        factory: databaseFactoryFfi,
      ),
    );
    await store.seedDefaultFoldersIfEmpty(ja);
    return store;
  }

  group('URL の取り出し', () {
    test('重複を1つにし、末尾の句読点と括弧を外す', () {
      const text =
          '番組A（https://a.example/feed.xml）、番組B: https://b.example/rss?x=1. '
          'もう一度 https://a.example/feed.xml 「https://c.example/c」 ftp://x/y';
      expect(extractFeedURLs(text), [
        'https://a.example/feed.xml',
        'https://b.example/rss?x=1',
        'https://c.example/c',
      ]);
    });

    test('共有で置かれた文字は1行1つ。http(s) だけ', () {
      expect(
        parseSharedURLs('https://a/f\n\nhttps://a/f\nfile:///x\nhttp://b/g\n'),
        ['https://a/f', 'http://b/g'],
      );
    });
  });

  group('iTunes', () {
    test('同意が無いと送らない', () async {
      final itunes = FakeITunes();
      final directory = PodcastDirectory(
        isConsentGranted: () => false,
        client: itunes.client,
      );
      await expectLater(
        directory.search('英語', country: 'jp'),
        throwsA(isA<SearchConsentRequired>()),
      );
      await expectLater(
        directory.topPodcasts(country: 'jp'),
        throwsA(isA<SearchConsentRequired>()),
      );
      expect(
        await directory.relatedShows(
          const PodcastSearchResult(primaryGenreName: 'News'),
          country: 'jp',
          excludingFeedURLs: {},
        ),
        isEmpty,
      );
      expect(itunes.requests, isEmpty);
    });

    test('検索は表示言語の国コードで送り、人気番組は ID から引き直す', () async {
      final itunes = FakeITunes()
        ..searchResults['英語'] = [FakeITunes.result(1, '英語の番組', 'https://e/f')]
        ..top = [
          FakeITunes.result(10, '人気1', 'https://p/1'),
          FakeITunes.result(11, '人気2', 'https://p/2'),
        ];
      final directory = PodcastDirectory(
        isConsentGranted: () => true,
        client: itunes.client,
      );
      final results = await directory.search('英語', country: 'jp');
      expect(results.single.collectionName, '英語の番組');
      expect(itunes.requests.last.queryParameters, {
        'term': '英語',
        'entity': 'podcast',
        'limit': '20',
        'country': 'jp',
      });
      final top = await directory.topPodcasts(country: 'vn');
      expect(top.map((r) => r.feedUrl), ['https://p/1', 'https://p/2']);
      expect(itunes.requests[1].path, '/vn/rss/toppodcasts/limit=50/json');
      expect(itunes.requests[2].queryParameters['id'], '10,11');
    });

    test('今日の1本は、登録済みでない番組から選ぶ', () {
      const pool = [
        PodcastSearchResult(collectionId: 1, feedUrl: 'https://a'),
        PodcastSearchResult(collectionId: 2, feedUrl: 'https://b'),
      ];
      for (var i = 0; i < 10; i++) {
        expect(pickTodayPick(pool, {'https://a'})!.feedUrl, 'https://b');
      }
      expect(pickTodayPick(pool, {'https://a', 'https://b'}), isNotNull);
      expect(pickTodayPick(const [], {}), isNull);
    });
  });

  group('番組の登録', () {
    test('検索結果から登録: 回は最初の50件、新着、登録先に入る', () async {
      final store = await openStore();
      final feeds = FakeFeeds()..add('https://e/f', '英語の番組', episodes: 60);
      final reg = ShowRegistration(store: store, fetcher: feeds);
      final later = store.rootFolders[1];
      final r = await reg.registerSearchResult(
        const PodcastSearchResult(
          collectionId: 1,
          collectionName: '検索での名前',
          artworkUrl600: 'https://img/600.jpg',
          feedUrl: 'https://e/f',
        ),
        folderId: later.id,
        isPaid: false,
        strings: ja,
      );
      expect(r.created, isTrue);
      expect(r.show.title, '英語の番組'); // フィードの題を優先
      expect(r.show.artworkURL, 'https://img/600.jpg');
      expect(r.show.isNew, isTrue);
      expect(store.episodesOfShow(r.show.id), hasLength(50));
      expect(store.showsIn(later.id).single.id, r.show.id);
    });

    test('同じ番組は二重登録しない。別のフォルダから追加すると、そこにも入る', () async {
      final store = await openStore();
      final feeds = FakeFeeds()..add('https://e/f', '英語の番組');
      final reg = ShowRegistration(store: store, fetcher: feeds);
      final [_, later, study] = store.rootFolders;
      await reg.registerFeedURL(
        'https://e/f',
        folderId: later.id,
        isPaid: false,
        strings: ja,
      );
      final again = await reg.registerSearchResult(
        const PodcastSearchResult(feedUrl: 'https://e/f'),
        folderId: study.id,
        isPaid: false,
        strings: ja,
      );
      final third = await reg.registerFeedURL(
        '  https://e/f ',
        folderId: study.id,
        isPaid: false,
        strings: ja,
      );
      expect(again.created, isFalse);
      expect(third.created, isFalse);
      expect(store.shows, hasLength(1));
      expect(store.episodesOfShow(again.show.id), hasLength(3));
      expect(store.showsIn(study.id), hasLength(1));
      expect(store.showsIn(later.id), hasLength(1));
      // 既にある番組は読み直さない。
      expect(feeds.fetched, ['https://e/f']);
    });

    test('RSS: 題と画像は入力を優先し、空ならフィード。使えない URL は読みに行かない', () async {
      final store = await openStore();
      final feeds = FakeFeeds()
        ..add('https://e/f', 'フィードの題', artwork: 'https://img/feed.jpg');
      final reg = ShowRegistration(store: store, fetcher: feeds);
      final r = await reg.registerFeedURL(
        'https://e/f',
        titleOverride: ' 自分の題 ',
        artworkOverride: '',
        folderId: null,
        isPaid: false,
        strings: ja,
      );
      expect(r.show.title, '自分の題');
      expect(r.show.artworkURL, 'https://img/feed.jpg');
      for (final bad in ['', 'example.com/feed', 'ftp://x/y', 'https://']) {
        await expectLater(
          reg.registerFeedURL(bad, folderId: null, isPaid: false, strings: ja),
          throwsA(isA<InvalidFeedURL>()),
        );
      }
      expect(feeds.fetched, ['https://e/f']);
    });

    test('FREE は番組4件目で止まる（既にある番組への追加は数えない）', () async {
      final store = await openStore();
      final feeds = FakeFeeds();
      for (var i = 1; i <= 4; i++) {
        feeds.add('https://e/$i', '番組$i');
      }
      final reg = ShowRegistration(store: store, fetcher: feeds);
      for (var i = 1; i <= 3; i++) {
        await reg.registerFeedURL(
          'https://e/$i',
          folderId: null,
          isPaid: false,
          strings: ja,
        );
      }
      await expectLater(
        reg.registerFeedURL(
          'https://e/4',
          folderId: null,
          isPaid: false,
          strings: ja,
        ),
        throwsA(
          isA<PlanLimitExceeded>().having(
            (e) => e.kind,
            'kind',
            PlanLimitKind.showRegistration,
          ),
        ),
      );
      expect(store.shows, hasLength(3));
      // 登録済みの番組なら、上限でもフォルダへ入れられる。
      final r = await reg.registerFeedURL(
        'https://e/1',
        folderId: store.rootFolders[2].id,
        isPaid: false,
        strings: ja,
      );
      expect(r.created, isFalse);
      // 有料なら4件目も入る。
      await reg.registerFeedURL(
        'https://e/4',
        folderId: null,
        isPaid: true,
        strings: ja,
      );
      expect(store.shows, hasLength(4));
    });
  });

  group('ローカルファイル', () {
    test('フォルダ: ブックマーク1つで番組にし、回はファイル名の順', () async {
      final store = await openStore();
      final files = FakeLocalFiles();
      final r = await LocalFileRegistration(store).register(
        const PickedFolder(
          key: 'K1',
          name: '講義',
          fileNames: ['01 はじめに.mp3', '02 本題.m4a'],
        ),
        folderId: store.rootFolders[2].id,
        isPaid: false,
        strings: ja,
        access: files,
        now: DateTime.utc(2026, 1, 1),
      );
      expect(r.imported, 2);
      expect(r.show!.title, '講義');
      expect(r.show!.feedURL, 'localfolder://K1');
      final episodes = store.episodesOfShow(r.show!.id)
        ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
      expect(episodes.map((e) => e.title), ['01 はじめに', '02 本題']);
      expect(episodes.map((e) => e.audioURL), [
        'localfolder://K1/01 はじめに.mp3',
        'localfolder://K1/02 本題.m4a',
      ]);
      expect(
        episodes[1].publishedAt!.difference(episodes[0].publishedAt!),
        const Duration(seconds: 1),
      );
      expect(store.showsIn(store.rootFolders[2].id).single.id, r.show!.id);
    });

    test('ファイルごと: 親が違えば既定の名前。音声が無ければ番組を作らない', () async {
      final store = await openStore();
      final files = FakeLocalFiles();
      final reg = LocalFileRegistration(store);
      final r = await reg.register(
        const PickedFiles(
          name: null,
          files: [(key: 'A', title: 'a'), (key: 'B', title: '')],
          failed: 1,
        ),
        folderId: null,
        isPaid: false,
        strings: ja,
        access: files,
      );
      expect(r.imported, 2);
      expect(r.failed, 1);
      expect(r.show!.title, ja.localFilesShowTitle);
      expect(r.show!.feedURL, startsWith('localfile://show/'));
      expect(store.episodesOfShow(r.show!.id).map((e) => e.audioURL).toSet(), {
        'localfile://A',
        'localfile://B',
      });
      expect(
        store.episodesOfShow(r.show!.id).map((e) => e.title),
        contains(ja.untitledEpisode),
      );
      final none = await reg.register(
        const PickedNothing(),
        folderId: null,
        isPaid: false,
        strings: ja,
        access: files,
      );
      expect(none.imported, 0);
      expect(store.shows, hasLength(1));
    });

    test('コピー: 「ローカルファイル」番組1つにまとめ、2回目は同じ番組に足す', () async {
      final store = await openStore();
      final files = FakeLocalFiles();
      final reg = LocalFileRegistration(store);
      Future<Show?> copy(String id) async => (await reg.register(
        CopiedFiles(
          files: [(id: id, path: '/app/LocalFileImports/$id.mp3', title: id)],
          failed: 0,
        ),
        folderId: null,
        isPaid: false,
        strings: ja,
        access: files,
      )).show;
      final first = await copy('u1');
      final second = await copy('u2');
      expect(second!.id, first!.id);
      expect(first.feedURL, 'local://imported-files');
      final episodes = store.episodesOfShow(first.id);
      expect(episodes.map((e) => e.audioURL).toSet(), {
        'local://u1',
        'local://u2',
      });
      expect(
        episodes
            .firstWhere((e) => e.audioURL == 'local://u2')
            .downloadedAudioPath,
        '/app/LocalFileImports/u2.mp3',
      );
    });

    test('FREE の上限で作れなかったら、作ったブックマークを消す', () async {
      final store = await openStore();
      for (var i = 0; i < 3; i++) {
        await store.addShow(title: '$i', feedURL: 'https://x/$i', isPaid: true);
      }
      final files = FakeLocalFiles();
      await expectLater(
        LocalFileRegistration(store).register(
          const PickedFolder(key: 'K9', name: 'x', fileNames: ['a.mp3']),
          folderId: null,
          isPaid: false,
          strings: ja,
          access: files,
        ),
        throwsA(isA<PlanLimitExceeded>()),
      );
      expect(files.deletedBookmarks, ['K9']);
    });
  });

  group('ローカルファイルの再生', () {
    Future<(NowPlaying, FakePlayerEngine, FakeLocalFiles, LibraryStore)>
    setUpPlayer() async {
      final store = await openStore();
      final engine = FakePlayerEngine();
      final files = FakeLocalFiles();
      final player = NowPlaying(engine, files: files);
      final show = (await store.addShow(
        title: '講義',
        feedURL: 'localfolder://K',
        isPaid: true,
      )).show;
      await store.insertEpisodes(show.id, const [
        EpisodeDraft(title: 'a', audioURL: 'localfolder://K/a.mp3'),
      ]);
      return (player, engine, files, store);
    }

    test('ブックマークから開いて、ファイルの URL で鳴らす', () async {
      final (player, engine, files, store) = await setUpPlayer();
      files.paths['localfolder://K/a.mp3'] = '/Files/講義/a.mp3';
      await player.select(store.episodes.single);
      expect(engine.calls.single, startsWith('load:play'));
      expect(engine.lastURL, Uri.file('/Files/講義/a.mp3').toString());
      expect(player.failure, isNull);
    });

    test('Dropbox などは取り寄せてから鳴らす。その間は準備中を出す', () async {
      final (player, engine, files, store) = await setUpPlayer();
      files.paths['localfolder://K/a.mp3'] = '/Cloud/a.mp3';
      files.needsPrep.add('/Cloud/a.mp3');
      final seen = <CloudPreparation?>[];
      player.addListener(() => seen.add(player.preparation));
      await player.select(store.episodes.single);
      expect(files.prepared, ['/Cloud/a.mp3']);
      final shown = seen.whereType<CloudPreparation>().toList();
      expect(shown.map((p) => p.percent), [null, null, 50, null]);
      expect(shown.last.isStartingPlayback, isTrue);
      expect(engine.calls.single, startsWith('load:play'));
      // 読み込めた知らせで消える。
      expect(player.preparation, isNull);
    });

    test('取り寄せに失敗したら鳴らさず、理由を残す', () async {
      final (player, engine, files, store) = await setUpPlayer();
      files.paths['localfolder://K/a.mp3'] = '/Cloud/a.mp3';
      files.needsPrep.add('/Cloud/a.mp3');
      files.prepFailure = const LocalFilePrepFailed(timedOut: true);
      await player.select(store.episodes.single);
      expect(engine.calls, ['stop']);
      expect(player.failure, isNotNull);
      expect(
        player.preparationFailure!.message(ja),
        ja.cloudFilePreparationTimeout,
      );
      expect(player.preparation, isNull);
    });

    test('ブックマークが開けなければ「再生できない」', () async {
      final (player, engine, _, store) = await setUpPlayer();
      await player.select(store.episodes.single);
      expect(engine.calls, ['stop']);
      expect(player.failure, 'unplayable');
    });
  });

  test('共有の合図でだけ、置かれた URL を受け取る', () async {
    var consumed = 0;
    final inbox = ShareInbox(
      consume: () async {
        consumed++;
        return ['https://a/f'];
      },
    );
    await inbox.handleLink('osmpod-flutter://other');
    await inbox.handleLink(null);
    expect(consumed, 0);
    await inbox.handleLink('osmpod-flutter://import-shared-shows');
    expect(inbox.pending, ['https://a/f']);
    inbox.clear();
    expect(inbox.pending, isEmpty);
  });

  test('合図が無くても、前に戻ったときに置かれた URL を受け取る（空なら何も出さない）', () async {
    var stored = <String>[];
    final inbox = ShareInbox(
      consume: () async {
        final out = stored;
        stored = [];
        return out;
      },
    );
    await inbox.checkPending();
    expect(inbox.pending, isEmpty);
    stored = ['https://a/f'];
    await inbox.checkPending();
    expect(inbox.pending, ['https://a/f']);
  });
}
