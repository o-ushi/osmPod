import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:osm_pod/data/folder_merge.dart';
import 'package:osm_pod/data/library_database.dart';
import 'package:osm_pod/data/library_store.dart';
import 'package:osm_pod/l10n/app_language.dart';
import 'package:osm_pod/l10n/app_strings.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

const ja = AppStrings(AppLanguage.japanese);

void main() {
  sqfliteFfiInit();
  late Directory dir;
  late LibraryStore store;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('osm_pod_folder_merge_test');
    store = await LibraryStore.load(
      await LibraryDatabase.open(
        path: '${dir.path}/l.sqlite',
        factory: databaseFactoryFfi,
      ),
    );
    await store.seedDefaultFoldersIfEmpty(ja);
  });
  tearDown(() async {
    await store.close();
    await dir.delete(recursive: true);
  });

  test('既定フォルダは言語違い・「(n)」付き・単数形も同じとみなす', () {
    for (final name in [
      'お気に入り',
      'Favorites',
      'Favorite',
      'Yêu thích',
      'お気に入り (2)',
    ]) {
      expect(
        FolderMerge.kindOfName(name),
        DefaultFolderKind.favorites,
        reason: name,
      );
    }
    expect(
      FolderMerge.kindOfName('Listen Later (3)'),
      DefaultFolderKind.listenLater,
    );
    expect(FolderMerge.kindOfName('For Study'), DefaultFolderKind.study);
    expect(FolderMerge.kindOfName('仕事'), isNull);
    final [fav, later, _] = store.rootFolders;
    expect(
      FolderMerge.find(store.rootFolders, 'Favorites', atRoot: true)?.id,
      fav.id,
    );
    expect(
      FolderMerge.find(store.rootFolders, 'Listen Later', atRoot: true)?.id,
      later.id,
    );
    expect(FolderMerge.find(store.rootFolders, '仕事', atRoot: true), isNull);
  });

  test('起動時の片付け: 増えた既定フォルダを中身ごと1つにまとめる', () async {
    final [fav, later, study] = store.rootFolders;
    final a = (await store.addShow(
      title: 'A',
      feedURL: 'https://x/a',
      isPaid: true,
    )).show;
    final b = (await store.addShow(
      title: 'B',
      feedURL: 'https://x/b',
      isPaid: true,
    )).show;
    final [e] = await store.insertEpisodes(a.id, const [
      EpisodeDraft(title: 'e', audioURL: 'https://x/e'),
    ]);
    final favEn = await store.createFolder(
      name: 'Favorites',
      iconName: 'star',
      isPaid: true,
    );
    final fav2 = await store.createFolder(
      name: 'お気に入り (2)',
      iconName: 'star',
      isPaid: true,
    );
    final laterEn = await store.createFolder(
      name: 'Listen Later',
      isPaid: true,
    );
    final studyEn = await store.createFolder(
      name: 'For Study (2)',
      isPaid: true,
    );
    final work = await store.createFolder(name: '仕事', isPaid: true);
    await store.linkShowToFolder(a.id, favEn.id);
    await store.linkEpisodeToFolder(e.id, fav2.id);
    await store.linkShowToFolder(b.id, laterEn.id);
    final child = await store.createFolder(
      name: '英語',
      parentId: studyEn.id,
      isPaid: true,
    );
    // 片方の「お気に入り」に留めたショートカットも移る。
    await store.addPin(hostId: favEn.id, targetId: work.id);

    final merged = await FolderMerge.mergeDuplicateDefaultFolders(store);

    expect(merged, 4);
    expect(store.rootFolders.map((f) => f.name), [
      ja.defaultFolderFavorites,
      ja.defaultFolderListenLater,
      ja.defaultFolderStudy,
      '仕事',
    ]);
    expect(store.rootFolders.map((f) => f.id), [
      fav.id,
      later.id,
      study.id,
      work.id,
    ]);
    expect(store.folder(fav.id)!.isFavoriteRoot, isTrue);
    expect(store.showsIn(fav.id).map((s) => s.id), [a.id]);
    expect(store.episodesIn(fav.id).map((x) => x.id), [e.id]);
    expect(store.showsIn(later.id).map((s) => s.id), [b.id]);
    expect(store.children(study.id).map((f) => f.id), [child.id]);
    expect(store.pinsOfHost(fav.id).map((p) => p.targetId), [work.id]);
    expect(store.showCount, 2, reason: '番組は消えない');

    // 2回目は何もしない。
    expect(await FolderMerge.mergeDuplicateDefaultFolders(store), 0);
  });

  test('まとめる先に同じ名前の子フォルダがあれば、それもまとめる', () async {
    final [fav, _, _] = store.rootFolders;
    final a = (await store.addShow(
      title: 'A',
      feedURL: 'https://x/a',
      isPaid: true,
    )).show;
    final english = await store.createFolder(
      name: '英語',
      parentId: fav.id,
      isPaid: true,
    );
    final favEn = await store.createFolder(name: 'Favorites', isPaid: true);
    final english2 = await store.createFolder(
      name: '英語',
      parentId: favEn.id,
      isPaid: true,
    );
    await store.linkShowToFolder(a.id, english2.id);

    await FolderMerge.mergeDuplicateDefaultFolders(store);

    expect(store.children(fav.id).map((f) => f.id), [english.id]);
    expect(store.showsIn(english.id).map((s) => s.id), [a.id]);
  });

  test('「(n)」付きだけが残ったら、「(n)」を外す', () async {
    final [fav, _, _] = store.rootFolders;
    await store.deleteFolder(fav.id);
    await store.createFolder(name: 'Favorites (2)', isPaid: true);
    await store.createFolder(name: 'Favorites (3)', isPaid: true);
    await FolderMerge.mergeDuplicateDefaultFolders(store);
    expect(
      store.rootFolders
          .where((f) => FolderMerge.kindOf(f) == DefaultFolderKind.favorites)
          .map((f) => f.name),
      ['Favorites'],
    );
  });
}
