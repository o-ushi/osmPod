import 'dart:async';

import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoTextField;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:osm_pod/data/local_files.dart';
import 'package:osm_pod/screens/add_show/add_show_sheet.dart';
import 'package:osm_pod/screens/add_show/share_import_sheet.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/app_harness.dart';
import 'support/fake_show_services.dart';

/// 番組追加の画面（ステップ11）。
void main() {
  final dir = useTestEnvironment();

  /// 見える所まで動かしてから押す。
  Future<void> tapIt(WidgetTester tester, Finder f) async {
    await tester.ensureVisible(f);
    await tester.pumpAndSettle();
    await tester.tap(f);
  }

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 4; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pumpAndSettle();
    }
  }

  Future<Harness> open(
    WidgetTester tester, {
    Future<void> Function(Harness h)? seed,
    Future<void> Function(SharedPreferencesAsync prefs)? before,
    bool consent = true,
  }) async {
    setSize(tester, const Size(430, 1600), isPad: false);
    final h = await bootApp(
      tester,
      dir(),
      before: (p) async {
        await noGuides(p);
        if (!consent) await p.setInt('privacy.searchConsent.version', -1);
        await before?.call(p);
      },
      seed: seed,
    );
    h.itunes
      ..top = [FakeITunes.result(10, '人気の番組', 'https://p/top')]
      ..searchResults['英語'] = [
        FakeITunes.result(1, '英語の番組', 'https://e/en'),
        FakeITunes.result(2, '英会話', 'https://e/talk'),
      ];
    h.feeds
      ..add('https://e/en', '英語の番組')
      ..add('https://e/talk', '英会話')
      ..add('https://p/top', '人気の番組');
    await tester.pumpWidget(h.app());
    await tester.pumpAndSettle();
    return h;
  }

  Future<void> openFromMenu(WidgetTester tester) async {
    await tapIt(tester, find.bySemanticsLabel(ja.menuLabel));
    await tester.pumpAndSettle();
    await tapIt(tester, find.text(ja.addShow));
    await settle(tester);
  }

  Finder inSheet(Finder f) =>
      find.descendant(of: find.byType(AddShowSheet), matching: f);

  Future<void> chooseMethod(WidgetTester tester, String label) async {
    await tapIt(tester, inSheet(find.bySemanticsLabel(label)));
    await tester.pumpAndSettle();
  }

  Future<void> search(WidgetTester tester, String term) async {
    await tester.enterText(find.byKey(const ValueKey('searchField')), term);
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await settle(tester);
  }

  testWidgets('検索して ＋ で追加: 閉じずに「追加しました」、続けてもう1件', (tester) async {
    final h = await open(tester);
    await openFromMenu(tester);
    // 今日の1本が出ている（国コードは表示言語の jp）。
    expect(inSheet(find.text('人気の番組')), findsOneWidget);
    expect(h.itunes.requests.first.path, '/jp/rss/toppodcasts/limit=50/json');

    // 登録先を「学習用」に。
    final study = h.library.rootFolders[2];
    await tapIt(tester, find.byKey(ValueKey('targetFolder-${study.id}')));
    await tester.pumpAndSettle();

    await search(tester, '英語');
    expect(find.text(ja.searchResultsCount(2)), findsOneWidget);
    await tapIt(tester, find.bySemanticsLabel(ja.addShowQuickAdd('英語の番組')));
    await settle(tester);

    expect(find.text(ja.addShowAdded('英語の番組', study.name)), findsOneWidget);
    expect(find.byType(AddShowSheet), findsOneWidget); // 閉じない
    expect(h.library.showsIn(study.id).map((s) => s.title), ['英語の番組']);
    expect(h.library.episodesOfShow(h.library.shows.single.id), hasLength(3));
    // 追加した行は「登録済み」になり、＋ が消える。
    expect(find.bySemanticsLabel(ja.addShowQuickAdd('英語の番組')), findsNothing);

    await tapIt(tester, find.bySemanticsLabel(ja.addShowQuickAdd('英会話')));
    await settle(tester);
    expect(h.library.showsIn(study.id), hasLength(2));
  });

  testWidgets('ムードは表示言語の検索語で探す', (tester) async {
    final h = await open(tester);
    h.itunes.searchResults['英語学習 ポッドキャスト'] = [
      FakeITunes.result(3, 'ムードの番組', 'https://m/1'),
    ];
    await openFromMenu(tester);
    await tapIt(tester, find.byKey(const ValueKey('mood-english')));
    await settle(tester);
    expect(find.text('ムードの番組'), findsOneWidget);
    expect(h.itunes.requests.last.queryParameters['term'], '英語学習 ポッドキャスト');
    expect(h.itunes.requests.last.queryParameters['country'], 'jp');
  });

  testWidgets('プレビュー: 最新の回と似た番組を出し、登録先へ追加して閉じる', (tester) async {
    final h = await open(tester);
    h.itunes.searchResults['Education podcast'] = [
      FakeITunes.result(5, '関連の番組', 'https://s/1'),
    ];
    await openFromMenu(tester);
    await search(tester, '英語');
    await tapIt(tester, find.text('英会話'));
    await settle(tester);
    expect(find.text(ja.discoverPreviewTitle), findsOneWidget);
    expect(find.text('英会話 #1'), findsOneWidget); // 最新の回
    expect(find.text('関連の番組'), findsOneWidget);
    final favorites = h.library.rootFolders.first;
    expect(find.text(favorites.name), findsWidgets); // 登録先
    await tapIt(tester, find.text(ja.discoverAddShow));
    await settle(tester);
    expect(find.text(ja.discoverPreviewTitle), findsNothing);
    expect(find.text(ja.addShowAdded('英会話', favorites.name)), findsOneWidget);
    expect(h.library.showsIn(favorites.id).single.title, '英会話');
    // プレビューで読んだフィードを使い回す（2度読まない）。
    expect(h.feeds.fetched.where((u) => u == 'https://e/talk'), hasLength(1));
  });

  testWidgets('フォルダの ＋ から開くと、そのフォルダが登録先。RSS で追加し、二重登録しない', (tester) async {
    final h = await open(tester);
    final later = h.library.rootFolders[1];
    await tapIt(
      tester,
      find.bySemanticsLabel('${ja.addShowToThisFolder}: ${later.name}'),
    );
    await settle(tester);
    await chooseMethod(tester, ja.addShowMethodDirectRSS);

    await tester.enterText(
      find.byKey(const ValueKey('rssURL')),
      'https://e/en',
    );
    await tester.pump();
    await tapIt(tester, find.byKey(const ValueKey('rssAdd')));
    await settle(tester);
    expect(find.text(ja.addShowAdded('英語の番組', later.name)), findsOneWidget);
    expect(h.library.showsIn(later.id).single.title, '英語の番組');
    // 欄は空になり、続けて入れられる。
    final field = tester.widget<CupertinoTextField>(
      find.byKey(const ValueKey('rssURL')),
    );
    expect(field.controller!.text, isEmpty);

    // 同じ URL をもう一度 → 番組は増えない。
    await tester.enterText(
      find.byKey(const ValueKey('rssURL')),
      'https://e/en',
    );
    await tester.pump();
    await tapIt(tester, find.byKey(const ValueKey('rssAdd')));
    await settle(tester);
    expect(h.library.shows, hasLength(1));
    expect(h.library.showsIn(later.id), hasLength(1));

    // 使えない URL は理由を出す。
    await tester.enterText(find.byKey(const ValueKey('rssURL')), 'example.com');
    await tester.pump();
    await tapIt(tester, find.byKey(const ValueKey('rssAdd')));
    await settle(tester);
    expect(find.text(ja.invalidURLError), findsOneWidget);
  });

  testWidgets('「新しいフォルダ」で作ると、そのまま登録先になる', (tester) async {
    final h = await open(tester);
    await openFromMenu(tester);
    await tapIt(tester, find.byKey(const ValueKey('targetFolder-new')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(CupertinoTextField).last, '通勤');
    await tapIt(tester, find.bySemanticsLabel(ja.createFolder).last);
    await settle(tester);
    final created = h.library.folders.firstWhere((f) => f.name == '通勤');
    await search(tester, '英語');
    await tapIt(tester, find.bySemanticsLabel(ja.addShowQuickAdd('英語の番組')));
    await settle(tester);
    expect(h.library.showsIn(created.id).single.title, '英語の番組');
  });

  testWidgets('同意が無いと iTunes へ何も送らず、その場で同意を聞く。同意すると検索できる', (tester) async {
    final h = await open(tester, consent: false);
    await openFromMenu(tester);
    expect(find.text(ja.privacy.consentFooter), findsOneWidget);
    expect(find.byKey(const ValueKey('searchField')), findsNothing);
    expect(h.itunes.requests, isEmpty);

    await tapIt(tester, find.text(ja.privacy.consentAgreeButton));
    await settle(tester);
    expect(h.consent.isGranted, isTrue);
    expect(find.byKey(const ValueKey('searchField')), findsOneWidget);
  });

  testWidgets('FREE で4件目は止めて案内する', (tester) async {
    final h = await open(
      tester,
      seed: (h) async {
        for (var i = 0; i < 3; i++) {
          await h.library.addShow(
            title: '番組$i',
            feedURL: 'https://x/$i',
            isPaid: true,
          );
        }
      },
    );
    await openFromMenu(tester);
    await search(tester, '英語');
    await tapIt(tester, find.bySemanticsLabel(ja.addShowQuickAdd('英語の番組')));
    await settle(tester);
    expect(find.text(ja.showRegistrationLimitReached), findsOneWidget);
    expect(h.library.shows, hasLength(3));
  });

  group('Google AI', () {
    testWidgets('送信の確認でキャンセルすると Safari を開かない。送信なら AI モードの URL', (tester) async {
      final h = await open(tester);
      await openFromMenu(tester);
      await chooseMethod(tester, ja.addShowMethodGoogleAI);
      await tester.enterText(find.byKey(const ValueKey('googleTopic')), 'ベトナム');
      await tapIt(tester, find.byKey(const ValueKey('googleButton')));
      await tester.pumpAndSettle();
      expect(find.text(ja.sendToGoogleConfirmTitle), findsOneWidget);
      expect(
        find.text(ja.sendToGoogleConfirmMessage(topic: 'ベトナム')),
        findsOneWidget,
      );
      await tapIt(tester, find.byKey(const ValueKey('googleCancel')));
      await tester.pumpAndSettle();
      expect(h.openedURLs, isEmpty);

      await tapIt(tester, find.byKey(const ValueKey('googleButton')));
      await tester.pumpAndSettle();
      await tapIt(tester, find.byKey(const ValueKey('googleSend')));
      await tester.pumpAndSettle();
      final url = Uri.parse(h.openedURLs.single);
      expect(url.host, 'www.google.com');
      expect(url.queryParameters['udm'], '50');
      expect(url.queryParameters['q'], ja.discoverWithAIQuery(topic: 'ベトナム'));
    });

    testWidgets('クリップボードは押したときだけ読み、RSS を取る前に確認する', (tester) async {
      final h = await open(tester);
      h.clipboard = '1. 英語の番組（https://e/en）\n2. 英会話 https://e/talk';
      await openFromMenu(tester);
      await chooseMethod(tester, ja.addShowMethodGoogleAI);
      expect(h.clipboardReads, 0); // 画面を出しただけでは読まない

      await tapIt(tester, find.byKey(const ValueKey('scanClipboard')));
      await tester.pumpAndSettle();
      expect(h.clipboardReads, 1);
      expect(find.text(ja.discoverRSSFetchConfirmTitle), findsOneWidget);
      // 取り消すと接続しない。URL のまま並ぶ。
      await tapIt(tester, find.text(ja.cancel));
      await settle(tester);
      expect(h.feeds.fetched, isEmpty);
      expect(find.text('https://e/en'), findsWidgets);

      // もう一度読んで、今度は接続する。
      await tapIt(tester, find.byKey(const ValueKey('scanClipboard')));
      await tester.pumpAndSettle();
      await tapIt(tester, find.text(ja.discoverRSSFetchConfirmButton));
      await settle(tester);
      expect(h.feeds.fetched, ['https://e/en', 'https://e/talk']);
      expect(find.text('英会話'), findsOneWidget);

      await tapIt(tester, find.byKey(const ValueKey('importSelected')));
      await settle(tester);
      expect(h.library.shows.map((s) => s.title).toSet(), {'英語の番組', '英会話'});
      expect(
        find.text(ja.addShowAddedCount(2, h.library.rootFolders.first.name)),
        findsOneWidget,
      );
    });

    testWidgets('「RSS入力へ貼り付け」で、最初の URL を RSS の欄へ', (tester) async {
      final h = await open(tester);
      h.clipboard = 'こちら https://e/talk と https://e/en';
      await openFromMenu(tester);
      await chooseMethod(tester, ja.addShowMethodGoogleAI);
      await tapIt(tester, find.text(ja.pasteToRSSInput));
      await settle(tester);
      final field = tester.widget<CupertinoTextField>(
        find.byKey(const ValueKey('rssURL')),
      );
      expect(field.controller!.text, 'https://e/talk');
    });
  });

  testWidgets('共有から: 届いた URL を選んで登録先へ追加し、閉じる', (tester) async {
    final h = await open(tester);
    h.sharedText = 'https://e/en\nhttps://e/talk\n';
    await tester.runAsync(
      () => h.inbox.handleLink('osmpod-flutter://import-shared-shows'),
    );
    await settle(tester);
    expect(find.byType(ShareImportSheet), findsOneWidget);
    expect(find.text('英語の番組'), findsOneWidget);
    // 1件を外し、登録先を「あとで聴く」に。
    await tapIt(tester, find.text('英会話'));
    final later = h.library.rootFolders[1];
    await tapIt(tester, find.byKey(ValueKey('targetFolder-${later.id}')));
    await tester.pumpAndSettle();
    await tapIt(tester, find.byKey(const ValueKey('importSelected')));
    await settle(tester);
    expect(find.byType(ShareImportSheet), findsNothing);
    expect(h.library.showsIn(later.id).map((s) => s.title), ['英語の番組']);
    expect(h.inbox.pending, isEmpty);
  });

  testWidgets('ローカル: フォルダを番組として登録し、その回を鳴らす', (tester) async {
    final h = await open(tester);
    h.files.nextPick = const PickedFolder(
      key: 'K',
      name: '講義',
      fileNames: ['01.mp3', '02.mp3'],
    );
    h.files.paths['localfolder://K/01.mp3'] = '/Files/講義/01.mp3';
    final study = h.library.rootFolders[2];
    await tapIt(
      tester,
      find.bySemanticsLabel('${ja.addShowToThisFolder}: ${study.name}'),
    );
    await settle(tester);
    await chooseMethod(tester, ja.addShowMethodLocalFiles);
    await tapIt(tester, find.byKey(const ValueKey('registerFolder')));
    await settle(tester);
    expect(h.files.picks, [false]);
    expect(find.text(ja.localFilesImportedCount(2, failed: 0)), findsOneWidget);
    expect(find.text(ja.addShowAdded('講義', study.name)), findsOneWidget);

    await tapIt(tester, find.bySemanticsLabel(ja.close).first);
    await settle(tester);
    await tapIt(tester, find.text('講義'));
    await settle(tester);
    await tapIt(tester, find.text('01'));
    await settle(tester);
    expect(h.engine.lastURL, Uri.file('/Files/講義/01.mp3').toString());
  });

  testWidgets('ローカル: 音声が無ければ番組を作らず知らせる', (tester) async {
    final h = await open(tester);
    h.files.nextPick = const PickedNothing();
    await openFromMenu(tester);
    await chooseMethod(tester, ja.addShowMethodLocalFiles);
    await tapIt(tester, find.byKey(const ValueKey('copyFiles')));
    await settle(tester);
    expect(h.files.picks, [true]);
    expect(find.text(ja.localFilesNoAudioFound), findsOneWidget);
    expect(h.library.shows, isEmpty);
  });

  testWidgets('クラウドのファイル: 取り寄せ中は進み具合を出し、済んだら再生する', (tester) async {
    final h = await open(tester);
    h.files.nextPick = const PickedFolder(
      key: 'K',
      name: '講義',
      fileNames: ['01.mp3'],
    );
    h.files.paths['localfolder://K/01.mp3'] = '/Dropbox/講義/01.mp3';
    h.files.needsPrep.add('/Dropbox/講義/01.mp3');
    h.files.holdPreparation = Completer<void>();
    await openFromMenu(tester);
    await chooseMethod(tester, ja.addShowMethodLocalFiles);
    await tapIt(tester, find.byKey(const ValueKey('registerFolder')));
    await settle(tester);
    await tapIt(tester, find.bySemanticsLabel(ja.close).first);
    await settle(tester);
    await tapIt(tester, find.text('講義'));
    await settle(tester);
    await tapIt(tester, find.text('01'));
    await settle(tester);
    expect(find.text(ja.cloudFilePreparingTitle), findsOneWidget);
    expect(find.text(ja.cloudFilePreparingPercent(50)), findsOneWidget);
    expect(h.engine.lastURL, isNull);

    h.files.holdPreparation!.complete();
    await settle(tester);
    expect(find.text(ja.cloudFilePreparingTitle), findsNothing);
    expect(h.engine.lastURL, Uri.file('/Dropbox/講義/01.mp3').toString());
  });

  testWidgets('クラウドのファイルが読めないときは、再生画面に理由を出す', (tester) async {
    final h = await open(tester);
    h.files.nextPick = const PickedFolder(
      key: 'K',
      name: '講義',
      fileNames: ['01.mp3'],
    );
    h.files.paths['localfolder://K/01.mp3'] = '/Dropbox/講義/01.mp3';
    h.files.needsPrep.add('/Dropbox/講義/01.mp3');
    h.files.prepFailure = const LocalFilePrepFailed(timedOut: true);
    await openFromMenu(tester);
    await chooseMethod(tester, ja.addShowMethodLocalFiles);
    await tapIt(tester, find.byKey(const ValueKey('registerFolder')));
    await settle(tester);
    await tapIt(tester, find.bySemanticsLabel(ja.close).first);
    await settle(tester);
    await tapIt(tester, find.text('講義'));
    await settle(tester);
    await tapIt(tester, find.text('01'));
    await settle(tester);
    expect(find.text(ja.cloudFilePreparingTitle), findsNothing);
    expect(h.engine.lastURL, isNull);
    // ミニプレーヤーから再生画面を開く。
    await tapIt(tester, find.text('01').last);
    await settle(tester);
    expect(find.text(ja.cloudFilePreparationTimeout), findsOneWidget);
  });
}
