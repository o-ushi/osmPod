import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoSwitch;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:osm_pod/data/feed_parser.dart';
import 'package:osm_pod/data/library_actions.dart';
import 'package:osm_pod/data/library_store.dart';
import 'package:osm_pod/data/models.dart';
import 'package:osm_pod/screens/library/episode_row.dart';
import 'package:osm_pod/screens/library_screen.dart';
import 'package:osm_pod/screens/player_screen.dart';
import 'package:osm_pod/widgets/sheet.dart';
import 'package:osm_pod/widgets/status_bar.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/app_harness.dart';

/// ライブラリの画面（ステップ8）。データベースはテストの外の時間で動くので、
/// 操作のあとは [settle] で書き込みを終わらせてから画面を確かめる。
void main() {
  final dir = useTestEnvironment();

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 3; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pumpAndSettle();
    }
  }

  /// 「あとで聴く」に番組を1つ。回は日付がばらばら（3月・1月・2月の順に入れる）。
  Future<Show> addShow(
    Harness h, {
    String title = '朝の番組',
    String feed = 'https://a/f',
    int? folderIndex = 1,
    List<EpisodeDraft>? episodes,
  }) async {
    final show = (await h.library.addShow(
      title: title,
      feedURL: feed,
      folderId: folderIndex == null
          ? null
          : h.library.rootFolders[folderIndex].id,
      isPaid: true,
    )).show;
    await h.library.insertEpisodes(
      show.id,
      episodes ??
          [
            EpisodeDraft(
              title: '3月の回',
              audioURL: '$feed/3',
              publishedAt: DateTime.utc(2025, 3),
            ),
            EpisodeDraft(
              title: '1月の回',
              audioURL: '$feed/1',
              summary: 'コーヒーの話',
              publishedAt: DateTime.utc(2025, 1),
            ),
            EpisodeDraft(
              title: '2月の回',
              audioURL: '$feed/2',
              publishedAt: DateTime.utc(2025, 2),
            ),
          ],
    );
    return show;
  }

  Future<Harness> open(
    WidgetTester tester, {
    Size size = const Size(393, 852),
    Future<void> Function(Harness h)? seed,
    Future<void> Function(SharedPreferencesAsync prefs)? before,
    FeedFetcher? fetcher,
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
      fetcher: fetcher,
    );
    await tester.pumpWidget(h.app());
    await tester.pumpAndSettle();
    return h;
  }

  double y(WidgetTester tester, String text) =>
      tester.getTopLeft(find.text(text)).dy;

  testWidgets('右の安全域（iPhone Duo の時計の列）にボタンやカードがもぐらない', (tester) async {
    tester.view.padding = const FakeViewPadding(
      top: 0,
      right: 84 * 3,
      bottom: 34 * 3,
    );
    tester.view.viewPadding = tester.view.padding;
    addTearDown(tester.view.resetPadding);
    addTearDown(tester.view.resetViewPadding);
    await open(tester, size: const Size(466, 678));
    final limit = 466.0 - 84;
    expect(
      tester.getRect(find.bySemanticsLabel(ja.menuLabel).first).right,
      lessThanOrEqualTo(limit),
    );
    expect(tester.getRect(find.text('お気に入り')).right, lessThanOrEqualTo(limit));
    // 右の列には時計が出る。ライブラリの字は白なので、列の地は黒。
    await tester.pump();
    final frame = tester.widget<ColoredBox>(
      find
          .descendant(
            of: find.byType(AppSafeAreaFrame),
            matching: find.byType(ColoredBox),
          )
          .first,
    );
    expect(frame.color, const Color(0xFF000000));
  });

  testWidgets('ルートのカードは sortOrder の順', (tester) async {
    await open(
      tester,
      seed: (h) async {
        await h.library.createFolder(name: '先頭', sortOrder: -1, isPaid: true);
      },
    );
    expect(y(tester, '先頭'), lessThan(y(tester, 'お気に入り')));
    expect(y(tester, 'お気に入り'), lessThan(y(tester, 'あとで聴く')));
    expect(y(tester, 'あとで聴く'), lessThan(y(tester, '学習用')));
  });

  testWidgets('子フォルダは名前の順、番組を開くと回は日付の順', (tester) async {
    await open(
      tester,
      seed: (h) async {
        final later = h.library.rootFolders[1];
        for (final name in ['ぶどう', 'りんご', 'Apple']) {
          await h.library.createFolder(
            name: name,
            parentId: later.id,
            isPaid: true,
          );
        }
        await addShow(h);
      },
    );
    expect(y(tester, 'Apple'), lessThan(y(tester, 'ぶどう')));
    expect(y(tester, 'ぶどう'), lessThan(y(tester, 'りんご')));
    expect(find.text('1月の回'), findsNothing, reason: '番組は閉じている');

    await tester.tap(find.text('朝の番組'));
    await settle(tester);
    expect(y(tester, '1月の回'), lessThan(y(tester, '2月の回')));
    expect(y(tester, '2月の回'), lessThan(y(tester, '3月の回')));
  });

  testWidgets('並び替えで、エピソードを名前の降順にできる', (tester) async {
    final h = await open(tester, seed: addShow);
    await tester.tap(find.text('朝の番組'));
    await settle(tester);
    await tester.tap(find.bySemanticsLabel(ja.sortLabel));
    await tester.pumpAndSettle();
    expect(find.text(ja.rootFolderReorderHint), findsOneWidget);
    // 2つめの「名前」がエピソード側。
    await tester.tap(find.text(ja.nameLabel).last);
    await tester.pump();
    await tester.tap(find.byType(CupertinoSwitch).last);
    await settle(tester);
    expect(h.settings.episodeSortAscending, isFalse);
    // 外側を押して閉じる。
    await tester.tapAt(const Offset(30, 800));
    await tester.pumpAndSettle();
    expect(y(tester, '3月の回'), lessThan(y(tester, '2月の回')));
    expect(y(tester, '2月の回'), lessThan(y(tester, '1月の回')));
  });

  testWidgets('検索は題・概要・番組名に効き、件数が出る。消すと一覧へ戻る', (tester) async {
    await open(
      tester,
      seed: (h) async {
        await addShow(h);
        await addShow(
          h,
          title: 'コーヒー研究所',
          feed: 'https://b/f',
          episodes: const [EpisodeDraft(title: '豆の回', audioURL: 'https://b/1')],
        );
      },
    );
    await tester.enterText(find.byType(EditableText).first, 'コーヒー');
    await tester.pumpAndSettle();
    expect(find.text('1月の回'), findsOneWidget, reason: '概要で当たる');
    expect(find.text('豆の回'), findsOneWidget, reason: '番組名で当たる');
    expect(find.text(ja.episodeCountLabel(2)), findsOneWidget);
    expect(find.text('学習用'), findsNothing);

    await tester.enterText(find.byType(EditableText).first, '2月');
    await tester.pumpAndSettle();
    expect(find.text('2月の回'), findsOneWidget, reason: '題で当たる');
    expect(find.text(ja.episodeCountLabel(1)), findsOneWidget);

    await tester.enterText(find.byType(EditableText).first, 'zzz');
    await tester.pumpAndSettle();
    expect(find.text(ja.noSearchResults), findsOneWidget);
    await tester.tap(find.text(ja.searchClear));
    await tester.pumpAndSettle();
    expect(find.text('学習用'), findsOneWidget);
  });

  testWidgets('2ペイン: エピソードを押すと右が切り替わり、行が選択の色になる', (tester) async {
    final h = await open(tester, size: const Size(1366, 1024), seed: addShow);
    expect(find.text(ja.playerPaneEmptyTitle), findsOneWidget);
    await tester.tap(find.text('朝の番組'));
    await settle(tester);

    await tester.tap(find.text('1月の回'));
    await settle(tester);
    final pane = find.byType(PlayerPane);
    expect(
      find.descendant(of: pane, matching: find.text('1月の回')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: pane, matching: find.text('朝の番組')),
      findsOneWidget,
    );
    expect(h.nowPlaying.episode?.title, '1月の回');
    expect(find.byType(MiniPlayer), findsNothing);
    Color? rowColor(String title) => tester
        .widget<Container>(
          find
              .ancestor(of: find.text(title), matching: find.byType(Container))
              .last,
        )
        .color;
    expect(rowColor('1月の回'), isNotNull);
    expect(rowColor('2月の回'), isNull);

    await tester.tap(find.text('3月の回'));
    await settle(tester);
    expect(
      find.descendant(of: pane, matching: find.text('3月の回')),
      findsOneWidget,
    );
    expect(rowColor('1月の回'), isNull);
  });

  testWidgets('再生の確認画面: 押すと鳴り、一時停止・15秒戻る/進むがエンジンへ届く', (tester) async {
    final h = await open(tester, size: const Size(1366, 1024), seed: addShow);
    await tester.tap(find.text('朝の番組'));
    await settle(tester);
    await tester.tap(find.text('1月の回'));
    await settle(tester);

    expect(h.engine.calls, ['load:play@0.0']);
    final pane = find.byType(PlayerPane);
    Finder inPane(String label) =>
        find.descendant(of: pane, matching: find.bySemanticsLabel(label));
    expect(inPane(ja.playerPause), findsOneWidget);

    h.engine.duration = 600;
    h.engine.tick(100);
    await tester.pump();
    expect(find.text('1:40'), findsOneWidget);

    await tester.tap(inPane(ja.playerSkipBack15));
    await tester.pump();
    expect(find.text('1:25'), findsOneWidget, reason: '押した直後に戻る');
    await tester.tap(inPane(ja.playerSkipForward15));
    await tester.pump();
    expect(find.text('1:40'), findsOneWidget);

    await tester.tap(inPane(ja.playerPause));
    await settle(tester);
    expect(h.nowPlaying.isPlaying, isFalse);
    expect(inPane(ja.playerPlay), findsOneWidget);
    expect(h.engine.calls.sublist(1), ['seek:85.0', 'seek:100.0', 'pause']);
  });

  testWidgets('ミニプレーヤーの ▶︎ で再生と一時停止を切り替える', (tester) async {
    final h = await open(tester, seed: addShow);
    await tester.tap(find.text('朝の番組'));
    await settle(tester);
    await tester.tap(find.text('2月の回'));
    await settle(tester);
    final mini = find.byType(MiniPlayer);
    expect(
      find.descendant(
        of: mini,
        matching: find.bySemanticsLabel(ja.playerPause),
      ),
      findsOneWidget,
    );
    await tester.tap(
      find.descendant(
        of: mini,
        matching: find.bySemanticsLabel(ja.playerPause),
      ),
    );
    await settle(tester);
    expect(h.engine.calls.last, 'pause');
    expect(
      find.descendant(of: mini, matching: find.bySemanticsLabel(ja.playerPlay)),
      findsOneWidget,
    );
  });

  testWidgets('FREE: フォルダ6件目は作らずに案内を出す（既定の3件も数える）', (tester) async {
    final h = await open(
      tester,
      seed: (h) async {
        await h.library.createFolder(name: '四つ目', isPaid: false);
        await h.library.createFolder(name: '五つ目', isPaid: false);
      },
    );
    expect(h.plan.isPaid, isFalse);
    await tester.tap(find.bySemanticsLabel(ja.menuLabel));
    await tester.pumpAndSettle();
    await tester.tap(find.text(ja.createFolder));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(EditableText).last, '六つ目');
    await tester.pump();
    await tester.tap(find.bySemanticsLabel(ja.createFolder).last);
    await settle(tester);
    expect(find.text(ja.folderCreationLimitReached), findsOneWidget);
    expect(h.library.folderCount, 5);
    expect(h.library.folders.map((f) => f.name), isNot(contains('六つ目')));
  });

  testWidgets('フォルダを作るとカードが増え、子フォルダは長押しから作れる', (tester) async {
    final h = await open(tester);
    await tester.tap(find.bySemanticsLabel(ja.menuLabel));
    await tester.pumpAndSettle();
    await tester.tap(find.text(ja.createFolder));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(EditableText).last, '英語');
    await tester.tap(find.bySemanticsLabel('headphones'));
    await tester.pump();
    await tester.tap(find.bySemanticsLabel(ja.createFolder).last);
    await settle(tester);
    final created = h.library.rootFolders.last;
    expect((created.name, created.iconName), ('英語', 'headphones'));
    expect(find.text('英語'), findsOneWidget);

    await tester.longPress(find.text('英語'));
    await tester.pumpAndSettle();
    await tester.tap(find.text(ja.createSubfolder));
    await tester.pumpAndSettle();
    expect(find.text(ja.parentFolder), findsOneWidget);
    await tester.enterText(find.byType(EditableText).last, '単語');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await settle(tester);
    expect(h.library.children(created.id).single.name, '単語');
    expect(find.text('単語'), findsOneWidget);
  });

  testWidgets('番組を長押しで持ち上げ、別のフォルダの見出しへ落とすと移る', (tester) async {
    final h = await open(tester, seed: addShow);
    final [_, later, study] = h.library.rootFolders;
    final gesture = await tester.startGesture(
      tester.getCenter(find.text('朝の番組')),
    );
    await tester.pump(const Duration(milliseconds: 700));
    final target = tester.getCenter(find.text('学習用'));
    for (var i = 1; i <= 10; i++) {
      await gesture.moveTo(
        Offset.lerp(tester.getCenter(find.text('朝の番組').first), target, i / 10)!,
      );
      await tester.pump(const Duration(milliseconds: 16));
    }
    await gesture.up();
    await settle(tester);
    expect(h.library.showsIn(later.id), isEmpty);
    expect(h.library.showsIn(study.id).single.title, '朝の番組');
  });

  testWidgets('番組を長押しして動かさずに離すと、メニューが出る', (tester) async {
    await open(tester, seed: addShow);
    await tester.longPress(find.text('朝の番組'));
    await tester.pumpAndSettle();
    expect(find.text(ja.episodeList), findsOneWidget);
    expect(find.text(ja.removeFromFolder), findsOneWidget);
  });

  testWidgets('行を左へスワイプして削除: 番組をフォルダから外す', (tester) async {
    final h = await open(tester, seed: addShow);
    await tester.drag(find.text('朝の番組'), const Offset(-200, 0));
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel(ja.removeFromFolder));
    await settle(tester);
    expect(find.text('朝の番組'), findsNothing);
    expect(h.library.shows, isEmpty, reason: 'どのフォルダにも無いので消える');
  });

  testWidgets('子フォルダの⭐️で、お気に入りにショートカットが出る', (tester) async {
    final h = await open(
      tester,
      seed: (h) async {
        await h.library.createFolder(
          name: 'ニュース',
          parentId: h.library.rootFolders[1].id,
          isPaid: true,
        );
      },
    );
    expect(find.text('ニュース'), findsOneWidget);
    // 「お気に入り」フォルダの名前も同じ言葉なので、⭐️ ボタン（後ろの方）を押す。
    await tester.tap(find.bySemanticsLabel(ja.favorite).last);
    await settle(tester);
    expect(find.text('ニュース'), findsNWidgets(2), reason: 'お気に入りの中にも出る');
    expect(
      h.library.pinnedTargets(h.library.rootFolders.first).single.name,
      'ニュース',
    );
  });

  testWidgets('エピソードの長押しで再生済みにでき、再生済みを隠す設定で消える', (tester) async {
    final h = await open(tester, seed: addShow);
    await tester.tap(find.text('朝の番組'));
    await settle(tester);
    await tester.longPress(find.text('2月の回'));
    await tester.pumpAndSettle();
    await tester.tap(find.text(ja.markAsPlayed));
    await settle(tester);
    expect(h.library.searchEpisodes('2月').single.isPlayed, isTrue);
    h.settings.hidePlayedEpisodes = true;
    await settle(tester);
    expect(find.text('2月の回'), findsNothing);
    expect(find.text('1月の回'), findsOneWidget);
  });

  testWidgets('長い一覧を開くと、先頭へ・末尾へのジャンプが出る', (tester) async {
    final h = await open(
      tester,
      seed: (h) => addShow(
        h,
        episodes: [
          for (var i = 1; i <= 12; i++)
            EpisodeDraft(
              title: '第$i回',
              audioURL: 'https://a/$i',
              publishedAt: DateTime.utc(2025, 1, i),
            ),
        ],
      ),
    );
    expect(find.bySemanticsLabel(ja.jumpToEpisodeListTop), findsNothing);
    await tester.tap(find.text('朝の番組'));
    await settle(tester);
    expect(find.bySemanticsLabel(ja.jumpToEpisodeListTop), findsOneWidget);
    expect(find.bySemanticsLabel(ja.jumpToNowPlayingEpisode), findsNothing);

    await tester.tap(find.text('第2回'));
    await settle(tester);
    expect(find.bySemanticsLabel(ja.jumpToNowPlayingEpisode), findsOneWidget);

    await tester.tap(find.bySemanticsLabel(ja.jumpToEpisodeListBottom));
    await tester.pumpAndSettle();
    expect(find.text('第12回').hitTestable(), findsOneWidget);
    // ミニプレーヤーにも番組名が出るので、一覧の中だけを見る。
    expect(
      find
          .descendant(
            of: find.byType(LibraryScreen),
            matching: find.text('朝の番組'),
          )
          .hitTestable(),
      findsNothing,
    );

    await tester.tap(find.bySemanticsLabel(ja.jumpToEpisodeListTop));
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.byType(LibraryScreen),
        matching: find.text('朝の番組'),
      ),
    );
    await settle(tester);
    expect(
      find.bySemanticsLabel(ja.jumpToEpisodeListTop),
      findsNothing,
      reason: '閉じたら消える',
    );
    expect(h.jump.active, isNull);
  });

  testWidgets('子フォルダが10件以上並ぶフォルダでも、先頭へ・末尾へが出る（Flutter 版だけ）', (tester) async {
    final h = await open(
      tester,
      seed: (h) async {
        final parent = h.library.rootFolders[1];
        for (var i = 1; i <= 12; i++) {
          await h.library.createFolder(
            name: '子${i.toString().padLeft(2, '0')}',
            parentId: parent.id,
            isPaid: true,
          );
        }
      },
    );
    expect(find.bySemanticsLabel(ja.jumpToEpisodeListTop), findsOneWidget);
    expect(find.bySemanticsLabel(ja.jumpToNowPlayingEpisode), findsNothing);
    expect(find.text('子12').hitTestable(), findsNothing);

    await tester.tap(find.bySemanticsLabel(ja.jumpToEpisodeListBottom));
    await tester.pumpAndSettle();
    expect(find.text('子12').hitTestable(), findsOneWidget);

    await tester.tap(find.bySemanticsLabel(ja.jumpToEpisodeListTop));
    await tester.pumpAndSettle();
    expect(find.text('子01').hitTestable(), findsOneWidget);

    await tester.tap(find.text(h.library.rootFolders[1].name));
    await settle(tester);
    expect(
      find.bySemanticsLabel(ja.jumpToEpisodeListTop),
      findsNothing,
      reason: '畳んだら消える',
    );
    expect(h.jump.active, isNull);
  });

  testWidgets('引っ張って更新: 最後まで走り、件数を出す', (tester) async {
    final h = await open(
      tester,
      seed: (h) => addShow(h, episodes: const []),
      fetcher: _OneFeed(),
    );
    await tester.fling(
      find.byType(CustomScrollView),
      const Offset(0, 400),
      1200,
    );
    // 待つあいだインジケータが回り続けるので、pumpAndSettle は使わない。
    for (var i = 0; i < 15; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(
      find.text(
        ja.refreshResultMessage(shows: 1, updated: 0, added: 2, failed: 0),
      ),
      findsOneWidget,
    );
    expect(h.library.episodes.length, 2);
  });

  testWidgets('「…」の「フォルダに追加」で、探して選んだ回をフォルダへ入れる', (tester) async {
    final h = await open(tester, seed: addShow);
    await tester.tap(find.bySemanticsLabel(ja.menuLabel));
    await tester.pumpAndSettle();
    await tester.tap(find.text(ja.addEpisodeToFolderShort));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(EditableText).last, 'コーヒー');
    await tester.pumpAndSettle();
    await tester.tap(find.text('1月の回'));
    await tester.pump();
    await tester.tap(find.byType(SheetActionButton));
    await tester.pumpAndSettle();
    await tester.tap(find.text('学習用').last);
    await settle(tester);
    expect(
      h.library.episodesIn(h.library.rootFolders[2].id).single.title,
      '1月の回',
    );
  });

  test('再生時間の表示', () {
    expect(playbackLabel(0, 0), isNull);
    expect(playbackLabel(65, 0), '1:05');
    expect(playbackLabel(65, 3725), '1:05 / 1:02:05');
  });
}

class _OneFeed implements FeedFetcher {
  @override
  Future<ParsedFeed> fetch(String feedURL) async => const ParsedFeed(
    title: 'F',
    episodes: [
      ParsedEpisode(title: 'A', audioURL: 'https://a/x1'),
      ParsedEpisode(title: 'B', audioURL: 'https://a/x2'),
    ],
  );
}
