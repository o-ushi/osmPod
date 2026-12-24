import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../data/models.dart';

import '../data/library_store.dart';
import 'now_playing.dart';

/// ステップ9の確認用（シミュレータを手で操作できないため）。
/// `--dart-define=PLAYER_CHECK_URL=<音声の URL>` のときだけ動く。
/// ボタンと同じ命令・ロック画面と同じ処理を順に送り、アプリの正・AVPlayer の実値・
/// ロック画面へ書いた値を `PLAYERCHECK` で始まる行に残す。
class PlayerCheck {
  static const url = String.fromEnvironment('PLAYER_CHECK_URL');
  static const _channel = MethodChannel('osm_pod/player');

  /// `restore` なら鳴らさず、前回の復元のあとの状態だけ残す。
  static const mode = String.fromEnvironment('PLAYER_CHECK_MODE');

  static Future<void> run(LibraryStore store, NowPlaying nowPlaying) async {
    if (url.isEmpty) return;
    if (mode == 'restore') {
      await Future<void>.delayed(const Duration(seconds: 3));
      final e = nowPlaying.episode;
      debugPrint(
        'PLAYERCHECK R restored=${e?.title} saved=${e?.playbackPosition} '
        'app.isPlaying=${nowPlaying.isPlaying} '
        'app.time=${nowPlaying.time.value.position}',
      );
      final n = await _channel.invokeMapMethod<String, Object?>(
        'debugSnapshot',
      );
      debugPrint('PLAYERCHECK R engine=$n');
      return;
    }
    if (mode == 'step10') return _step10(store, nowPlaying);
    if (mode == 'rotate') return _rotate(store, nowPlaying);
    var episode = store.episodeByAudioURL(url);
    if (episode == null) {
      final show = (await store.addShow(
        title: '再生の確認',
        feedURL: 'local://player-check',
        isPaid: true,
      )).show;
      await store.insertEpisodes(show.id, [
        EpisodeDraft(title: '確認用の音声', audioURL: url),
      ]);
      episode = store.episodeByAudioURL(url)!;
    }
    episode.playbackPosition = 0;
    await store.saveEpisode(episode);

    Future<void> wait(double s) =>
        Future.delayed(Duration(milliseconds: (s * 1000).round()));
    Future<void> snap(String label) async {
      final n = await _channel.invokeMapMethod<String, Object?>(
        'debugSnapshot',
      );
      String f(Object? v) => v is double ? v.toStringAsFixed(1) : '$v';
      debugPrint(
        'PLAYERCHECK $label '
        'app.isPlaying=${nowPlaying.isPlaying} '
        'app.time=${nowPlaying.time.value.position.toStringAsFixed(1)} '
        'engine.isPlaying=${n?['isPlaying']} engine.pos=${f(n?['position'])} '
        'av.time=${f(n?['avTime'])} av.rate=${f(n?['avRate'])} '
        'np.rate=${f(n?['npRate'])} np.state=${n?['npState']} '
        'np.elapsed=${f(n?['npElapsed'])} '
        'session=${n?['sessionActive']} bg=${n?['background']}',
      );
    }

    Future<void> remote(String command) =>
        _channel.invokeMethod('debugRemote', {'command': command});

    await nowPlaying.select(episode);
    await wait(20);
    await snap('A playing20s');

    // アプリの 15 秒戻る。直後と 4 秒後に、元の時刻へ跳ね返っていないか。
    await nowPlaying.skip(-15);
    await wait(0.3);
    await snap('B back15+0.3s');
    await wait(4);
    await snap('C back15+4.3s');

    // ロック画面の 15 秒戻るを 2 回続けて。
    await remote('skipBackward');
    await remote('skipBackward');
    await wait(0.3);
    await snap('D remoteBack30+0.3s');
    await wait(4);
    await snap('E remoteBack30+4.3s');

    // 一時停止中にシークしてから再生。
    await nowPlaying.pause();
    await wait(1);
    await nowPlaying.seek(120);
    await wait(1.5);
    await snap('F pausedSeek120');
    await nowPlaying.play();
    await wait(3);
    await snap('G play+3s');

    // ロック画面の停止・再生と、アプリの状態。
    await remote('pause');
    await wait(1.2);
    await snap('H remotePause');
    await remote('play');
    await wait(1.2);
    await snap('I remotePlay');

    // このあとは鳴らしたまま。バックグラウンドへ回しても進むかを見る。
    for (var i = 0; i < 60; i++) {
      await wait(10);
      await snap('J tick$i');
    }
  }

  // ---- ステップ10 ----

  /// [url] のホスト（例 http://127.0.0.1:8766）を土台に、確認用の番組を入れる。
  static Future<Map<String, Episode>> _seed10(LibraryStore store) async {
    final base = Uri.parse(url).replace(path: '').toString();
    Future<Show> show(String title, String feed) async =>
        (await store.addShow(title: title, feedURL: feed, isPaid: true)).show;
    if (store.episodeByAudioURL('$base/short1.m4a') == null) {
      final a = await show('確認A', 'local://check-a');
      await store.insertEpisodes(a.id, [
        EpisodeDraft(
          title: 'A1',
          audioURL: '$base/short1.m4a',
          publishedAt: DateTime.utc(2025, 1),
          summary: '<p>確認用の概要です。&amp; 記号も出ます。</p><p>二段落目。</p>',
        ),
        EpisodeDraft(
          title: 'A2',
          audioURL: '$base/short2.m4a',
          publishedAt: DateTime.utc(2025, 2),
        ),
        EpisodeDraft(title: 'A3（日付なし）', audioURL: '$base/short3.m4a'),
      ]);
      final b = await show('確認B', 'local://check-b');
      await store.insertEpisodes(b.id, [
        EpisodeDraft(
          title: 'B1（別番組の新着）',
          audioURL: '$base/tone.m4a',
          publishedAt: DateTime.utc(2025, 1, 10),
          isNew: true,
        ),
      ]);
      final c = await show('確認C（遅い配信元）', 'local://check-c');
      await store.insertEpisodes(c.id, [
        EpisodeDraft(title: 'C1', audioURL: '$base/slow/tone.m4a'),
      ]);
    }
    final all = {
      for (final u in [
        'short1.m4a',
        'short2.m4a',
        'short3.m4a',
        'tone.m4a',
        'slow/tone.m4a',
      ])
        u: store.episodeByAudioURL('$base/$u')!,
    };
    for (final e in all.values) {
      e
        ..playbackPosition = 0
        ..isPlayed = false;
      await store.saveEpisode(e);
    }
    return all;
  }

  static Future<void> _wait(double s) =>
      Future.delayed(Duration(milliseconds: (s * 1000).round()));

  static Future<void> _snap(String label, NowPlaying nowPlaying) async {
    final n = await _channel.invokeMapMethod<String, Object?>('debugSnapshot');
    String f(Object? v) => v is double ? v.toStringAsFixed(1) : '$v';
    debugPrint(
      'PLAYERCHECK $label app.episode=${nowPlaying.episode?.title} '
      'app.isPlaying=${nowPlaying.isPlaying} '
      'app.time=${nowPlaying.time.value.position.toStringAsFixed(1)} '
      'app.waiting=${nowPlaying.isWaitingForConnection} '
      'app.slow=${nowPlaying.isSourceSlow} app.notice=${nowPlaying.notice} '
      'engine.id=${(n?['id'] as String?)?.split('/').last} '
      'engine.isPlaying=${n?['isPlaying']} engine.pos=${f(n?['position'])} '
      'av.time=${f(n?['avTime'])} np.title=${n?['npTitle']} '
      'np.rate=${f(n?['npRate'])} np.state=${n?['npState']} '
      'np.elapsed=${f(n?['npElapsed'])} session=${n?['sessionActive']}',
    );
  }

  static Future<void> _step10(LibraryStore store, NowPlaying nowPlaying) async {
    final ep = await _seed10(store);
    var lastTitle = '';
    nowPlaying.addListener(() {
      final t = nowPlaying.episode?.title ?? '';
      if (t != lastTitle) {
        lastTitle = t;
        debugPrint('PLAYERCHECK episode→ $t playing=${nowPlaying.isPlaying}');
      }
    });

    // 1) A1 を末尾近くから。終わったら同じ番組の A2 へ（B1 の新着へは行かない）。
    await nowPlaying.select(ep['short1.m4a']!);
    await _wait(3);
    await nowPlaying.seek(nowPlaying.time.value.duration - 6);
    await _wait(1);
    await _snap('S0 A1-6s', nowPlaying);
    await _wait(9);
    await _snap('S1 afterEndA1', nowPlaying);
    debugPrint('PLAYERCHECK A1.isPlayed=${ep['short1.m4a']!.isPlayed}');

    // 2) 次へボタン: A2 → A3（日付なし）。
    await _wait(6);
    await _snap('S2 A2+6s(screenshot)', nowPlaying);
    await _wait(6);
    await nowPlaying.skipToNext();
    await _wait(3);
    await _snap('S3 next→A3', nowPlaying);
    debugPrint('PLAYERCHECK A2.isPlayed=${ep['short2.m4a']!.isPlayed}');

    // 3) 番組の最後で次へ: 何もしない。
    await nowPlaying.skipToNext();
    await _wait(1);
    await _snap('S4 nextAtLast', nowPlaying);

    // 4) A3 を最後まで。自動再生オフなので止まり、セッションを手放す。
    await nowPlaying.seek(nowPlaying.time.value.duration - 5);
    await _wait(16);
    await _snap('S5 afterEndA3', nowPlaying);
    debugPrint('PLAYERCHECK A3.isPlayed=${ep['short3.m4a']!.isPlayed}');

    // 5) 遅い配信元: 接続待ち → 配信元が遅い。
    await nowPlaying.select(ep['slow/tone.m4a']!);
    for (var i = 0; i < 9; i++) {
      await _wait(5);
      await _snap('S6 slow+${(i + 1) * 5}s', nowPlaying);
    }
    await nowPlaying.pause();
    await _wait(1);
    await _snap('S7 slowPaused', nowPlaying);
    debugPrint('PLAYERCHECK done');
  }

  /// iPad: 横で鳴らし、縦・横へ回しても止まらないか。
  static Future<void> _rotate(LibraryStore store, NowPlaying nowPlaying) async {
    final ep = await _seed10(store);
    await SystemChrome.setPreferredOrientations([
      DeviceOrientation.landscapeLeft,
    ]);
    await _wait(2);
    await nowPlaying.select(ep['tone.m4a']!);
    await _wait(6);
    await _snap('R1 landscape', nowPlaying);
    await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
    await _wait(6);
    await _snap('R2 portrait(screenshot)', nowPlaying);
    await SystemChrome.setPreferredOrientations([
      DeviceOrientation.landscapeLeft,
    ]);
    await _wait(6);
    await _snap('R3 landscape again(screenshot)', nowPlaying);
    debugPrint('PLAYERCHECK done');
  }
}
