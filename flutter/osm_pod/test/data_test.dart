import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:osm_pod/data/feed_url.dart';
import 'package:osm_pod/data/library_database.dart';
import 'package:osm_pod/data/library_store.dart';
import 'package:osm_pod/data/local_audio_url.dart';
import 'package:osm_pod/data/plan_limits.dart';
import 'package:osm_pod/l10n/app_language.dart';
import 'package:osm_pod/l10n/app_strings.dart';
import 'package:osm_pod/settings/app_settings.dart';
import 'package:osm_pod/settings/plan_store.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();
  late Directory dir;
  late String path;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('osm_pod_data_test');
    path = '${dir.path}/library.sqlite';
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
  });
  tearDown(() => dir.delete(recursive: true));

  Future<LibraryStore> open() async => LibraryStore.load(
    await LibraryDatabase.open(path: path, factory: databaseFactoryFfi),
  );

  test('閉じて開き直してもライブラリが残る', () async {
    var store = await open();
    await store.seedDefaultFoldersIfEmpty(AppStrings(AppLanguage.japanese));
    final later = store.rootFolders[1];
    final show = (await store.addShow(
      title: '番組A',
      feedURL: 'https://a.example/feed',
      folderId: later.id,
      isPaid: false,
    )).show;
    final [ep1, ep2] = await store.insertEpisodes(show.id, const [
      EpisodeDraft(
        title: '第1話',
        audioURL: 'https://a.example/1.mp3',
        number: 1,
      ),
      EpisodeDraft(
        title: '第2話',
        audioURL: 'https://a.example/2.mp3',
        number: 2,
      ),
    ]);
    ep1
      ..playbackPosition = 123.5
      ..totalDuration = 600
      ..isPlayed = true;
    await store.saveEpisode(ep1);
    final child = await store.createFolder(
      name: '子',
      parentId: later.id,
      isPaid: false,
    );
    await store.linkEpisodeToFolder(ep2.id, child.id);
    final favorites = store.rootFolders.first;
    later.isFavorite = true;
    await store.saveFolder(later);
    await store.addPin(hostId: favorites.id, targetId: later.id);
    await store.close();

    store = await open();
    expect(store.rootFolders.map((f) => f.name), ['お気に入り', 'あとで聴く', '学習用']);
    expect(store.showsIn(store.rootFolders[1].id).single.title, '番組A');
    final reloaded = store.episodeByAudioURL('https://a.example/1.mp3')!;
    expect(reloaded.playbackPosition, 123.5);
    expect(reloaded.totalDuration, 600);
    expect(reloaded.isPlayed, isTrue);
    expect(store.children(store.rootFolders[1].id).single.name, '子');
    expect(store.episodesIn(child.id).single.title, '第2話');
    expect(
      store.pinsOfHost(store.rootFolders.first.id).single.targetId,
      later.id,
    );
    expect(store.folder(later.id)!.isFavorite, isTrue);
    await store.close();
  });

  test('既定フォルダ3件は、フォルダが0件のときだけ入る', () async {
    final store = await open();
    expect(
      await store.seedDefaultFoldersIfEmpty(AppStrings(AppLanguage.english)),
      isTrue,
    );
    final roots = store.rootFolders;
    expect(roots.map((f) => f.name), [
      'Favorites',
      'Listen Later',
      'For Study',
    ]);
    expect(roots.map((f) => f.iconName), ['star', 'clock', 'book.closed']);
    expect(roots.map((f) => f.isFavoriteRoot), [true, false, false]);
    expect(
      await store.seedDefaultFoldersIfEmpty(AppStrings(AppLanguage.english)),
      isFalse,
    );
    expect(store.folderCount, 3);
    await store.close();

    // 既存フォルダが1件でもあれば入れない。
    final other = '${dir.path}/other.sqlite';
    final store2 = LibraryStore.load(
      await LibraryDatabase.open(path: other, factory: databaseFactoryFfi),
    );
    final s2 = await store2;
    await s2.createFolder(name: '自分のフォルダ', isPaid: false);
    expect(
      await s2.seedDefaultFoldersIfEmpty(AppStrings(AppLanguage.japanese)),
      isFalse,
    );
    expect(s2.folderCount, 1);
    await s2.close();
  });

  test('同じ feedURL の番組は二重にならない（前後の空白は同じとみなす）', () async {
    final store = await open();
    await store.seedDefaultFoldersIfEmpty(AppStrings(AppLanguage.japanese));
    final [fav, later, _] = store.rootFolders;
    final first = await store.addShow(
      title: 'A',
      feedURL: 'https://a.example/feed',
      folderId: fav.id,
      isPaid: false,
    );
    final again = await store.addShow(
      title: 'A2',
      feedURL: '  https://a.example/feed\n',
      folderId: later.id,
      isPaid: false,
    );
    expect(first.created, isTrue);
    expect(again.created, isFalse);
    expect(again.show.id, first.show.id);
    expect(store.showCount, 1);
    expect(store.foldersOfShow(first.show.id).map((f) => f.id), [
      fav.id,
      later.id,
    ]);
    // 大文字小文字や末尾 / の違いは Swift 版と同じく別の番組。
    expect(
      FeedURL.isRegistered('https://a.example/feed/', store.existingFeedURLs),
      isFalse,
    );
    // 同じ audioURL のエピソードも二重にしない。
    await store.insertEpisodes(first.show.id, const [
      EpisodeDraft(title: 'x', audioURL: 'u1'),
    ]);
    final dup = await store.insertEpisodes(first.show.id, const [
      EpisodeDraft(title: 'x', audioURL: 'u1'),
      EpisodeDraft(title: 'y', audioURL: 'u2'),
    ]);
    expect(dup.map((e) => e.audioURL), ['u2']);
    await store.close();
  });

  test('FREE の上限は番組3件・フォルダ5件（既定フォルダも数える）', () async {
    final store = await open();
    await store.seedDefaultFoldersIfEmpty(AppStrings(AppLanguage.japanese));
    await store.createFolder(name: '4', isPaid: false);
    await store.createFolder(name: '5', isPaid: false);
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
    await store.createFolder(name: '6', isPaid: true);
    for (var i = 0; i < 3; i++) {
      await store.addShow(title: '$i', feedURL: 'https://x/$i', isPaid: false);
    }
    await expectLater(
      store.addShow(title: '4', feedURL: 'https://x/4', isPaid: false),
      throwsA(isA<PlanLimitExceeded>()),
    );
    // 上限でも、登録済み番組の再登録（フォルダへのつながり）はできる。
    final again = await store.addShow(
      title: '0',
      feedURL: 'https://x/0',
      isPaid: false,
    );
    expect(again.created, isFalse);
    await store.addShow(title: '4', feedURL: 'https://x/4', isPaid: true);
    expect(store.showCount, 4);
    await store.close();
  });

  test('削除: 番組でエピソードも消え、フォルダで子とピンが消え、ピン先の星が外れる', () async {
    final store = await open();
    await store.seedDefaultFoldersIfEmpty(AppStrings(AppLanguage.japanese));
    final [fav, later, study] = store.rootFolders;
    final show = (await store.addShow(
      title: 'A',
      feedURL: 'f',
      folderId: later.id,
      isPaid: true,
    )).show;
    final [ep] = await store.insertEpisodes(show.id, const [
      EpisodeDraft(title: 'e', audioURL: 'a'),
    ]);
    await store.linkEpisodeToFolder(ep.id, study.id);
    final child = await store.createFolder(
      name: 'c',
      parentId: later.id,
      isPaid: true,
    );
    study.isFavorite = true;
    await store.saveFolder(study);
    await store.addPin(hostId: fav.id, targetId: study.id);

    await store.deleteFolder(later.id);
    expect(store.folder(child.id), isNull);
    expect(store.show(show.id), isNotNull, reason: 'フォルダを消しても番組は残る');

    await store.deleteShow(show.id);
    expect(store.episode(ep.id), isNull);
    expect(store.episodesIn(study.id), isEmpty);

    await store.deleteFolder(fav.id);
    expect(store.folder(study.id)!.isFavorite, isFalse);
    await store.close();

    final reopened = await open();
    expect(reopened.folderCount, 1);
    expect(reopened.folder(study.id)!.isFavorite, isFalse);
    expect(reopened.episodes, isEmpty);
    await reopened.close();
  });

  test('データベースを開けないときはファイルを消さない', () async {
    final file = File(path)
      ..writeAsBytesSync(List<int>.generate(4096, (i) => i % 251));
    final before = file.readAsBytesSync();
    await expectLater(open(), throwsA(isA<LibraryOpenException>()));
    expect(file.existsSync(), isTrue);
    expect(file.readAsBytesSync(), before);
  });

  test('お気に入りの識別: フラグ、または言語別の既定名（移行）', () async {
    final store = await open();
    final named = await store.createFolder(name: 'Yêu thích', isPaid: true);
    final other = await store.createFolder(name: 'Favorites 2', isPaid: true);
    final child = await store.createFolder(
      name: 'お気に入り',
      parentId: other.id,
      isPaid: true,
    );
    expect(LibraryStore.isFavoriteLibrarySection(named), isTrue);
    expect(LibraryStore.isFavoriteLibrarySection(other), isFalse);
    expect(
      LibraryStore.isFavoriteLibrarySection(child),
      isFalse,
      reason: 'ルートだけ',
    );
    await store.close();
  });

  test('ローカル URL の判定', () {
    expect(LocalAudioRef.parse('local://3F2A'), isA<CopiedLocalAudio>());
    expect(
      (LocalAudioRef.parse(
        'localfile://abc',
      ) as BookmarkedLocalFile).bookmarkKey,
      'abc',
    );
    final f = LocalAudioRef.parse(
      'localfolder://key1/sub dir.mp3',
    ) as BookmarkedFolderFile;
    expect((f.bookmarkKey, f.fileName), ('key1', 'sub dir.mp3'));
    expect(LocalAudioRef.parse('localfile://show/uuid'), isNull);
    expect(LocalAudioRef.parse('localfolder://key1'), isNull);
    expect(LocalAudioRef.parse('https://x/a.mp3'), isNull);
    expect(
      LocalAudioURL.isLocalShowFeedURL(LocalAudioURL.importedFilesShowFeedURL),
      isTrue,
    );
    expect(LocalAudioURL.isLocalShowFeedURL('localfolder://key1'), isTrue);
    expect(LocalAudioURL.isLocalShowFeedURL('https://x/feed'), isFalse);
    expect(
      PlanLimits.canRegisterAnotherShow(isPaid: false, showCount: 2),
      isTrue,
    );
    expect(
      PlanLimits.canRegisterAnotherShow(isPaid: false, showCount: 3),
      isFalse,
    );
  });

  test('設定の既定値と保存（Swift と同じキー）', () async {
    final prefs = SharedPreferencesAsync();
    var s = await AppSettings.load(prefs);
    expect(s.dateFormat.rawValue, 'yyyy/MM/dd');
    expect(s.shakeRewindSeconds, 15);
    expect(s.shakeRewindEnabled, isTrue);
    expect(s.folderOrderOption, FolderOrderOption.name);
    expect(s.episodeOrderOption, EpisodeOrderOption.date);
    expect((s.folderSortAscending, s.episodeSortAscending), (true, true));
    expect(
      (s.enableHapticFeedback, s.hapticIntensity),
      (false, HapticIntensity.medium),
    );
    expect((s.enableSoundFeedback, s.soundVolume), (false, 0.5));
    expect([
      s.skipPlayedEpisodes,
      s.hidePlayedEpisodes,
      s.autoPlayEnabled,
      s.randomModeEnabled,
      s.cloudSyncEnabled,
    ], everyElement(isFalse));
    expect(s.autoPlayOrder, AutoPlayOrder.newest);

    await prefs.setString('folderOrderOption', 'manual');
    await prefs.setDouble('shakeRewindSeconds', 0);
    s = await AppSettings.load(prefs);
    expect(s.folderOrderOption, FolderOrderOption.name);
    expect(s.shakeRewindSeconds, 15);

    s
      ..shakeRewindSeconds = 500
      ..autoPlayOrder = AutoPlayOrder.oldest
      ..autoPlayExcludedShowFeedURLs = {'f1'}
      ..lastCloudSyncDate = DateTime.utc(2026, 1, 2)
      ..setFolderExpanded(false, 'folder-1');
    await Future<void>.delayed(Duration.zero);
    expect(await prefs.getString('autoPlayOrder'), 'oldest');
    expect(
      await prefs.getDouble('lastCloudSyncDate'),
      DateTime.utc(2026, 1, 2).millisecondsSinceEpoch / 1000,
    );
    s = await AppSettings.load(prefs);
    expect(s.shakeRewindSeconds, 180);
    expect(s.autoPlayExcludedShowFeedURLs, {'f1'});
    expect(s.isFolderExpanded('folder-1', defaultValue: true), isFalse);
    expect(s.isFolderExpanded('folder-2', defaultValue: true), isTrue);

    final startup = await StartupSettings.load(prefs);
    expect((startup.showStartup, startup.showUsage), (true, true));
    startup.showStartup = false;
    expect(startup.showUsage, isFalse, reason: 'スタートアップをオフにすると使い方もオフ');

    final consent = await SearchConsent.load(prefs);
    expect(consent.hasCurrentDecision, isFalse);
    consent.deny();
    expect((consent.hasCurrentDecision, consent.isGranted), (true, false));
    await Future<void>.delayed(Duration.zero);
    expect(await prefs.getInt('privacy.searchConsent.version'), -1);

    final plan = await PlanStore.load(prefs);
    expect(plan.plan, AppPlan.free);
    plan.setPlan(AppPlan.paid);
    await Future<void>.delayed(Duration.zero);
    expect(await prefs.getString('osmPod_plan'), 'paid');
  });
}
