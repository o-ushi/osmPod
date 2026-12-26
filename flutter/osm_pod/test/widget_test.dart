import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:osm_pod/theme/app_palette.dart';
import 'package:osm_pod/data/library_store.dart';
import 'package:osm_pod/screens/player_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/app_harness.dart';

void main() {
  final dir = useTestEnvironment();

  /// 前回のエピソードを戻した状態で起動する。
  Future<Harness> boot(
    WidgetTester tester, {
    Future<void> Function(SharedPreferencesAsync prefs)? before,
    bool restoreEpisode = false,
  }) => bootApp(
    tester,
    dir(),
    before: before,
    seed: !restoreEpisode
        ? null
        : (h) async {
            final show = (await h.library.addShow(
              title: '番組',
              feedURL: 'https://x/f',
              isPaid: true,
            )).show;
            await h.library.insertEpisodes(show.id, const [
              EpisodeDraft(title: '前回の回', audioURL: 'https://x/1.mp3'),
            ]);
            h.settings.lastPlayingEpisodeAudioURL = 'https://x/1.mp3';
            await h.nowPlaying.restoreLastEpisode(h.library, h.settings);
          },
  );

  testWidgets('初回はスタートアップ → 使い方 → ライブラリの順。検索の同意は起動時に聞かない', (tester) async {
    setSize(tester, const Size(393, 852));
    final h = await boot(tester);
    await tester.pumpWidget(h.app());
    await tester.pump();
    expect(find.text(ja.privacy.consentAgreeButton), findsNothing);
    expect(h.consent.hasCurrentDecision, isFalse);
    expect(find.text(ja.startupStart), findsOneWidget);

    await tester.tap(find.text(ja.startupStart));
    await tester.pumpAndSettle();
    expect(find.text(ja.usageTitle), findsOneWidget);

    await tester.tap(find.text(ja.usageGoHome));
    await tester.pumpAndSettle();
    expect(find.text(ja.usageTitle), findsNothing);
    expect(find.text('学習用'), findsOneWidget);
    expect(find.byType(PlayerPane), findsNothing, reason: 'iPhone は1カラム');
  });

  testWidgets('スタートアップで「次回から表示しない」→ 今回は使い方を出し、次回はどちらも出さない', (tester) async {
    setSize(tester, const Size(393, 852));
    final h = await boot(tester, before: decided);
    await tester.pumpWidget(h.app());
    await tester.pump();
    await tester.tap(find.text(ja.startupDontShowAgain));
    await tester.pump();
    await tester.tap(find.text(ja.startupStart));
    await tester.pumpAndSettle();
    expect((h.startup.showStartup, h.startup.showUsage), (false, false));
    expect(
      find.text(ja.usageTitle),
      findsOneWidget,
      reason: 'Swift と同じく、押す前の値で今回の行き先を決める',
    );

    await tester.pumpWidget(const SizedBox());
    final next = await boot(
      tester,
      before: (p) async {
        await decided(p);
        await p.setBool('showStartupScreen', false);
        await p.setBool('showUsageScreen', false);
      },
    );
    await tester.pumpWidget(next.app());
    await tester.pump();
    expect(find.text(ja.startupStart), findsNothing);
    expect(find.text(ja.usageTitle), findsNothing);
    expect(find.text('学習用'), findsOneWidget);
  });

  testWidgets('使い方だけオフなら、スタートアップの次はライブラリ', (tester) async {
    setSize(tester, const Size(393, 852));
    final h = await boot(
      tester,
      before: (p) async {
        await decided(p);
        await p.setBool('showUsageScreen', false);
      },
    );
    await tester.pumpWidget(h.app());
    await tester.pump();
    await tester.tap(find.text(ja.startupStart));
    await tester.pumpAndSettle();
    expect(find.text(ja.usageTitle), findsNothing);
    expect(find.text('学習用'), findsOneWidget);
  });

  testWidgets('URL で開かれた起動では、スタートアップと使い方を出さない', (tester) async {
    setSize(tester, const Size(393, 852));
    final h = await boot(tester, before: decided);
    // 起動時に URL が届いた状態（iOS の受け口の代わりに、受けたことにする）。
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('osm_pod/link'),
      (call) async =>
          call.method == 'take' ? 'osmpod-flutter://import-shared-shows' : null,
    );
    await tester.runAsync(h.link.take);
    expect(h.link.opened, isTrue);
    await tester.pumpWidget(h.app());
    await tester.pump();
    expect(find.text(ja.startupStart), findsNothing);
    expect(find.text('学習用'), findsOneWidget);
  });

  testWidgets('左端から右へスワイプすると、スタートアップ（使い方がオンなら使い方）へ戻る', (tester) async {
    setSize(tester, const Size(393, 852));
    final h = await boot(
      tester,
      before: (p) async {
        await decided(p);
        await p.setBool('showUsageScreen', false);
      },
    );
    await tester.pumpWidget(h.app());
    await tester.pump();
    await tester.tap(find.text(ja.startupStart));
    await tester.pumpAndSettle();
    expect(find.text(ja.startupStart), findsNothing);

    await tester.dragFrom(const Offset(4, 400), const Offset(150, 0));
    await tester.pumpAndSettle();
    expect(find.text(ja.startupStart), findsOneWidget);
  });

  testWidgets('スタートアップがオフなら、左端スワイプでも戻らない', (tester) async {
    setSize(tester, const Size(393, 852));
    final h = await boot(tester, before: noGuides);
    await tester.pumpWidget(h.app());
    await tester.pump();
    await tester.dragFrom(const Offset(4, 400), const Offset(150, 0));
    await tester.pumpAndSettle();
    expect(find.text(ja.startupStart), findsNothing);
  });

  group('画面の組み方', () {
    testWidgets('iPhone: 1カラムで、前回のエピソードがあればミニプレーヤー', (tester) async {
      setSize(tester, const Size(393, 852));
      final h = await boot(tester, before: noGuides, restoreEpisode: true);
      await tester.pumpWidget(h.app());
      await tester.pump();
      expect(find.byType(MiniPlayer), findsOneWidget);
      expect(find.byType(PlayerPane), findsNothing);
      expect(find.text('前回の回'), findsOneWidget);
    });

    testWidgets('iPad 横: 左ライブラリ・右再生（幅は 40% と 420 の小さい方）、ミニプレーヤーなし', (
      tester,
    ) async {
      setSize(tester, const Size(1366, 1024));
      final h = await boot(tester, before: noGuides, restoreEpisode: true);
      await tester.pumpWidget(h.app());
      await tester.pump();
      expect(find.byType(MiniPlayer), findsNothing);
      expect(find.byType(PlayerPane), findsOneWidget);
      expect(tester.getSize(find.byType(PlayerPane)).width, 420);
      expect(tester.getTopLeft(find.byType(PlayerPane)).dx, greaterThan(900));
    });

    testWidgets('iPad 横: 右ペインの上（ステータスバーの下）は帯と同じ濃い青', (tester) async {
      setSize(tester, const Size(1366, 1024));
      tester.view.padding = const FakeViewPadding(top: 24 * 3);
      addTearDown(tester.view.resetPadding);
      final h = await boot(tester, before: noGuides, restoreEpisode: true);
      await tester.pumpWidget(h.app());
      await tester.pump();
      final pane = tester.getRect(find.byType(PlayerPane));
      expect(pane.top, 24, reason: '再生ペインはステータスバーの下から');
      final strip = find.byWidgetPredicate(
        (w) => w is Container && w.color == AppPalette.heroEnd,
      );
      expect(
        tester.getRect(strip),
        Rect.fromLTRB(pane.left, 0, pane.right, 24),
      );
    });

    testWidgets('iPad 横（狭い）: 右は画面幅の 40%', (tester) async {
      setSize(tester, const Size(1000, 744));
      final h = await boot(tester, before: noGuides);
      await tester.pumpWidget(h.app());
      await tester.pump();
      expect(tester.getSize(find.byType(PlayerPane)).width, 400);
      expect(
        find.text(ja.playerPaneEmptyTitle),
        findsOneWidget,
        reason: '何も再生していなければ案内',
      );
    });

    testWidgets('iPad 縦: 2ペインにならない', (tester) async {
      setSize(tester, const Size(1024, 1366));
      final h = await boot(tester, before: noGuides, restoreEpisode: true);
      await tester.pumpWidget(h.app());
      await tester.pump();
      expect(find.byType(PlayerPane), findsNothing);
      expect(find.byType(MiniPlayer), findsOneWidget);
    });

    testWidgets('iPhone は横長でも 2ペインにしない', (tester) async {
      setSize(tester, const Size(852, 393));
      final h = await boot(tester, before: noGuides);
      await tester.pumpWidget(h.app());
      await tester.pump();
      expect(find.byType(PlayerPane), findsNothing);
    });

    testWidgets('iPad の小さな横長の窓でも 2ペイン（端末で決める）', (tester) async {
      setSize(tester, const Size(820, 560), isPad: true);
      final h = await boot(tester, before: noGuides);
      await tester.pumpWidget(h.app());
      await tester.pump();
      expect(tester.getSize(find.byType(PlayerPane)).width, 328);
    });

    testWidgets('iPad の縦長の窓では 2ペインにしない', (tester) async {
      setSize(tester, const Size(500, 900), isPad: true);
      final h = await boot(tester, before: noGuides);
      await tester.pumpWidget(h.app());
      await tester.pump();
      expect(find.byType(PlayerPane), findsNothing);
    });
  });
}
