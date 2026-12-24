import 'dart:convert';
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:osm_pod/data/library_export.dart';
import 'package:osm_pod/data/library_sorting.dart';
import 'package:osm_pod/data/library_store.dart';
import 'package:osm_pod/data/models.dart';
import 'package:osm_pod/l10n/app_language.dart';
import 'package:osm_pod/l10n/app_strings.dart';
import 'package:osm_pod/screens/settings/plan_sheet.dart';
import 'package:osm_pod/settings/plan_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/app_harness.dart';

/// 設定・ヘルプ・プラン・データ管理（ステップ12）。
void main() {
  final dir = useTestEnvironment();
  setUpAll(initializeDateFormatting);
  const en = AppStrings(AppLanguage.english);

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 3; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pumpAndSettle();
    }
  }

  Future<void> tapIt(WidgetTester tester, Finder f) async {
    // 一覧は見える分だけ作るので、まだ無ければいちばん上の一覧を下へ送って探す。
    if (f.evaluate().isEmpty) {
      await tester.scrollUntilVisible(
        f,
        200,
        scrollable: find.byType(Scrollable).last,
      );
    }
    await tester.ensureVisible(f.first);
    await tester.pumpAndSettle();
    await tester.tap(f.first);
    await settle(tester);
  }

  Future<Show> addShow(
    Harness h, {
    String title = '朝の番組',
    String feed = 'https://a/f',
    int folderIndex = 1,
    int episodes = 3,
  }) async {
    final show = (await h.library.addShow(
      title: title,
      feedURL: feed,
      folderId: h.library.rootFolders[folderIndex].id,
      isPaid: true,
    )).show;
    await h.library.insertEpisodes(show.id, [
      for (var i = 0; i < episodes; i++)
        EpisodeDraft(
          title: '$title 第${i + 1}回',
          audioURL: '$feed/$i',
          publishedAt: DateTime.utc(2025, 1, i + 1),
        ),
    ]);
    return show;
  }

  Future<Harness> open(
    WidgetTester tester, {
    Size size = const Size(393, 852),
    Future<void> Function(Harness h)? seed,
    Future<void> Function(SharedPreferencesAsync prefs)? before,
  }) async {
    setSize(tester, size);
    final h = await bootApp(
      tester,
      dir(),
      before: (p) async {
        await noGuides(p);
        await before?.call(p);
      },
      seed: seed,
    );
    await tester.pumpWidget(h.app());
    await tester.pumpAndSettle();
    return h;
  }

  Future<void> openMenuItem(WidgetTester tester, String label) async {
    await tapIt(tester, find.bySemanticsLabel(ja.menuLabel));
    await tapIt(tester, find.text(label));
  }

  /// 開いているシートを閉じる（左上の ×）。
  Future<void> closeSheet(WidgetTester tester, AppStrings s) async {
    await tapIt(tester, find.bySemanticsLabel(s.close));
  }

  testWidgets('言語を選ぶと、その場で画面の文言が切り替わり、キーボードは出ない', (tester) async {
    final h = await open(tester);
    await openMenuItem(tester, ja.settings);
    // 見出しと行の題の2か所に「言語」が出る（Swift と同じ）。
    expect(find.text(ja.languageSection), findsNWidgets(2));

    // 言語は1行。押すと選択肢が出る（Swift の Picker と同じ形）。
    await tapIt(tester, find.byKey(const ValueKey('language')));
    await tapIt(tester, find.text('🇺🇸 English'));
    expect(h.language.language, AppLanguage.english);
    expect(find.text(en.languageSection), findsNWidgets(2));
    expect(find.text(en.settings), findsOneWidget);
    expect(tester.testTextInput.hasAnyClients, isFalse);
    expect(tester.testTextInput.isVisible, isFalse);

    // ライブラリの文言も英語になる。
    await closeSheet(tester, en);
    expect(find.bySemanticsLabel(en.menuLabel), findsOneWidget);

    // 保存されていて、起動し直しても英語。
    final saved = await tester.runAsync(
      () => SharedPreferencesAsync().getString('appLanguage'),
    );
    expect(saved, 'en');
  });

  testWidgets('設定の選択操作では、どれを押してもキーボードが出ない', (tester) async {
    final h = await open(tester);
    await openMenuItem(tester, ja.settings);
    await tapIt(tester, find.text(ja.settingsGroupDisplay));
    await tapIt(tester, find.text('dd/MM/yyyy'));
    await tapIt(tester, find.text(ja.hapticFeedback));
    await tapIt(tester, find.text(ja.soundFeedback));
    await tapIt(tester, find.text(ja.settingsGroupPlayback));
    await tapIt(tester, find.text(ja.playbackOptions));
    await tapIt(tester, find.text(ja.shakeRewindDuration));
    await tapIt(tester, find.bySemanticsLabel(ja.increase));
    await tapIt(tester, find.bySemanticsLabel(ja.back));
    await tapIt(tester, find.text(ja.autoPlayNextEpisodeLabel));
    await tapIt(tester, find.bySemanticsLabel(ja.autoPlayOrderLabel));
    await tapIt(tester, find.text(ja.autoPlayOrderName('oldest')));

    expect(h.settings.dateFormat.rawValue, 'dd/MM/yyyy');
    expect(h.settings.enableHapticFeedback, isTrue);
    expect(h.settings.enableSoundFeedback, isTrue);
    expect(h.settings.shakeRewindSeconds, 20);
    expect(h.settings.autoPlayEnabled, isTrue);
    expect(h.settings.autoPlayOrder.name, 'oldest');
    expect(tester.testTextInput.hasAnyClients, isFalse);
    expect(tester.testTextInput.isVisible, isFalse);
    // 操作音がオンになってからは、押すたびに鳴る。
    expect(h.clicks, isNotEmpty);
  });

  testWidgets('シェイクの巻き戻しはオフにでき、オフのあいだは秒数を出さない', (tester) async {
    final h = await open(tester);
    await openMenuItem(tester, ja.settings);
    await tapIt(tester, find.text(ja.settingsGroupPlayback));
    await tapIt(tester, find.text(ja.playbackOptions));
    await tapIt(tester, find.text(ja.shakeRewindDuration));
    // 既定はオン。再生直後は戻らないことも注記で伝える。
    expect(h.settings.shakeRewindEnabled, isTrue);
    expect(find.text(ja.rewindSeconds), findsOneWidget);
    expect(find.textContaining(ja.shakeRewindGraceNote), findsOneWidget);

    await tapIt(tester, find.bySemanticsLabel(ja.shakeRewindToggle));
    expect(h.settings.shakeRewindEnabled, isFalse);
    expect(
      await SharedPreferencesAsync().getBool('shakeRewindEnabled'),
      isFalse,
    );
    expect(find.text(ja.rewindSeconds), findsNothing);

    // 再生オプションの行は秒数の代わりに「オフ」。
    await tapIt(tester, find.bySemanticsLabel(ja.back));
    expect(find.text(ja.shakeRewindOff), findsOneWidget);

    // 秒数は消さずに残すので、オンに戻すと前の秒数のまま。
    await tapIt(tester, find.text(ja.shakeRewindDuration));
    await tapIt(tester, find.bySemanticsLabel(ja.shakeRewindToggle));
    expect(h.settings.shakeRewindEnabled, isTrue);
    expect(find.text(ja.secondsLabel(15)), findsOneWidget);
  });

  testWidgets('シェイクの秒数は 5〜180 の5秒刻みで、端で止まる', (tester) async {
    final h = await open(
      tester,
      before: (p) => p.setDouble('shakeRewindSeconds', 10),
    );
    await openMenuItem(tester, ja.settings);
    await tapIt(tester, find.text(ja.settingsGroupPlayback));
    await tapIt(tester, find.text(ja.playbackOptions));
    // 再生オプションでは今の秒数を見せ、押すと別画面で変える（Swift と同じ）。
    expect(find.text(ja.secondsLabel(10)), findsOneWidget);
    await tapIt(tester, find.text(ja.shakeRewindDuration));
    expect(find.text(ja.secondsLabel(10)), findsOneWidget);
    await tapIt(tester, find.bySemanticsLabel(ja.decrease));
    expect(h.settings.shakeRewindSeconds, 5);
    await tapIt(tester, find.bySemanticsLabel(ja.decrease));
    expect(h.settings.shakeRewindSeconds, 5);
  });

  testWidgets('スタートアップの切り替え: オフで使い方もオフ・押せない', (tester) async {
    final h = await open(tester);
    h.startup
      ..showStartup = true
      ..showUsage = true;
    await openMenuItem(tester, ja.settings);
    await tapIt(tester, find.text(ja.startupSetting));
    expect(h.startup.showStartup, isFalse);
    expect(h.startup.showUsage, isFalse);
    await tapIt(tester, find.text(ja.usageSetting));
    expect(h.startup.showUsage, isFalse, reason: 'スタートアップがオフの間は押せない');
    await tapIt(tester, find.text(ja.startupSetting));
    await tapIt(tester, find.text(ja.usageSetting));
    expect(h.startup.showUsage, isTrue);
  });

  testWidgets('再生済みを隠す設定は、すぐライブラリに効く', (tester) async {
    late Show show;
    final h = await open(
      tester,
      seed: (h) async {
        show = await addShow(h);
        final first = h.library.episodesOfShow(show.id).first;
        first.isPlayed = true;
        await h.library.saveEpisode(first);
      },
    );
    final played = h.library
        .episodesOfShow(show.id)
        .firstWhere((e) => e.isPlayed);
    // 番組を開いて、再生済みの回が見えていること（フォルダは開いて始まる）。
    await tapIt(tester, find.text(show.title));
    expect(find.text(played.title), findsOneWidget);

    await openMenuItem(tester, ja.settings);
    await tapIt(tester, find.text(ja.settingsGroupPlayback));
    await tapIt(tester, find.text(ja.playbackOptions));
    await tapIt(tester, find.text(ja.hidePlayedLabel));
    expect(h.settings.hidePlayedEpisodes, isTrue);
    await tapIt(tester, find.bySemanticsLabel(ja.back));
    await closeSheet(tester, ja);
    expect(find.text(played.title), findsNothing);
  });

  testWidgets('自動再生と除外番組の設定は、再生の「終わったあと」に効く', (tester) async {
    late Show a;
    late Show b;
    final h = await open(
      tester,
      seed: (h) async {
        a = await addShow(h, title: 'A番組', feed: 'https://a/a', episodes: 2);
        b = await addShow(h, title: 'B番組', feed: 'https://b/b', episodes: 2);
      },
    );
    // 番組の最後の回。自動再生オフなら、終わっても次は読まない（番組の中の隣は設定に関係なく進む）。
    final lastOfA = h.library.sortedEpisodesOfShow(a.id, h.settings).last;
    await tester.runAsync(() => h.nowPlaying.select(lastOfA));
    await settle(tester);
    h.engine.finish();
    await settle(tester);
    expect(h.engine.triggers.where((t) => t == 'autoNext'), isEmpty);

    // 設定で自動再生をオンにし、A番組を除外すると、終わったら B番組へ進む。
    await openMenuItem(tester, ja.settings);
    await tapIt(tester, find.text(ja.settingsGroupPlayback));
    await tapIt(tester, find.text(ja.playbackOptions));
    await tapIt(tester, find.text(ja.autoPlayNextEpisodeLabel));
    await tapIt(tester, find.text(ja.autoPlayExcludedShowsButton));
    await tapIt(tester, find.text(a.title).last);
    expect(h.settings.autoPlayExcludedShowFeedURLs, {a.feedURL});

    await tester.runAsync(() => h.nowPlaying.select(lastOfA));
    await settle(tester);
    h.engine.finish();
    await settle(tester);
    expect(h.engine.triggers.last, 'autoNext');
    expect(h.nowPlaying.episode?.showId, b.id);
  });

  testWidgets('ヘルプからプライバシー説明へ行け、戻れる', (tester) async {
    await open(tester);
    await openMenuItem(tester, ja.help);
    expect(find.text(ja.helpIntro), findsOneWidget);
    expect(find.text('バージョン 1.0.0 (7)'), findsOneWidget);
    // 開閉の行は閉じて始まり、押すと手順が出る。
    expect(find.text(ja.helpTAdd1), findsNothing);
    await tapIt(tester, find.text(ja.helpTAddTitle));
    expect(find.text(ja.helpTAdd1), findsOneWidget);

    await tapIt(tester, find.byKey(const ValueKey('helpPrivacyLink')));
    expect(find.text(ja.privacy.title), findsWidgets);
    expect(find.text(ja.helpIntro), findsNothing);
    await tapIt(tester, find.bySemanticsLabel(ja.back));
    expect(find.byKey(const ValueKey('helpPrivacyLink')), findsOneWidget);
    expect(find.text(ja.privacy.title), findsWidgets);
  });

  testWidgets('開発者モード: 最下部を7回でオン、ログ共有は中身を見せてから', (tester) async {
    final h = await open(tester);
    await openMenuItem(tester, ja.settings);
    expect(find.text(ja.developerModeSection), findsNothing);
    final area = find.byKey(const ValueKey('developerModeTapArea'));
    for (var i = 0; i < 6; i++) {
      await tapIt(tester, area);
    }
    expect(h.settings.developerModeEnabled, isFalse);
    await tapIt(tester, area);
    expect(h.settings.developerModeEnabled, isTrue);
    expect(h.settings.developerModeEnabledAt, isNotNull);
    expect(find.text(ja.developerModeEnabledMessage), findsOneWidget);

    await tapIt(tester, find.text(ja.shareDebugLogButton));
    expect(find.text(ja.privacy.logContents), findsOneWidget);
    // 取り消すと共有しない。
    await tapIt(tester, find.text(ja.cancel));
    expect(h.sharedFiles, isEmpty);
    await tapIt(tester, find.text(ja.shareDebugLogButton));
    await tapIt(tester, find.text(ja.privacy.shareLog).last);
    expect(h.sharedFiles, [h.debugLogPath]);

    // もう7回でオフ。
    for (var i = 0; i < 7; i++) {
      await tapIt(tester, area);
    }
    expect(h.settings.developerModeEnabled, isFalse);
    expect(find.text(ja.developerModeSection), findsNothing);
  });

  testWidgets('プラン: FREE は上限とアップグレード、DEBUG の切り替えで PREMIUM', (tester) async {
    PlanPage.showsDeveloperSection = true;
    final h = await open(tester);
    await openMenuItem(tester, ja.planManagementMenu);
    expect(find.text(ja.planNameFree), findsWidgets);
    expect(find.text(ja.planLimitCountUnit(3)), findsOneWidget);
    expect(find.text(ja.planLimitCountUnit(5)), findsOneWidget);
    expect(find.text(ja.planUpgradeButton), findsOneWidget);

    await tapIt(tester, find.text(ja.planNamePremium));
    expect(h.plan.plan, AppPlan.paid);
    expect(find.text(ja.planUnlimited), findsNWidgets(2));
    expect(find.text(ja.planUpgradeButton), findsNothing);

    PlanPage.showsDeveloperSection = false;
    await closeSheet(tester, ja);
    await openMenuItem(tester, ja.planManagementMenu);
    expect(find.text(ja.planDeveloperSectionTitle), findsNothing);
  });

  Future<void> openDataManagement(WidgetTester tester) async {
    await openMenuItem(tester, ja.settings);
    await tapIt(tester, find.text(ja.settingsGroupPlayback));
    await tapIt(tester, find.text(ja.dataManagementGroup));
    await tapIt(tester, find.text(ja.dataManagement));
  }

  testWidgets('データ管理: 選んだ番組とフォルダを書き出し、共有へ渡す', (tester) async {
    late Show show;
    final h = await open(tester, seed: (h) async => show = await addShow(h));
    await openDataManagement(tester);
    // 何も選んでいなければ書き出せない。
    await tapIt(tester, find.text(ja.exportSelected));
    expect(h.sharedFiles, isEmpty);

    await tapIt(tester, find.byKey(ValueKey('select-show-${show.id}')));
    await tapIt(
      tester,
      find.byKey(ValueKey('select-folder-${h.library.rootFolders[1].id}')),
    );
    await tapIt(tester, find.text(ja.exportSelected));
    expect(h.sharedFiles, hasLength(1));
    final text = await tester.runAsync(
      () => File(h.sharedFiles.single).readAsString(),
    );
    final export = LibraryExport.decode(text!);
    expect(text, contains(show.feedURL));
    expect(export.rootFolders, isNotEmpty);
    expect(jsonDecode(text), isA<Map<String, Object?>>());
    await tester.runAsync(() => File(h.sharedFiles.single).delete());
  });

  testWidgets('データ管理: 書き出したものを取り込むと、番組が戻る', (tester) async {
    late Show show;
    final h = await open(tester, seed: (h) async => show = await addShow(h));
    await openDataManagement(tester);
    await tapIt(tester, find.text(ja.selectAll));
    await tapIt(tester, find.text(ja.exportSelected));
    final text = await tester.runAsync(
      () => File(h.sharedFiles.single).readAsString(),
    );
    await tester.runAsync(() => h.library.deleteShow(show.id));
    await settle(tester);
    expect(h.library.shows, isEmpty);

    // FREE だと、同じ名前の既定フォルダが「(2)」付きで増えて上限に当たる（ステップ6の既知の点）。
    h.plan.setPlan(AppPlan.paid);
    h.feeds.add(show.feedURL, show.title);
    h.pickedJSON = text;
    // 取り込み中はくるくるが回り続けるので、実時間で進めながら終わりを待つ。
    await tester.ensureVisible(find.text(ja.importJSON));
    await tester.pumpAndSettle();
    await tester.tap(find.text(ja.importJSON));
    for (var i = 0; i < 30; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 30)),
      );
      await tester.pump(const Duration(milliseconds: 100));
    }
    await settle(tester);
    expect(h.library.shows.map((s) => s.feedURL), [show.feedURL]);
    expect(find.textContaining('取り込みました'), findsOneWidget);

    // 読めないファイルは何も書かずに知らせる。
    h.pickedJSON = '{"nope": 1}';
    await tapIt(tester, find.text(ja.importJSON));
    expect(find.text(ja.libraryImportInvalidFile), findsOneWidget);
    expect(h.library.shows, hasLength(1));
  });

  testWidgets('データ管理: 選んだフォルダを確かめてから消す（子フォルダも消える）', (tester) async {
    final h = await open(tester);
    final root = h.library.rootFolders[2];
    await tester.runAsync(
      () => h.library.createFolder(name: '子', parentId: root.id, isPaid: true),
    );
    await settle(tester);
    final before = h.library.folders.length;
    await openDataManagement(tester);
    await tapIt(tester, find.byKey(ValueKey('select-folder-${root.id}')));
    await tapIt(tester, find.text(ja.deleteFoldersBulk));
    expect(find.text(ja.deleteFolderConfirm(1)), findsOneWidget);
    await tapIt(tester, find.text(ja.delete).last);
    expect(h.library.folder(root.id), isNull);
    expect(h.library.folders.length, before - 2);
  });

  testWidgets('購入時の状態へ戻す: ライブラリと設定を消し、英語・既定フォルダに戻る', (tester) async {
    final h = await open(
      tester,
      seed: (h) async => addShow(h),
      before: (p) async {
        await p.setBool('hidePlayedEpisodes', true);
        await p.setDouble('shakeRewindSeconds', 60);
        await p.setStringList('playbackStartLog', ['x']);
      },
    );
    h.plan.setPlan(AppPlan.paid);
    await openDataManagement(tester);
    await tapIt(tester, find.text(ja.resetToPurchaseState));
    expect(find.text(ja.resetToPurchaseStateMessage), findsOneWidget);
    await tester.tap(find.text(ja.resetToPurchaseState).last);
    for (var i = 0; i < 20; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 30)),
      );
      await tester.pump(const Duration(milliseconds: 100));
    }
    await settle(tester);

    expect(h.library.shows, isEmpty);
    expect(h.library.rootFolders.map((f) => f.name), [
      en.defaultFolderFavorites,
      en.defaultFolderListenLater,
      en.defaultFolderStudy,
    ]);
    expect(h.settings.hidePlayedEpisodes, isFalse);
    expect(h.settings.shakeRewindSeconds, 15);
    expect(h.language.language, AppLanguage.english);
    expect(h.consent.hasCurrentDecision, isFalse);
    expect(h.resetFilesCalls, 1);
    expect(h.plan.plan, AppPlan.paid, reason: 'プランは残す（Swift と同じ）');
    // 画面は英語になっている。
    expect(find.text(en.dataManagement), findsWidgets);
  });

  testWidgets('番組管理: 同じ題の番組をまとめる・消す', (tester) async {
    final h = await open(
      tester,
      seed: (h) async {
        await addShow(h, title: '同じ', feed: 'https://x/1', episodes: 3);
        await addShow(h, title: '同じ', feed: 'https://x/2', episodes: 1);
        await addShow(h, title: '別', feed: 'https://y/1', episodes: 1);
      },
    );
    await openDataManagement(tester);
    await tapIt(tester, find.text(ja.showManagementButton));
    expect(find.text(ja.showManagementDuplicateGroupsSection), findsOneWidget);
    await tapIt(tester, find.text(ja.showManagementMergeButton));
    await tapIt(tester, find.text(ja.showManagementMergeButton).last);
    expect(find.text(ja.showManagementMergeResultTitle), findsOneWidget);
    await tapIt(tester, find.text(ja.ok));
    expect(h.library.shows.map((s) => s.title).toList()..sort(), ['別', '同じ']);
    final kept = h.library.shows.firstWhere((s) => s.title == '同じ');
    expect(kept.feedURL, 'https://x/1');
    expect(h.library.episodesOfShow(kept.id), hasLength(4));
    expect(find.text(ja.showManagementDuplicateGroupsSection), findsNothing);

    await tapIt(tester, find.bySemanticsLabel('${ja.delete} 別'));
    await tapIt(tester, find.text(ja.delete).last);
    expect(h.library.shows.map((s) => s.title), ['同じ']);
  });

  testWidgets('iPad では触覚の設定を出さない', (tester) async {
    await open(tester, size: const Size(820, 1180));
    await openMenuItem(tester, ja.settings);
    await tapIt(tester, find.text(ja.settingsGroupDisplay));
    expect(find.text(ja.hapticFeedback), findsNothing);
    expect(find.text(ja.soundFeedback), findsOneWidget);
  });
}
