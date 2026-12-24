import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:osm_pod/data/library_database.dart';
import 'package:osm_pod/data/library_store.dart';
import 'package:osm_pod/data/models.dart';
import 'package:osm_pod/l10n/app_language.dart';
import 'package:osm_pod/l10n/app_strings.dart';
import 'package:osm_pod/playback/now_playing.dart';
import 'package:osm_pod/settings/app_settings.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'support/fake_player_engine.dart';

const ja = AppStrings(AppLanguage.japanese);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  late Directory dir;
  late LibraryStore store;
  late AppSettings settings;
  late FakePlayerEngine engine;
  late NowPlaying nowPlaying;
  late List<Episode> episodes;

  Future<LibraryStore> open() async => LibraryStore.load(
    await LibraryDatabase.open(
      path: '${dir.path}/l.sqlite',
      factory: databaseFactoryFfi,
    ),
  );

  /// 書き込みは別の isolate で進むので、実時間も少し待つ。
  Future<void> flush() async {
    for (var i = 0; i < 3; i++) {
      await pumpEventQueue();
      await Future<void>.delayed(const Duration(milliseconds: 30));
    }
  }

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('osm_pod_playback_test');
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    store = await open();
    settings = await AppSettings.load(SharedPreferencesAsync());
    final show = (await store.addShow(
      title: '朝の番組',
      feedURL: 'https://example.com/feed',
      isPaid: true,
    )).show;
    episodes = await store.insertEpisodes(show.id, const [
      EpisodeDraft(
        title: '1',
        audioURL: 'https://example.com/1.mp3',
        isNew: true,
      ),
      EpisodeDraft(title: '2', audioURL: 'https://example.com/2.mp3'),
      EpisodeDraft(title: 'ローカル', audioURL: 'localfolder://key/a.mp3'),
    ]);
    engine = FakePlayerEngine();
    nowPlaying = NowPlaying(engine)..attach(store, settings);
  });

  tearDown(() async {
    nowPlaying.dispose();
    // 待たずに投げた保存を終わらせてから閉じる。
    await flush();
    await store.close();
    await dir.delete(recursive: true);
  });

  /// 保存（待たずに投げている書き込み）が終わってから、開き直して読む。
  Future<Episode> reread(Episode e) async {
    await flush();
    await store.close();
    store = await open();
    return store.episode(e.id)!;
  }

  test('エピソードを押すと保存位置から鳴り、前回の記録と新着の印を更新する', () async {
    final e = episodes[0]..playbackPosition = 42;
    await nowPlaying.select(e);

    expect(engine.calls, ['load:play@42.0']);
    expect(engine.lastURL, 'https://example.com/1.mp3');
    expect(nowPlaying.isPlaying, isTrue);
    expect(nowPlaying.time.value.position, 42);
    expect(settings.lastPlayingEpisodeAudioURL, 'https://example.com/1.mp3');
    expect((await reread(e)).isNew, isFalse);
  });

  test('今のエピソードをもう一度押すと一時停止し、止めた位置をすぐ保存する', () async {
    final e = episodes[0];
    await nowPlaying.select(e);
    engine.tick(130);
    await nowPlaying.select(e);

    expect(engine.calls.last, 'pause');
    expect(nowPlaying.isPlaying, isFalse);
    expect((await reread(e)).playbackPosition, 130);
  });

  test('15秒戻るは表示をすぐ戻し、連打すると前の目標から積み上がる', () async {
    await nowPlaying.select(episodes[0]);
    engine.duration = 600;
    engine.tick(100);

    final pending = nowPlaying.skip(-15);
    // エンジンの知らせを待たずに表示が戻る。
    expect(nowPlaying.time.value.position, 85);
    await pending;
    await nowPlaying.skip(-15);

    expect(engine.calls.where((c) => c.startsWith('seek')), [
      'seek:85.0',
      'seek:70.0',
    ]);
    expect(nowPlaying.time.value.position, 70);
  });

  test('先頭より前・末尾より後へは動かない', () async {
    await nowPlaying.select(episodes[0]);
    engine.duration = 100;
    engine.tick(5);
    await nowPlaying.skip(-15);
    expect(nowPlaying.time.value.position, 0);
    engine.tick(95);
    await nowPlaying.skip(15);
    expect(nowPlaying.time.value.position, 100);
  });

  test('一時停止中にシークしてから再生すると、その位置から鳴る', () async {
    await nowPlaying.select(episodes[0]);
    engine.duration = 600;
    engine.tick(10);
    await nowPlaying.pause();
    await nowPlaying.seek(300);
    await nowPlaying.play();

    expect(engine.calls.sublist(1), ['pause', 'seek:300.0', 'play']);
    expect(engine.position, 300);
    expect(nowPlaying.isPlaying, isTrue);
    expect(nowPlaying.time.value.position, 300);
  });

  test('前回のエピソードは、保存位置で一時停止のまま戻す', () async {
    final e = episodes[1]..playbackPosition = 77;
    await store.saveEpisode(e);
    settings.lastPlayingEpisodeAudioURL = e.audioURL;

    await NowPlaying(engine).restoreLastEpisode(store, settings);

    expect(engine.calls, ['load:paused@77.0']);
    expect(engine.isPlaying, isFalse);
  });

  test('最後まで聴いて続きがないエピソードは戻さず、記録を消す', () async {
    final e = episodes[1]
      ..isPlayed = true
      ..playbackPosition = 0;
    await store.saveEpisode(e);
    settings.lastPlayingEpisodeAudioURL = e.audioURL;

    final restored = NowPlaying(engine);
    await restored.restoreLastEpisode(store, settings);

    expect(engine.calls, isEmpty);
    expect(restored.episode, isNull);
    expect(settings.lastPlayingEpisodeAudioURL, isNull);
  });

  test('終わりの知らせで再生済みにし、位置を最初へ戻して、同じ番組の次へ進む', () async {
    final e = episodes[0];
    await nowPlaying.select(e);
    engine.tick(590);
    engine.finish();
    await pumpEventQueue();

    expect(nowPlaying.episode?.id, episodes[1].id);
    expect(nowPlaying.isPlaying, isTrue);
    expect(engine.calls.last, 'load:play@0.0');
    final saved = await reread(e);
    expect(saved.isPlayed, isTrue);
    expect(saved.playbackPosition, 0);
  });

  test('前のエピソードの遅れた知らせは捨てる', () async {
    await nowPlaying.select(episodes[0]);
    await nowPlaying.select(episodes[1]);
    engine.tick(3);
    engine.emitStale(episodes[0].audioURL, 500);

    expect(nowPlaying.episode?.id, episodes[1].id);
    expect(nowPlaying.time.value.position, 3);
  });

  test('割り込み・機器の切断で止まったら止まったまま。位置は保存する', () async {
    final e = episodes[0];
    await nowPlaying.select(e);
    engine.tick(200);
    engine.externalPause('interruptionBegan');

    expect(nowPlaying.isPlaying, isFalse);
    expect(engine.calls, ['load:play@0.0']);
    expect((await reread(e)).playbackPosition, 200);
  });

  test('ロック画面の再生・停止は、そのままアプリの状態になる', () async {
    await nowPlaying.select(episodes[0]);
    engine.externalPause('remote');
    expect(nowPlaying.isPlaying, isFalse);
    engine.remotePlay();
    expect(nowPlaying.isPlaying, isTrue);
  });

  test('開けないローカルファイルは鳴らさず、理由を残す', () async {
    await nowPlaying.select(episodes[2]);

    expect(engine.calls, ['stop']);
    expect(nowPlaying.failure, isNotNull);
    expect(nowPlaying.isPlaying, isFalse);
  });

  test('再生できる場所: コピー済みファイル → ネットの URL。ブックマークは不可', () async {
    final file = File('${dir.path}/a.m4a')..writeAsBytesSync([0]);
    Episode ep(String url, {String? path}) => Episode(
      id: 0,
      showId: 0,
      title: '',
      audioURL: url,
      downloadedAudioPath: path,
    );
    expect(
      NowPlaying.playableURL(ep('local://x', path: file.path)),
      Uri.file(file.path).toString(),
    );
    expect(NowPlaying.playableURL(ep('local://x', path: '/nope')), isNull);
    expect(NowPlaying.playableURL(ep('localfile://key')), isNull);
    expect(NowPlaying.playableURL(ep(' https://a/b.mp3 ')), 'https://a/b.mp3');
    expect(NowPlaying.playableURL(ep('ftp://a/b.mp3')), isNull);
  });
}
