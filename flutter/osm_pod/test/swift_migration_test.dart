import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:osm_pod/data/library_database.dart';
import 'package:osm_pod/data/library_store.dart';
import 'package:osm_pod/data/swift_migration.dart';
import 'package:osm_pod/l10n/app_language.dart';
import 'package:osm_pod/l10n/app_strings.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// ネイティブ側（`SwiftLibraryMigration.readLibrary`）が返す形。
String swiftLibrary() => jsonEncode({
  'shows': [
    {
      'title': 'COTEN RADIO',
      'feedURL': 'https://a/coten.xml',
      'artworkURL': 'https://a/coten.jpg',
      'createdAt': 1700000000000,
      'isNew': true,
      'episodes': [
        {
          'number': 1,
          'title': '吉田松陰 #1',
          'audioURL': 'https://a/1.mp3',
          'artworkURL': null,
          'publishedAt': 1700000100000,
          'summary': '概要',
          'playbackPosition': 125.5,
          'totalDuration': 3600.0,
          'sortOrder': 0,
          'isPlayed': false,
          'isFavorite': true,
          'isNew': true,
          'downloadedAudioPath': '/var/mobile/Containers/Data/Application/X/Library/Application Support/EpisodeDownloads/1.mp3',
        },
        {
          'number': null,
          'title': '吉田松陰 #2',
          'audioURL': 'https://a/2.mp3',
          'artworkURL': null,
          'publishedAt': null,
          'summary': '',
          'playbackPosition': 0,
          'totalDuration': 0,
          'sortOrder': 1,
          'isPlayed': true,
          'isFavorite': false,
          'isNew': false,
          'downloadedAudioPath': null,
        },
      ],
    },
    {
      'title': '鉄道の音',
      'feedURL': 'https://a/rail.xml',
      'artworkURL': null,
      'createdAt': 1700000200000,
      'isNew': false,
      'episodes': <Object>[],
    },
  ],
  // 子を親より先に並べても入る。
  'folders': [
    {
      'key': 0,
      'parentKey': 1,
      'name': '人物、出来事',
      'iconName': 'folder',
      'sortOrder': 0,
      'createdAt': 1700000300000,
      'isFavorite': true,
      'isNew': false,
      'isFavoriteRoot': false,
      'showFeedURLs': ['https://a/coten.xml'],
      'episodeAudioURLs': <String>[],
    },
    {
      'key': 1,
      'parentKey': null,
      'name': 'COTEN',
      'iconName': 'book.closed',
      'sortOrder': 1,
      'createdAt': 1700000400000,
      'isFavorite': false,
      'isNew': false,
      'isFavoriteRoot': false,
      'showFeedURLs': <String>[],
      'episodeAudioURLs': ['https://a/2.mp3'],
    },
    {
      'key': 2,
      'parentKey': null,
      'name': 'お気に入り',
      'iconName': 'star',
      'sortOrder': 0,
      'createdAt': 1700000500000,
      'isFavorite': false,
      'isNew': false,
      'isFavoriteRoot': true,
      'showFeedURLs': ['https://a/rail.xml'],
      'episodeAudioURLs': <String>[],
    },
  ],
  'pins': [
    {'hostKey': 2, 'targetKey': 0, 'sortOrder': 0},
  ],
});

void main() {
  sqfliteFfiInit();
  late Directory dir;
  late String path;
  late SharedPreferencesAsync prefs;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('osm_pod_migration_test');
    path = '${dir.path}/library.sqlite';
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    prefs = SharedPreferencesAsync();
  });
  tearDown(() => dir.delete(recursive: true));

  Future<Database> openDb() =>
      LibraryDatabase.open(path: path, factory: databaseFactoryFfi);

  test('Swift 版のライブラリを、番組・回・フォルダ・ショートカットまでそのまま写す', () async {
    final db = await openDb();
    var reads = 0;
    final count = await SwiftLibraryMigration.runIfNeeded(db, prefs, () async {
      reads++;
      return swiftLibrary();
    });
    expect(count, 2);
    final store = await LibraryStore.load(db);

    final coten = store.showByFeedURL('https://a/coten.xml')!;
    expect(coten.title, 'COTEN RADIO');
    expect(coten.artworkURL, 'https://a/coten.jpg');
    final first = store.episodeByAudioURL('https://a/1.mp3')!;
    expect(first.showId, coten.id);
    expect(
      (first.number, first.title, first.summary, first.isFavorite, first.isNew),
      (1, '吉田松陰 #1', '概要', true, true),
    );
    expect((first.playbackPosition, first.totalDuration), (125.5, 3600.0));
    expect(first.publishedAt?.millisecondsSinceEpoch, 1700000100000);
    expect(first.downloadedAudioPath, endsWith('EpisodeDownloads/1.mp3'));
    expect(store.episodeByAudioURL('https://a/2.mp3')!.isPlayed, isTrue);

    expect(
      store.rootFolders.map((f) => f.name),
      unorderedEquals(['COTEN', 'お気に入り']),
    );
    final cotenFolder = store.rootFolders.firstWhere((f) => f.name == 'COTEN');
    expect(cotenFolder.iconName, 'book.closed');
    final child = store.children(cotenFolder.id).single;
    expect((child.name, child.isFavorite), ('人物、出来事', true));
    expect(store.showsIn(child.id).single.title, 'COTEN RADIO');
    expect(store.episodesIn(cotenFolder.id).single.title, '吉田松陰 #2');
    final favorites = store.rootFolders.firstWhere((f) => f.isFavoriteRoot);
    expect(store.showsIn(favorites.id).single.title, '鉄道の音');
    expect(store.pinsOfHost(favorites.id).single.targetId, child.id);

    // 2回目は読まない。
    expect(
      await SwiftLibraryMigration.runIfNeeded(db, prefs, () async {
        reads++;
        return swiftLibrary();
      }),
      isNull,
    );
    expect(reads, 1);
  });

  test('Swift 版のストアが無ければ（新しく入れた人）、何もせず二度と見ない', () async {
    final db = await openDb();
    expect(
      await SwiftLibraryMigration.runIfNeeded(db, prefs, () async => null),
      isNull,
    );
    expect(await prefs.getBool(SwiftLibraryMigration.doneKey), isTrue);
  });

  test('読めなかったら印を立てず、次の起動で既定のフォルダを置き換えて写す', () async {
    var db = await openDb();
    expect(
      await SwiftLibraryMigration.runIfNeeded(
        db,
        prefs,
        () async => throw PlatformException(code: 'swiftLibrary'),
      ),
      isNull,
    );
    expect(await prefs.getBool(SwiftLibraryMigration.doneKey), isNull);
    // その起動では既定のフォルダが作られる。
    final store = await LibraryStore.load(db);
    await store.seedDefaultFoldersIfEmpty(AppStrings(AppLanguage.japanese));
    expect(store.rootFolders, hasLength(3));
    await db.close();

    db = await openDb();
    expect(
      await SwiftLibraryMigration.runIfNeeded(
        db,
        prefs,
        () async => swiftLibrary(),
      ),
      2,
    );
    final again = await LibraryStore.load(db);
    expect(
      again.rootFolders.map((f) => f.name),
      unorderedEquals(['COTEN', 'お気に入り']),
    );
  });

  test('すでに番組があれば（Flutter 版を使っている）、読まずに印だけ立てる', () async {
    final db = await openDb();
    final store = await LibraryStore.load(db);
    await store.addShow(title: '番組', feedURL: 'https://x/f', isPaid: true);
    var reads = 0;
    expect(
      await SwiftLibraryMigration.runIfNeeded(db, prefs, () async {
        reads++;
        return swiftLibrary();
      }),
      isNull,
    );
    expect(reads, 0);
    expect(await prefs.getBool(SwiftLibraryMigration.doneKey), isTrue);
  });
}
