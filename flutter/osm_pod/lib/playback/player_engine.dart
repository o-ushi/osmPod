import 'dart:async';

import 'package:flutter/services.dart';

/// iOS 側の再生エンジン（`ios/Runner/PlayerEngine.swift`）からの知らせ。
/// [id] は読み込んだエピソードの audioURL。別エピソードの遅れた知らせを捨てるのに使う。
sealed class PlayerEvent {
  const PlayerEvent(this.id);

  final String? id;
}

/// 再生の状態。正はエンジン側で、ここはその写し。
class PlayerStateEvent extends PlayerEvent {
  const PlayerStateEvent(
    super.id, {
    required this.isPlaying,
    required this.position,
    required this.duration,
    this.waiting = false,
    this.sourceSlow = false,
    this.notice,
    this.trigger = '',
  });

  final bool isPlaying;
  final double position;
  final double duration;

  /// 再生しようとしているのに音が届いていない（「接続待ち」）。
  final bool waiting;

  /// 配信元からの転送が遅い（「配信元が遅い」）。
  final bool sourceSlow;

  /// 読み込めずに自動で止めた理由。
  final PlaybackNotice? notice;

  /// 何が状態を変えたか（start / tick / seek / remote / interruptionBegan など）。
  final String trigger;
}

/// 読み込めずに自動で止めたときの知らせ（Swift `PlaybackNotice`）。
enum PlaybackNotice {
  /// 何度読み込み直しても音声が届かなかった。
  stalledGaveUp,

  /// 配信元が遅く、待っても流れなかった。
  sourceTooSlow,
}

/// 最後まで再生した（1回の再生につき1回だけ）。
class PlayerEndedEvent extends PlayerEvent {
  const PlayerEndedEvent(super.id);
}

/// 読み込めなかった（再生中に失敗した）。
class PlayerFailedEvent extends PlayerEvent {
  const PlayerFailedEvent(super.id, this.message);

  final String message;
}

/// 再生エンジンへの命令。アプリは [ChannelPlayerEngine]、テストは差し替え。
abstract class PlayerEngine {
  Stream<PlayerEvent> get events;

  /// [autoPlay] が false なら読み込むだけで、一時停止のまま待つ（前回の復元）。
  Future<void> load({
    required String id,
    required String url,
    required String title,
    required String artist,
    String? artworkURL,
    required double position,
    required double duration,
    required bool autoPlay,

    /// 何が読み込ませたか（開発者モードの記録用。Swift の trigger と同じ語）。
    String trigger = 'app',
  });

  Future<void> play();
  Future<void> pause();
  Future<void> toggle();
  Future<void> seek(double seconds);
  Future<void> skip(double seconds);
  Future<void> stop();

  /// 終わったら最初から繰り返す（アプリを閉じると戻る。Swift と同じ）。
  Future<void> setRepeat(bool enabled);

  /// 終わったあと次が無かった。待っていたセッションを手放す。
  Future<void> finishQueue();
}

class ChannelPlayerEngine implements PlayerEngine {
  static const _methods = MethodChannel('osm_pod/player');
  static const _events = EventChannel('osm_pod/player/events');

  @override
  late final Stream<PlayerEvent> events = _events
      .receiveBroadcastStream()
      .map((raw) => _decode(raw as Map<Object?, Object?>))
      .where((e) => e != null)
      .cast<PlayerEvent>();

  static PlayerEvent? _decode(Map<Object?, Object?> m) {
    final id = m['id'] as String?;
    double number(Object? v) => (v as num?)?.toDouble() ?? 0;
    return switch (m['type']) {
      'state' => PlayerStateEvent(
        id,
        isPlaying: m['isPlaying'] == true,
        position: number(m['position']),
        duration: number(m['duration']),
        waiting: m['waiting'] == true,
        sourceSlow: m['sourceSlow'] == true,
        notice: switch (m['notice']) {
          'stalledGaveUp' => PlaybackNotice.stalledGaveUp,
          'sourceTooSlow' => PlaybackNotice.sourceTooSlow,
          _ => null,
        },
        trigger: m['trigger'] as String? ?? '',
      ),
      'ended' => PlayerEndedEvent(id),
      'failed' => PlayerFailedEvent(id, m['message'] as String? ?? ''),
      _ => null,
    };
  }

  @override
  Future<void> load({
    required String id,
    required String url,
    required String title,
    required String artist,
    String? artworkURL,
    required double position,
    required double duration,
    required bool autoPlay,
    String trigger = 'app',
  }) => _methods.invokeMethod('load', {
    'trigger': trigger,
    'id': id,
    'url': url,
    'title': title,
    'artist': artist,
    'artworkURL': artworkURL,
    'position': position,
    'duration': duration,
    'autoPlay': autoPlay,
  });

  @override
  Future<void> play() => _methods.invokeMethod('play');

  @override
  Future<void> pause() => _methods.invokeMethod('pause');

  @override
  Future<void> toggle() => _methods.invokeMethod('toggle');

  @override
  Future<void> seek(double seconds) =>
      _methods.invokeMethod('seek', {'seconds': seconds});

  @override
  Future<void> skip(double seconds) =>
      _methods.invokeMethod('skip', {'seconds': seconds});

  @override
  Future<void> stop() => _methods.invokeMethod('stop');

  @override
  Future<void> setRepeat(bool enabled) =>
      _methods.invokeMethod('setRepeat', {'enabled': enabled});

  @override
  Future<void> finishQueue() => _methods.invokeMethod('finishQueue');
}
