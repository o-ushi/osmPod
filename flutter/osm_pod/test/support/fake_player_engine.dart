import 'dart:async';

import 'package:osm_pod/playback/player_engine.dart';

/// テスト用の再生エンジン。iOS 側と同じ順で知らせを返す（命令はすぐ反映する）。
class FakePlayerEngine implements PlayerEngine {
  final _sync = StreamController<PlayerEvent>.broadcast(sync: true);
  late final _controller = _Reentrant(_sync);
  final calls = <String>[];

  String? id;
  bool isPlaying = false;
  double position = 0;
  double duration = 0;
  String? lastURL;

  @override
  Stream<PlayerEvent> get events => _sync.stream;

  void _emit(String trigger) => _controller.add(
    PlayerStateEvent(
      id,
      isPlaying: isPlaying,
      position: position,
      duration: duration,
      trigger: trigger,
    ),
  );

  /// 再生が進んだ（周期の知らせ）。
  void tick(double to) {
    position = to;
    _emit('tick');
  }

  /// 外から止まった（割り込み・機器の切断・ロック画面）。
  void externalPause(String trigger) {
    isPlaying = false;
    _emit(trigger);
  }

  void remotePlay() {
    isPlaying = true;
    _emit('remote');
  }

  /// 最後まで再生した。リピート中は最初から鳴り続ける（iOS 側と同じ）。
  void finish() {
    position = 0;
    if (repeat) {
      _emit('repeat');
      return;
    }
    final finished = id;
    isPlaying = false;
    _emit('ended');
    _controller.add(PlayerEndedEvent(finished));
  }

  /// load に渡されたきっかけ。
  final triggers = <String>[];

  /// 別の id で古い知らせを送る（捨てられることの確認用）。
  void emitStale(String staleId, double at) => _controller.add(
    PlayerStateEvent(staleId, isPlaying: true, position: at, duration: 999),
  );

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
  }) async {
    triggers.add(trigger);
    calls.add('load:${autoPlay ? 'play' : 'paused'}@$position');
    this.id = id;
    lastURL = url;
    this.position = position;
    this.duration = duration;
    isPlaying = autoPlay;
    _emit(autoPlay ? 'start' : 'loadPaused');
  }

  @override
  Future<void> play() async {
    calls.add('play');
    isPlaying = true;
    _emit('app');
  }

  @override
  Future<void> pause() async {
    calls.add('pause');
    isPlaying = false;
    _emit('app');
  }

  @override
  Future<void> toggle() => isPlaying ? pause() : play();

  @override
  Future<void> seek(double seconds) async {
    calls.add('seek:$seconds');
    position = seconds;
    _emit('seek');
  }

  @override
  Future<void> skip(double seconds) => seek(position + seconds);

  bool repeat = false;

  @override
  Future<void> setRepeat(bool enabled) async {
    calls.add('repeat:$enabled');
    repeat = enabled;
  }

  @override
  Future<void> finishQueue() async => calls.add('finishQueue');

  /// 接続待ちなどの知らせ。
  void emitTrouble({
    bool waiting = false,
    bool sourceSlow = false,
    PlaybackNotice? notice,
  }) {
    if (notice != null) isPlaying = false;
    _controller.add(
      PlayerStateEvent(
        id,
        isPlaying: isPlaying,
        position: position,
        duration: duration,
        waiting: waiting,
        sourceSlow: sourceSlow,
        notice: notice,
      ),
    );
  }

  @override
  Future<void> stop() async {
    calls.add('stop');
    id = null;
    isPlaying = false;
    _emit('stop');
  }
}

/// 知らせの途中で次の知らせ（終わり → 次の回の読み込み）が来たら、今のが終わってから送る。
class _Reentrant {
  _Reentrant(this._inner);

  final StreamController<PlayerEvent> _inner;
  final _queue = <PlayerEvent>[];
  bool _firing = false;

  void add(PlayerEvent event) {
    _queue.add(event);
    if (_firing) return;
    _firing = true;
    while (_queue.isNotEmpty) {
      _inner.add(_queue.removeAt(0));
    }
    _firing = false;
  }
}
