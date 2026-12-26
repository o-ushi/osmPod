import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:osm_pod/data/feed_parser.dart';
import 'package:osm_pod/data/library_database.dart';
import 'package:osm_pod/data/library_export.dart';
import 'package:osm_pod/data/library_store.dart';
import 'package:osm_pod/data/library_transfer.dart';
import 'package:osm_pod/data/plan_limits.dart';
import 'package:osm_pod/l10n/app_language.dart';
import 'package:osm_pod/l10n/app_strings.dart';
import 'package:osm_pod/settings/app_settings.dart';
import 'package:osm_pod/settings/language_settings.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// フィードを fixtures から返す。`http://127.0.0.1:8765/feed-a.xml` → `test/fixtures/feed-a.xml`。
class FixtureFetcher implements FeedFetcher {
  final fetched = <String>[];
  final failing = <String>{};

  @override
  Future<ParsedFeed> fetch(String feedURL) async {
    fetched.add(feedURL);
    if (failing.contains(feedURL)) {
      throw const FeedParseException(
        FeedParseErrorKind.httpError,
        statusCode: 404,
      );
    }
    return FeedParser.parse(
      File('test/fixtures/${Uri.parse(feedURL).pathSegments.last}')
          .readAsBytesSync(),
    );
  }
}

void main() {
  sqfliteFfiInit();
  late Directory dir;
  late LibraryStore store;
  late AppSettings settings;
  late LanguageSettings language;
  var dbCount = 0;

  Future<LibraryStore> openStore() async => LibraryStore.load(
    await LibraryDatabase.open(
      path: '${dir.path}/lib${dbCount++}.sqlite',
      factory: databaseFactoryFfi,
    ),
  );

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('osm_pod_transfer_test');
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    final prefs = SharedPreferencesAsync();
    settings = await AppSettings.load(prefs);
    language = await LanguageSettings.load(prefs);
    language.language = AppLanguage.japanese;
    store = await openStore();
    await store.seedDefaultFoldersIfEmpty(AppStrings(AppLanguage.japanese));
  });
  tearDown(() async {
    await store.close();
    await dir.delete(recursive: true);
  });

  group('RSS', () {
    test('Swift と同じ規則で読む', () {
      final a = FeedParser.parse(
        File('test/fixtures/feed-a.xml').readAsBytesSync(),
      );
      expect(a.title, '番組A');
      expect(
        a.artworkURL,
        'http://127.0.0.1:8765/a.png',
        reason: 'itunes:image が先、RSS image は空のときだけ',
      );
      expect(a.episodes.length, 2, reason: '音声の無い item は入れない');
      expect(a.episodes[0].title, '第1話');
      expect(a.episodes[0].summary, '<p>説明 1</p>');
      expect(a.episodes[0].number, 1);
      expect(a.episodes[0].publishedAt, DateTime.utc(2026, 12, 1, 0));
      expect(a.episodes[1].title, '');
      expect(a.episodes[1].summary, '要約 2');
      expect(a.episodes[1].artworkURL, 'http://127.0.0.1:8765/a2.png');
      expect(a.episodes[1].publishedAt, DateTime.utc(2026, 12, 2, 10, 30));

      final b = FeedParser.parse(
        File('test/fixtures/feed-b.xml').readAsBytesSync(),
      );
      expect(b.artworkURL, 'http://127.0.0.1:8765/b.png');
      expect(b.episodes[0].artworkURL, 'http://127.0.0.1:8765/b1.png');
      expect(b.episodes[0].publishedAt, DateTime.utc(2026, 12, 3, 8));
      expect(b.episodes[1].publishedAt, DateTime.utc(2026, 12, 4, 13));
    });

    test('題の無いフィードと壊れた XML は失敗', () {
      expect(
        () => FeedParser.parse('<rss><channel></channel></rss>'.codeUnits),
        throwsA(
          isA<FeedParseException>().having(
            (e) => e.kind,
            'kind',
            FeedParseErrorKind.missingChannelTitle,
          ),
        ),
      );
      expect(
        () => FeedParser.parse('<rss><channel>'.codeUnits),
        throwsA(
          isA<FeedParseException>().having(
            (e) => e.kind,
            'kind',
            FeedParseErrorKind.malformedXML,
          ),
        ),
      );
      expect(FeedParser.parseDate('2026/12/01'), isNull);
    });
  });

  test('Swift 版の書き出しを取り込める（階層・番組・状態・設定）', () async {
    final payload = LibraryExport.decode(
      File('test/fixtures/swift_export_v2.json').readAsStringSync(),
    );
    expect(payload.version, 2);
    expect(
      payload.exportedAt,
      DateTime.fromMillisecondsSinceEpoch(1798000000 * 1000, isUtc: true),
    );
    final fetcher = FixtureFetcher();
    final result = await LibraryTransfer.importLibrary(
      payload: payload,
      store: store,
      settings: settings,
      languageSettings: language,
      fetcher: fetcher,
      isPaid: true,
    );

    // 同名のルートは、今あるフォルダへ足す（「名前 (2)」を作らない。並びとアイコンは今のまま）。
    expect(store.rootFolders.map((f) => f.name), [
      'お気に入り',
      'あとで聴く',
      '学習用',
      '勉強',
    ]);
    final fav = store.rootFolders[0];
    expect(fav.isFavoriteRoot, isTrue);
    expect(store.showsIn(fav.id).map((s) => s.feedURL), [
      'http://127.0.0.1:8765/feed-a.xml',
      'local://imported-files',
    ]);
    expect(
      store.episodesIn(fav.id).single.audioURL,
      'http://127.0.0.1:8765/b2.mp3',
    );
    final english = store.children(fav.id).single;
    expect(english.name, '英語');
    expect(store.showsIn(english.id).single.title, 'Show B');
    final math = store.children(store.rootFolders[3].id).single;
    expect(math.name, '数学');
    expect(store.showsIn(math.id).single.title, '番組A');

    // 番組: RSS 2件（エピソード付き）とローカル2件（識別子だけ）。二重にしない。
    expect(store.showCount, 4);
    expect(fetcher.fetched.toSet(), {
      'http://127.0.0.1:8765/feed-a.xml',
      'http://127.0.0.1:8765/feed-b.xml',
    });
    expect(fetcher.fetched.length, 2, reason: '同じフィードを2回取らない');
    expect(store.showByFeedURL('local://imported-files')!.title, 'ローカルファイル');
    expect(
      store.showByFeedURL('localfolder://ABC-KEY')!.title,
      AppStrings(AppLanguage.japanese).untitledShow,
    );
    expect(
      store.episodesOfShow(store.showByFeedURL('local://imported-files')!.id),
      isEmpty,
    );
    final a = store.showByFeedURL('http://127.0.0.1:8765/feed-a.xml')!;
    expect(store.episodesOfShow(a.id).map((e) => e.title), [
      '第1話',
      AppStrings(AppLanguage.japanese).untitledEpisode,
    ]);
    expect(result.createdShows, 4);
    expect(result.localShowsWithoutFiles, 2);

    // エピソードの状態。
    final a1 = store.episodeByAudioURL('http://127.0.0.1:8765/a1.mp3')!;
    expect(
      (
        a1.isPlayed,
        a1.playbackPosition,
        a1.totalDuration,
        a1.isNew,
        a1.isFavorite,
      ),
      (true, 0.0, 1800.5, false, true),
    );
    final b1 = store.episodeByAudioURL('http://127.0.0.1:8765/b1.mp3')!;
    expect(
      (
        b1.isPlayed,
        b1.playbackPosition,
        b1.totalDuration,
        b1.isNew,
        b1.isFavorite,
      ),
      (false, 321.25, 0.0, true, false),
    );
    expect(result.restoredEpisodeStates, 2);

    // 設定。
    expect(language.language, AppLanguage.japanese);
    expect(settings.shakeRewindSeconds, 30);
    expect(settings.folderOrderOption, FolderOrderOption.date);
    expect(settings.episodeOrderOption, EpisodeOrderOption.name);
    expect(
      (settings.folderSortAscending, settings.episodeSortAscending),
      (false, true),
    );
    expect(
      (settings.enableHapticFeedback, settings.hapticIntensity),
      (true, HapticIntensity.strong),
    );
    expect((settings.enableSoundFeedback, settings.soundVolume), (true, 0.25));
    expect(
      (settings.skipPlayedEpisodes, settings.hidePlayedEpisodes),
      (true, false),
    );

    // 2回目: 番組もエピソードもフォルダも増えない（Swift 版は「(3)」が増えた）。
    final folderCount = store.folderCount;
    await LibraryTransfer.importLibrary(
      payload: payload,
      store: store,
      settings: settings,
      languageSettings: language,
      fetcher: fetcher,
      isPaid: true,
    );
    expect(store.showCount, 4);
    expect(store.episodes.length, 4);
    expect(store.folderCount, folderCount);
    expect(store.rootFolders.map((f) => f.name), [
      'お気に入り',
      'あとで聴く',
      '学習用',
      '勉強',
    ]);
  });

  test('フィードを1件でも取れなければ、何も書かない', () async {
    final payload = LibraryExport.decode(
      File('test/fixtures/swift_export_v2.json').readAsStringSync(),
    );
    final fetcher = FixtureFetcher()
      ..failing.add('http://127.0.0.1:8765/feed-b.xml');
    await expectLater(
      LibraryTransfer.importLibrary(
        payload: payload,
        store: store,
        settings: settings,
        languageSettings: language,
        fetcher: fetcher,
        isPaid: true,
      ),
      throwsA(
        isA<LibraryImportFeedException>().having(
          (e) => e.feedURL,
          'feedURL',
          'http://127.0.0.1:8765/feed-b.xml',
        ),
      ),
    );
    expect(store.folderCount, 3);
    expect(store.showCount, 0);
    expect(settings.shakeRewindSeconds, 15);
  });

  test('FREE の上限に当たると、Swift と同じくそこまでで止まる', () async {
    final payload = LibraryExport.decode(
      File('test/fixtures/swift_export_v2.json').readAsStringSync(),
    );
    await expectLater(
      LibraryTransfer.importLibrary(
        payload: payload,
        store: store,
        settings: settings,
        languageSettings: language,
        fetcher: FixtureFetcher(),
        isPaid: false,
      ),
      throwsA(isA<PlanLimitExceeded>()),
    );
    // 上限に当たったところまでを残す。
    expect(store.folderCount, 4);
  });

  test('Flutter の書き出しは、取り込み直すと同じ構成になる（Swift 検証用の見本も書く）', () async {
    // 元のライブラリを作る。
    final [fav, later, study] = store.rootFolders;
    final a = (await store.addShow(
      title: '番組A',
      feedURL: 'http://127.0.0.1:8765/feed-a.xml',
      folderId: later.id,
      isPaid: true,
    )).show;
    final b = (await store.addShow(
      title: 'Show B',
      feedURL: 'http://127.0.0.1:8765/feed-b.xml',
      isPaid: true,
    )).show;
    final local = (await store.addShow(
      title: 'ローカルファイル',
      feedURL: 'local://imported-files',
      folderId: study.id,
      isPaid: true,
    )).show;
    await store.insertEpisodes(a.id, const [
      EpisodeDraft(title: '第1話', audioURL: 'http://127.0.0.1:8765/a1.mp3'),
      EpisodeDraft(title: '第2話', audioURL: 'http://127.0.0.1:8765/a2.mp3'),
    ]);
    final [b1, b2] = await store.insertEpisodes(b.id, const [
      EpisodeDraft(title: 'B one', audioURL: 'http://127.0.0.1:8765/b1.mp3'),
      EpisodeDraft(title: 'B two', audioURL: 'http://127.0.0.1:8765/b2.mp3'),
    ]);
    await store.insertEpisodes(local.id, const [
      EpisodeDraft(
        title: 'local',
        audioURL: 'local://3F2A',
        downloadedAudioPath: '/x/y.mp3',
      ),
    ]);
    b1
      ..playbackPosition = 42.5
      ..totalDuration = 900;
    b2.isFavorite = true;
    await store.saveEpisodes([b1, b2]);
    final child = await store.createFolder(
      name: '子フォルダ',
      iconName: 'book',
      parentId: later.id,
      isPaid: true,
    );
    await store.linkEpisodeToFolder(b2.id, child.id);
    await store.linkShowToFolder(b.id, child.id);
    settings
      ..shakeRewindSeconds = 45
      ..hidePlayedEpisodes = true;

    final export = LibraryTransfer.buildExport(
      store: store,
      settings: settings,
      language: AppLanguage.english,
      selectedFolderIds: {for (final f in store.folders) f.id},
      selectedShowIds: {for (final s in store.shows) s.id},
      now: DateTime.utc(2026, 12, 23, 9, 48, 0, 123),
    );
    final text = export.encode();
    expect(
      text,
      contains('"exportedAt": "2026-12-23T09:48:00Z"'),
      reason: '小数秒を書かない',
    );
    expect(export.rootFolders.map((f) => f.name), ['お気に入り', 'あとで聴く', '学習用']);
    expect(export.orphanShowFeedURLs, isEmpty, reason: '全フォルダを選べば、番組は枝に含まれる');
    expect(export.showAssignments, isEmpty);
    expect(export.episodeStates.map((s) => s.audioURL), [
      'http://127.0.0.1:8765/b1.mp3',
      'http://127.0.0.1:8765/b2.mp3',
    ]);
    Directory('build').createSync(recursive: true);
    File('build/flutter_export_sample.json').writeAsStringSync(text);

    // 別の空ライブラリへ取り込む。
    final target = await openStore();
    final decoded = LibraryExport.decode(text);
    await LibraryTransfer.importLibrary(
      payload: decoded,
      store: target,
      settings: settings,
      languageSettings: language,
      fetcher: FixtureFetcher(),
      isPaid: true,
    );
    expect(target.rootFolders.map((f) => f.name), ['お気に入り', 'あとで聴く', '学習用']);
    final tLater = target.rootFolders[1];
    expect(target.showsIn(tLater.id).single.title, '番組A');
    final tChild = target.children(tLater.id).single;
    expect((tChild.name, tChild.iconName), ('子フォルダ', 'book'));
    expect(
      target.showsIn(tChild.id).single.feedURL,
      'http://127.0.0.1:8765/feed-b.xml',
    );
    expect(
      target.episodesIn(tChild.id).single.audioURL,
      'http://127.0.0.1:8765/b2.mp3',
    );
    expect(
      target.showsIn(target.rootFolders[2].id).single.feedURL,
      'local://imported-files',
    );
    final tb1 = target.episodeByAudioURL('http://127.0.0.1:8765/b1.mp3')!;
    expect((tb1.playbackPosition, tb1.totalDuration), (42.5, 900.0));
    expect(
      target.episodeByAudioURL('http://127.0.0.1:8765/b2.mp3')!.isFavorite,
      isTrue,
    );
    expect(language.language, AppLanguage.english);
    expect(
      (settings.shakeRewindSeconds, settings.hidePlayedEpisodes),
      (45, true),
    );
    await target.close();
  });

  test('部分書き出し: 子だけ・番組だけを選ぶ', () async {
    final [_, later, study] = store.rootFolders;
    final child = await store.createFolder(
      name: '子',
      parentId: later.id,
      isPaid: true,
    );
    final grand = await store.createFolder(
      name: '孫',
      parentId: child.id,
      isPaid: true,
    );
    final inGrand = (await store.addShow(
      title: 'G',
      feedURL: 'https://g',
      folderId: grand.id,
      isPaid: true,
    )).show;
    final orphan = (await store.addShow(
      title: 'O',
      feedURL: 'https://o',
      isPaid: true,
    )).show;
    final inStudy = (await store.addShow(
      title: 'S',
      feedURL: 'https://s',
      folderId: study.id,
      isPaid: true,
    )).show;

    // 親と子を両方選んでも、枝は親1本。
    var e = LibraryTransfer.buildExport(
      store: store,
      settings: settings,
      language: AppLanguage.japanese,
      selectedFolderIds: {child.id, grand.id},
      selectedShowIds: {inGrand.id, orphan.id, inStudy.id},
    );
    expect(e.rootFolders.map((f) => f.name), ['子']);
    expect(e.rootFolders.single.children.single.assignedShowFeedURLs, [
      'https://g',
    ]);
    expect(e.orphanShowFeedURLs, ['https://o']);
    expect(e.showAssignments.single.feedURL, 'https://s');
    expect(e.showAssignments.single.pathFromRoot, [
      '学習用',
    ], reason: 'Flutter はルート名を含める');

    // 番組だけ。
    e = LibraryTransfer.buildExport(
      store: store,
      settings: settings,
      language: AppLanguage.japanese,
      selectedFolderIds: {},
      selectedShowIds: {inGrand.id},
      includeSettings: false,
    );
    expect(e.rootFolders, isEmpty);
    expect(e.showAssignments.single.pathFromRoot, ['あとで聴く', '子', '孫']);
    expect(e.settings, isNull);
    expect(e.encode(), isNot(contains('"settings"')));
  });

  test('Swift の必須項目が無い JSON は読まない', () {
    expect(
      () => LibraryExport.decode('{"version":2,"rootFolders":[]}'),
      throwsFormatException,
    );
    expect(
      () => LibraryExport.decode(
        '{"version":2,"exportedAt":"2026-12-23T09:48:00.5Z","rootFolders":[]}',
      ),
      returnsNormally,
    );
    expect(
      () => LibraryExport.decode(
        '{"version":2,"exportedAt":"2026-12-23T09:48:00Z","rootFolders":[{"name":"x"}]}',
      ),
      throwsFormatException,
    );
  });
}
