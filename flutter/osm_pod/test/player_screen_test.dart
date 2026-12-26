import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:osm_pod/data/library_store.dart';
import 'package:osm_pod/data/plain_text.dart';
import 'package:osm_pod/playback/player_engine.dart';
import 'package:osm_pod/screens/library_screen.dart';
import 'package:osm_pod/screens/player_screen.dart';

import 'support/app_harness.dart';

/// 再生画面・ミニプレーヤー・次へ（ステップ10）。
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

  /// 「あとで聴く」に番組を1つ、日付の無い回を混ぜて3回。別の番組にも新着を1回。
  Future<void> seed(Harness h) async {
    final later = h.library.rootFolders[1].id;
    final show = (await h.library.addShow(
      title: '朝の番組',
      feedURL: 'https://a/f',
      folderId: later,
      isPaid: true,
    )).show;
    await h.library.insertEpisodes(show.id, [
      EpisodeDraft(
        title: '第1回',
        audioURL: 'https://a/1',
        publishedAt: DateTime.utc(2025, 1),
        summary: '<p>コーヒーの話 &amp; 紅茶</p><p>後半</p>',
      ),
      EpisodeDraft(
        title: '第2回',
        audioURL: 'https://a/2',
        publishedAt: DateTime.utc(2025, 2),
      ),
      const EpisodeDraft(title: '第3回（日付なし）', audioURL: 'https://a/3'),
    ]);
    final other = (await h.library.addShow(
      title: '別の番組',
      feedURL: 'https://b/f',
      folderId: later,
      isPaid: true,
    )).show;
    await h.library.insertEpisodes(other.id, [
      EpisodeDraft(
        title: '別の新着',
        audioURL: 'https://b/1',
        publishedAt: DateTime.utc(2025, 1, 10),
        isNew: true,
      ),
    ]);
  }

  Future<Harness> open(WidgetTester tester, {required Size size}) async {
    setSize(tester, size);
    final h = await bootApp(tester, dir(), before: noGuides, seed: seed);
    await tester.pumpWidget(h.app());
    await tester.pumpAndSettle();
    await tester.tap(find.text('朝の番組'));
    await settle(tester);
    return h;
  }

  Finder label(String text, {Type? inside}) => inside == null
      ? find.bySemanticsLabel(text)
      : find.descendant(
          of: find.byType(inside),
          matching: find.bySemanticsLabel(text),
        );

  testWidgets('iPhone: タップで鳴り、ミニプレーヤーと再生画面とエンジンが同じ位置・状態', (tester) async {
    final h = await open(tester, size: const Size(393, 852));
    expect(find.byType(MiniPlayer), findsNothing);

    await tester.tap(find.text('第1回'));
    await settle(tester);
    expect(h.engine.calls, ['load:play@0.0']);
    expect(find.byType(MiniPlayer), findsOneWidget);
    expect(label(ja.playerPause, inside: MiniPlayer), findsOneWidget);

    // ミニプレーヤーを押すと再生シート。
    await tester.tap(
      find.descendant(of: find.byType(MiniPlayer), matching: find.text('第1回')),
    );
    await tester.pumpAndSettle();
    final sheet = find.byType(PlayerPane);
    expect(sheet, findsOneWidget);
    expect(label(ja.repeatPlayback, inside: PlayerPane), findsOneWidget);
    expect(label(ja.favorite, inside: PlayerPane), findsOneWidget);
    expect(label(ja.skipToNextEpisode, inside: PlayerPane), findsOneWidget);
    // 概要は HTML を外して出す。
    expect(find.text('コーヒーの話 & 紅茶\n\n後半'), findsOneWidget);

    h.engine.duration = 1800;
    h.engine.tick(754);
    await tester.pump();
    expect(find.byKey(const ValueKey('playerElapsed')), findsOneWidget);
    expect(find.text('12:34'), findsOneWidget);
    expect(find.text('30:00'), findsOneWidget);
    expect(h.nowPlaying.time.value.position, h.engine.position);

    // ロック画面で止めると、シートもミニプレーヤーも ▶︎ になる。
    h.engine.externalPause('remote');
    await tester.pump();
    expect(label(ja.playerPlay, inside: PlayerPane), findsOneWidget);
    expect(label(ja.playerPlay, inside: MiniPlayer), findsOneWidget);
  });

  testWidgets('再生画面の次へ: 同じ番組の隣、日付の無い回へも進み、別の番組へは飛ばない', (tester) async {
    final h = await open(tester, size: const Size(1366, 1024));
    await tester.tap(find.text('第2回'));
    await settle(tester);

    await tester.tap(label(ja.skipToNextEpisode, inside: PlayerPane));
    await settle(tester);
    expect(h.nowPlaying.episode?.title, '第3回（日付なし）');
    expect(h.engine.calls.last, 'load:play@0.0');

    // 番組の最後。自動再生オフなので何もしない（別の番組の新着へ行かない）。
    await tester.tap(label(ja.skipToNextEpisode, inside: PlayerPane));
    await settle(tester);
    expect(h.nowPlaying.episode?.title, '第3回（日付なし）');
  });

  testWidgets('ヘッダーの次へは、何も再生していなければ押せず、再生中は隣へ進む', (tester) async {
    final h = await open(tester, size: const Size(393, 852));
    await tester.tap(label(ja.skipToNextEpisode, inside: LibraryScreen));
    await settle(tester);
    expect(h.engine.calls, isEmpty);

    await tester.tap(find.text('第1回'));
    await settle(tester);
    await tester.tap(label(ja.skipToNextEpisode, inside: LibraryScreen));
    await settle(tester);
    expect(h.nowPlaying.episode?.title, '第2回');
  });

  testWidgets('リピートとお気に入りを再生画面で切り替える', (tester) async {
    final h = await open(tester, size: const Size(1366, 1024));
    await tester.tap(find.text('第1回'));
    await settle(tester);

    await tester.tap(label(ja.repeatPlayback, inside: PlayerPane));
    await settle(tester);
    expect(h.nowPlaying.isRepeatEnabled, isTrue);
    expect(h.engine.repeat, isTrue);

    await tester.tap(label(ja.favorite, inside: PlayerPane));
    await settle(tester);
    expect(h.nowPlaying.episode?.isFavorite, isTrue);
    expect(label(ja.favorited, inside: PlayerPane), findsOneWidget);
  });

  testWidgets('接続待ち・配信元が遅い・止めた理由を、ミニプレーヤーは番組名の代わりに出す', (tester) async {
    final h = await open(tester, size: const Size(393, 852));
    await tester.tap(find.text('第1回'));
    await settle(tester);
    Finder inMini(String text) =>
        find.descendant(of: find.byType(MiniPlayer), matching: find.text(text));
    expect(inMini('朝の番組'), findsOneWidget);

    h.engine.emitTrouble(waiting: true);
    await tester.pump();
    expect(inMini(ja.waitingForConnectionShort), findsOneWidget);
    expect(inMini('朝の番組'), findsNothing);

    h.engine.emitTrouble(waiting: true, sourceSlow: true);
    await tester.pump();
    expect(inMini(ja.sourceSlowShort), findsOneWidget);

    h.engine.emitTrouble(notice: PlaybackNotice.stalledGaveUp);
    await tester.pump();
    expect(inMini(ja.playbackStoppedStalledShort), findsOneWidget);
  });

  testWidgets('iPad: 横は右ペイン、縦に回すとミニプレーヤー。再生は止めず読み込み直さない', (tester) async {
    final h = await open(tester, size: const Size(1366, 1024));
    await tester.tap(find.text('第1回'));
    await settle(tester);
    expect(find.byType(PlayerPane), findsOneWidget);
    expect(find.byType(MiniPlayer), findsNothing);

    setSize(tester, const Size(1024, 1366));
    await tester.pumpAndSettle();
    expect(find.byType(PlayerPane), findsNothing);
    expect(find.byType(MiniPlayer), findsOneWidget);
    expect(h.nowPlaying.isPlaying, isTrue);
    expect(h.engine.calls, ['load:play@0.0'], reason: '回しても命令は出ない');

    setSize(tester, const Size(1366, 1024));
    await tester.pumpAndSettle();
    expect(find.byType(PlayerPane), findsOneWidget);
    expect(h.engine.calls, ['load:play@0.0']);
  });

  test('概要の HTML を素の文に', () {
    expect(
      plainTextFromHtml('a<br/>b&nbsp;&lt;c&gt; &#12354;&#x3044;<b>x</b>'),
      'a\nb <c> あいx',
    );
    expect(plainTextFromHtml('  \n\n\n  '), '');
  });
}
