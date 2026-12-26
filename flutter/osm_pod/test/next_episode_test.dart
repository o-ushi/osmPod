import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:osm_pod/data/library_database.dart';
import 'package:osm_pod/data/library_store.dart';
import 'package:osm_pod/data/models.dart';
import 'package:osm_pod/playback/next_episode.dart';
import 'package:osm_pod/playback/now_playing.dart';
import 'package:osm_pod/playback/player_engine.dart';
import 'package:osm_pod/settings/app_settings.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'support/fake_player_engine.dart';

/// 次のエピソード（ステップ10、作業C）。
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  late Directory dir;
  late LibraryStore store;
  late AppSettings settings;
  late Map<String, Episode> ep;
  late Show showA;
  late Show showB;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('osm_pod_next_test');
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    store = await LibraryStore.load(
      await LibraryDatabase.open(
        path: '${dir.path}/l.sqlite',
        factory: databaseFactoryFfi,
      ),
    );
    settings = await AppSettings.load(SharedPreferencesAsync());
    showA = (await store.addShow(
      title: 'A',
      feedURL: 'https://a/feed',
      isPaid: true,
    )).show;
    showB = (await store.addShow(
      title: 'B',
      feedURL: 'https://b/feed',
      isPaid: true,
    )).show;
    // 入れる順と並びの順を変えておく。日付の無い回は並びの最後（名前順）。
    final a = await store.insertEpisodes(showA.id, [
      EpisodeDraft(
        title: 'a2',
        audioURL: 'https://a/2',
        publishedAt: DateTime.utc(2025, 2),
      ),
      const EpisodeDraft(title: 'a4', audioURL: 'https://a/4'),
      EpisodeDraft(
        title: 'a1',
        audioURL: 'https://a/1',
        publishedAt: DateTime.utc(2025, 1),
      ),
      const EpisodeDraft(title: 'a3', audioURL: 'https://a/3'),
    ]);
    final b = await store.insertEpisodes(showB.id, [
      // 別の番組の新着。ランダムオフの「次」では選ばれてはいけない。
      EpisodeDraft(
        title: 'b1',
        audioURL: 'https://b/1',
        publishedAt: DateTime.utc(2025, 1, 15),
        isNew: true,
      ),
    ]);
    ep = {
      for (final e in [...a, ...b]) e.title: e,
    };
  });

  tearDown(() async {
    await Future<void>.delayed(const Duration(milliseconds: 50));
    await store.close();
    await dir.delete(recursive: true);
  });

  String? next(String title, {Random? random}) =>
      nextEpisode(store, settings, ep[title]!, random: random)?.title;

  group('ランダムオフ', () {
    test('同じ番組の並びの隣へ進み、別の番組には飛ばない', () {
      expect(next('a1'), 'a2');
      expect(next('a2'), 'a3', reason: '日付が無くても並びの隣');
      expect(next('a3'), 'a4');
    });

    test('番組の最後で、自動再生オフなら止まる', () {
      expect(next('a4'), isNull);
    });

    test('番組の最後で、自動再生オンなら設定の選び方（新着が先）', () {
      settings.autoPlayEnabled = true;
      expect(next('a4'), 'b1');
    });

    test('自動再生から外した番組は選ばない', () {
      settings
        ..autoPlayEnabled = true
        ..autoPlayExcludedShowFeedURLs = {showB.feedURL};
      // B を外すと、同じ番組の中から選ぶ。
      final picked = next('a4');
      expect(picked, isNot('b1'));
      expect(picked, isNotNull);
    });

    test('再生済みを飛ばす設定なら、同じ番組の中で再生済みを飛ばす', () {
      settings.skipPlayedEpisodes = true;
      ep['a2']!.isPlayed = true;
      expect(next('a1'), 'a3');
    });

    test('並びの向き（降順）に従う', () {
      settings.episodeSortAscending = false;
      expect(next('a2'), 'a1');
      expect(next('a1'), isNull);
    });
  });

  test('ランダムオン: 全番組の未再生から、今の回以外を選ぶ', () {
    settings.randomModeEnabled = true;
    ep['a2']!.isPlayed = true;
    final seen = <String?>{};
    for (var i = 0; i < 40; i++) {
      seen.add(next('a1', random: Random(i)));
    }
    expect(seen, containsAll(['a3', 'a4', 'b1']));
    expect(seen, isNot(contains('a1')));
    expect(seen, isNot(contains('a2')));
  });

  group('NowPlaying', () {
    late FakePlayerEngine engine;
    late NowPlaying nowPlaying;

    setUp(() {
      engine = FakePlayerEngine();
      nowPlaying = NowPlaying(engine)..attach(store, settings);
    });

    tearDown(() => nowPlaying.dispose());

    test('終わったら同じ番組の隣を鳴らす。番組の最後で自動再生オフなら止める', () async {
      await nowPlaying.select(ep['a3']!);
      engine.finish();
      await pumpEventQueue();
      expect(nowPlaying.episode?.title, 'a4');
      expect(nowPlaying.isPlaying, isTrue);
      expect(ep['a3']!.isPlayed, isTrue);

      engine.finish();
      await pumpEventQueue();
      expect(nowPlaying.episode?.title, 'a4');
      expect(nowPlaying.isPlaying, isFalse);
      expect(engine.calls.last, 'finishQueue');
    });

    test('次へボタン: 再生済みにせず隣へ。鳴っていれば鳴らし、止まっていれば止めたまま', () async {
      await nowPlaying.select(ep['a1']!);
      await nowPlaying.skipToNext();
      expect(nowPlaying.episode?.title, 'a2');
      expect(engine.calls.last, 'load:play@0.0');
      expect(ep['a1']!.isPlayed, isFalse);

      await nowPlaying.pause();
      await nowPlaying.skipToNext();
      expect(nowPlaying.episode?.title, 'a3');
      expect(engine.calls.last, 'load:paused@0.0');
      expect(nowPlaying.isPlaying, isFalse);
    });

    test('次へボタンは、番組の最後で自動再生オフなら何もしない', () async {
      await nowPlaying.select(ep['a4']!);
      final before = engine.calls.length;
      await nowPlaying.skipToNext();
      expect(nowPlaying.episode?.title, 'a4');
      expect(engine.calls.length, before);
    });

    test('リピート中は終わっても同じ回を最初から', () async {
      await nowPlaying.select(ep['a1']!);
      await nowPlaying.toggleRepeat();
      expect(nowPlaying.isRepeatEnabled, isTrue);
      expect(engine.calls.last, 'repeat:true');
      engine.finish();
      await pumpEventQueue();
      expect(nowPlaying.episode?.title, 'a1');
      expect(nowPlaying.isPlaying, isTrue);
      expect(ep['a1']!.isPlayed, isFalse);
    });

    test('接続待ち・配信元が遅い・止めた理由を受け取り、次の回で消える', () async {
      await nowPlaying.select(ep['a1']!);
      engine.emitTrouble(waiting: true, sourceSlow: true);
      expect(nowPlaying.isWaitingForConnection, isTrue);
      expect(nowPlaying.isSourceSlow, isTrue);
      engine.emitTrouble(notice: PlaybackNotice.sourceTooSlow);
      expect(nowPlaying.notice, PlaybackNotice.sourceTooSlow);
      expect(nowPlaying.isWaitingForConnection, isFalse);

      await nowPlaying.skipToNext();
      expect(nowPlaying.notice, isNull);
    });
  });
}
