import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:osm_pod/data/feed_parser.dart';
import 'package:osm_pod/data/library_actions.dart';
import 'package:osm_pod/data/library_database.dart';
import 'package:osm_pod/data/library_refresh.dart';
import 'package:osm_pod/data/library_sorting.dart';
import 'package:osm_pod/data/library_store.dart';
import 'package:osm_pod/data/plan_limits.dart';
import 'package:osm_pod/l10n/app_language.dart';
import 'package:osm_pod/l10n/app_strings.dart';
import 'package:osm_pod/settings/app_settings.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

const ja = AppStrings(AppLanguage.japanese);

/// 決まったフィードを返す。[gate] を渡すと、それが終わるまで返さない。
class FakeFeeds implements FeedFetcher {
  FakeFeeds(this.feeds, {this.gate});

  final Map<String, ParsedFeed> feeds;
  final Future<void>? gate;
  var calls = 0;

  @override
  Future<ParsedFeed> fetch(String feedURL) async {
    calls++;
    await gate;
    final feed = feeds[feedURL];
    if (feed == null) {
      throw const FeedParseException(FeedParseErrorKind.httpError);
    }
    return feed;
  }
}

void main() {
  sqfliteFfiInit();
  late Directory dir;
  late LibraryStore store;
  late AppSettings settings;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('osm_pod_library_test');
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    store = await LibraryStore.load(
      await LibraryDatabase.open(
        path: '${dir.path}/l.sqlite',
        factory: databaseFactoryFfi,
      ),
    );
    await store.seedDefaultFoldersIfEmpty(ja);
    settings = await AppSettings.load(SharedPreferencesAsync());
  });
  tearDown(() async {
    await store.close();
    await dir.delete(recursive: true);
  });

  group('既定の並び', () {
    test('ルートは sortOrder の順（名前や作った順ではない）', () async {
      final z = await store.createFolder(
        name: 'あああ',
        sortOrder: -1,
        isPaid: true,
      );
      expect(store.rootFolders.map((f) => f.name), [
        z.name,
        ja.defaultFolderFavorites,
        ja.defaultFolderListenLater,
        ja.defaultFolderStudy,
      ]);
    });

    test('ルートの上下移動は sortOrder を詰め直す', () async {
      final [fav, later, study] = store.rootFolders;
      expect(store.canMoveRootFolder(fav, up: true), isFalse);
      expect(store.canMoveRootFolder(study, up: false), isFalse);
      await store.moveRootFolder(study, up: true);
      expect(store.rootFolders.map((f) => f.id), [fav.id, study.id, later.id]);
      expect(store.rootFolders.map((f) => f.sortOrder), [0, 1, 2]);
    });

    test('子フォルダの既定は名前の昇順（作った順ではない）', () async {
      final parent = store.rootFolders[2];
      final t0 = DateTime(2025);
      for (final (i, name) in ['うさぎ', 'Banana', 'apple'].indexed) {
        await store.createFolder(
          name: name,
          parentId: parent.id,
          isPaid: true,
          createdAt: t0.add(Duration(days: i)),
        );
      }
      expect(settings.folderOrderOption, FolderOrderOption.name);
      expect(store.sortedChildren(parent.id, settings).map((f) => f.name), [
        'apple',
        'Banana',
        'うさぎ',
      ]);
    });

    test('エピソードの既定は日付の昇順', () async {
      final show = (await store.addShow(
        title: '番組',
        feedURL: 'https://x/f',
        isPaid: true,
      )).show;
      await store.insertEpisodes(show.id, [
        EpisodeDraft(
          title: 'A 3月',
          audioURL: 'https://x/3',
          publishedAt: DateTime.utc(2025, 3),
        ),
        EpisodeDraft(
          title: 'B 1月',
          audioURL: 'https://x/1',
          publishedAt: DateTime.utc(2025, 1),
        ),
        EpisodeDraft(
          title: 'C 2月',
          audioURL: 'https://x/2',
          publishedAt: DateTime.utc(2025, 2),
        ),
      ]);
      expect(settings.episodeOrderOption, EpisodeOrderOption.date);
      expect(settings.episodeSortAscending, isTrue);
      expect(
        store.sortedEpisodesOfShow(show.id, settings).map((e) => e.title),
        ['B 1月', 'C 2月', 'A 3月'],
      );
    });
  });

  test('検索は題・概要・番組名に、大文字小文字を区別せず効く。新しい順', () async {
    final a = (await store.addShow(
      title: 'Morning NEWS',
      feedURL: 'https://a/f',
      isPaid: true,
    )).show;
    final b = (await store.addShow(
      title: '料理の時間',
      feedURL: 'https://b/f',
      isPaid: true,
    )).show;
    await store.insertEpisodes(a.id, [
      EpisodeDraft(
        title: '天気',
        audioURL: 'https://a/1',
        publishedAt: DateTime.utc(2025, 1),
      ),
    ]);
    await store.insertEpisodes(b.id, [
      EpisodeDraft(
        title: 'カレー',
        audioURL: 'https://b/1',
        summary: 'スパイスと news の話',
        publishedAt: DateTime.utc(2025, 5),
      ),
      EpisodeDraft(
        title: 'Weekly News まとめ',
        audioURL: 'https://b/2',
        publishedAt: DateTime.utc(2025, 3),
      ),
      const EpisodeDraft(title: '関係ない回', audioURL: 'https://b/3'),
    ]);
    // 題（Weekly News）、概要（news）、番組名（Morning NEWS）の3件。
    expect(store.searchEpisodes('news').map((e) => e.title), [
      'カレー',
      'Weekly News まとめ',
      '天気',
    ]);
    expect(store.searchEpisodes('料理').length, 3, reason: '番組名だけで当たる');
    expect(store.searchEpisodes('  '), isEmpty);
  });

  test('FREE はフォルダ6件目を作れない。既定の3件も数に入る', () async {
    await store.createFolder(name: '4', isPaid: false);
    await store.createFolder(name: '5', isPaid: false);
    expect(store.folderCount, 5);
    await expectLater(
      store.createFolder(name: '6', isPaid: false),
      throwsA(
        isA<PlanLimitExceeded>().having(
          (e) => e.kind,
          'kind',
          PlanLimitKind.folderCreation,
        ),
      ),
    );
    await expectLater(
      store.createFolder(
        name: '子',
        parentId: store.rootFolders.first.id,
        isPaid: false,
      ),
      throwsA(isA<PlanLimitExceeded>()),
      reason: '子フォルダも数える',
    );
    expect(store.folderCount, 5);
    await store.createFolder(name: '6', isPaid: true);
    expect(store.folderCount, 6, reason: '有料なら作れる');
  });

  group('お気に入り', () {
    test('フォルダの⭐️でお気に入りにショートカット、外すと消える', () async {
      final [fav, later, _] = store.rootFolders;
      final sub = await store.createFolder(
        name: '子',
        parentId: later.id,
        isPaid: true,
      );
      await store.toggleFolderFavorite(sub, isPaid: true, strings: ja);
      expect(sub.isFavorite, isTrue);
      expect(store.pinnedTargets(fav).map((f) => f.id), [sub.id]);
      await store.toggleFolderFavorite(sub, isPaid: true, strings: ja);
      expect(sub.isFavorite, isFalse);
      expect(store.pinnedTargets(fav), isEmpty);
    });

    test('エピソードの⭐️でお気に入りフォルダへ入り、外すと出る', () async {
      final fav = store.rootFolders.first;
      final show = (await store.addShow(
        title: '番組',
        feedURL: 'https://x/f',
        isPaid: true,
      )).show;
      final [e] = await store.insertEpisodes(show.id, const [
        EpisodeDraft(title: '回', audioURL: 'https://x/1'),
      ]);
      await store.toggleEpisodeFavorite(e, isPaid: true, strings: ja);
      expect(e.isFavorite, isTrue);
      expect(store.episodesIn(fav.id).map((x) => x.id), [e.id]);
      await store.toggleEpisodeFavorite(e, isPaid: true, strings: ja);
      expect(store.episodesIn(fav.id), isEmpty);
    });

    test('お気に入りフォルダが無ければ作る。古い名前のフォルダには印を付けて使う', () async {
      final fav = store.rootFolders.first;
      fav.isFavoriteRoot = false;
      await store.saveFolder(fav);
      final found = await store.ensureFavoriteRootFolder(
        isPaid: false,
        strings: ja,
      );
      expect(found.id, fav.id);
      expect(found.isFavoriteRoot, isTrue);
    });
  });

  group('移動と外す', () {
    late int showId;
    setUp(() async {
      showId = (await store.addShow(
        title: '番組',
        feedURL: 'https://x/f',
        folderId: store.rootFolders[1].id,
        isPaid: true,
      )).show.id;
    });

    test('番組のドラッグは元のフォルダから出して、落とした先へ入れる', () async {
      final [_, later, study] = store.rootFolders;
      await store.moveShow(
        showId,
        fromFolderId: later.id,
        toFolderId: study.id,
      );
      expect(store.showsIn(later.id), isEmpty);
      expect(store.showsIn(study.id).single.id, showId);
      await store.moveShow(
        showId,
        fromFolderId: study.id,
        toFolderId: study.id,
      );
      expect(store.showsIn(study.id).single.id, showId, reason: '同じ所なら何もしない');
    });

    test('フォルダ直下の回のドラッグは移動、番組の回からは追加だけ', () async {
      final [fav, later, study] = store.rootFolders;
      final [e] = await store.insertEpisodes(showId, const [
        EpisodeDraft(title: '回', audioURL: 'https://x/1'),
      ]);
      await store.moveEpisode(e.id, toFolderId: fav.id);
      await store.moveEpisode(e.id, fromFolderId: fav.id, toFolderId: study.id);
      expect(store.episodesIn(fav.id), isEmpty);
      expect(store.episodesIn(study.id).single.id, e.id);
      expect(store.showsIn(later.id).single.id, showId, reason: '番組はそのまま');
    });

    test('フォルダから外す: 他のフォルダにも入っていれば番組は残る。どこにも無くなれば消す', () async {
      final [_, later, study] = store.rootFolders;
      await store.linkShowToFolder(showId, study.id);
      await store.removeShowFromFolder(showId, later.id);
      expect(store.show(showId), isNotNull);
      expect(store.foldersOfShow(showId).map((f) => f.id), [study.id]);
      await store.removeShowFromFolder(showId, study.id);
      expect(store.show(showId), isNull);
    });
  });

  test('新着と途中の印は、エピソードから数える（親フォルダにも伝わる）', () async {
    final later = store.rootFolders[1];
    final sub = await store.createFolder(
      name: '子',
      parentId: later.id,
      isPaid: true,
    );
    final show = (await store.addShow(
      title: '番組',
      feedURL: 'https://x/f',
      folderId: sub.id,
      isPaid: true,
    )).show;
    final [e] = await store.insertEpisodes(show.id, const [
      EpisodeDraft(title: '回', audioURL: 'https://x/1', isNew: true),
    ]);
    expect(store.showHasNew(show.id), isTrue);
    expect(store.folderHasNew(later.id), isTrue);
    await store.clearNew(e);
    expect(store.folderHasNew(later.id), isFalse);

    e.playbackPosition = 30;
    await store.saveEpisode(e);
    expect(store.folderHasDirectInProgress(sub.id), isTrue);
    expect(
      store.folderHasDirectInProgress(later.id),
      isFalse,
      reason: '子フォルダの分は子の行が出す',
    );
    await store.markPlayed(e);
    expect(store.folderHasDirectInProgress(sub.id), isFalse);
    await store.markUnplayed(e);
    expect((e.isPlayed, e.playbackPosition), (false, 0.0));
  });

  test('再生済みを隠す設定で、一覧から消える', () async {
    final show = (await store.addShow(
      title: '番組',
      feedURL: 'https://x/f',
      isPaid: true,
    )).show;
    final [a, _] = await store.insertEpisodes(show.id, const [
      EpisodeDraft(title: 'A', audioURL: 'https://x/a'),
      EpisodeDraft(title: 'B', audioURL: 'https://x/b'),
    ]);
    await store.markPlayed(a);
    final all = store.sortedEpisodesOfShow(show.id, settings);
    expect(LibraryActions.visible(all, settings).length, 2);
    settings.hidePlayedEpisodes = true;
    expect(LibraryActions.visible(all, settings).map((e) => e.title), ['B']);
    // お気に入りにした回は、再生済みでも残る。
    a.isFavorite = true;
    await store.saveEpisode(a);
    expect(LibraryActions.visible(all, settings).map((e) => e.title), [
      'A',
      'B',
    ]);
  });

  group('全番組の更新', () {
    ParsedFeed feed(List<(String, String)> items, {String? art}) => ParsedFeed(
      title: 'F',
      artworkURL: art,
      episodes: [
        for (final (title, url) in items)
          ParsedEpisode(title: title, audioURL: url),
      ],
    );

    test('既存は題などを更新、無いものは足す。ローカル番組は飛ばし、失敗は数える', () async {
      final a = (await store.addShow(
        title: '利用者が付けた題',
        feedURL: 'https://a/f',
        isPaid: true,
      )).show;
      await store.addShow(title: 'B', feedURL: 'https://b/f', isPaid: true);
      await store.addShow(
        title: 'ローカル',
        feedURL: 'local://imported-files',
        isPaid: true,
      );
      await store.insertEpisodes(a.id, const [
        EpisodeDraft(title: '古い題', audioURL: 'https://a/1'),
      ]);
      final fetcher = FakeFeeds({
        'https://a/f': feed([
          ('新しい題', 'https://a/1'),
          ('増えた回', 'https://a/2'),
        ], art: ' https://a/art.png '),
      });
      final result = await LibraryRefresher(store, fetcher).refreshAll(ja);
      expect(
        (
          result.refreshedShows,
          result.updatedEpisodes,
          result.addedEpisodes,
          result.failedShows,
        ),
        (1, 1, 1, 1),
      );
      expect(fetcher.calls, 2, reason: 'ローカル番組は読みに行かない');
      expect(a.title, '利用者が付けた題');
      expect(a.artworkURL, 'https://a/art.png');
      expect(
        store.sortedEpisodesOfShow(a.id, settings).map((e) => e.title).toSet(),
        {'新しい題', '増えた回'},
      );
    });

    test('走っている間に呼ばれても1回だけ走り、呼んだ側が居なくなっても最後まで終わる', () async {
      await store.addShow(title: 'A', feedURL: 'https://a/f', isPaid: true);
      final gate = Completer<void>();
      final fetcher = FakeFeeds({
        'https://a/f': feed([('回', 'https://a/1')]),
      }, gate: gate.future);
      final refresher = LibraryRefresher(store, fetcher);
      // 引っ張って更新の呼び出し側（インジケータ）は、結果を待たずに居なくなる。
      unawaited(refresher.refreshAll(ja));
      expect(refresher.isRefreshing, isTrue);
      final second = refresher.refreshAll(ja);
      gate.complete();
      final result = await second;
      expect(fetcher.calls, 1);
      expect(result.addedEpisodes, 1);
      expect(refresher.isRefreshing, isFalse);
      expect(store.episodes.length, 1);
    });
  });

  test('フォルダの道筋と開閉の記憶のキー', () async {
    final later = store.rootFolders[1];
    final sub = await store.createFolder(
      name: '子',
      parentId: later.id,
      isPaid: true,
    );
    expect(store.displayPath(sub), '${later.name} / 子');
    expect(store.folderStateID(sub), startsWith('${later.name} / 子|'));
  });
}
