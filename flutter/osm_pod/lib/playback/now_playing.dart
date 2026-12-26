import 'dart:async';
import 'dart:math' as math;
import 'dart:math' show Random;

import 'package:flutter/widgets.dart';

import '../data/episode_downloads.dart';
import '../data/library_store.dart';
import '../data/local_audio_url.dart';
import '../data/local_files.dart';
import '../data/models.dart';
import '../settings/app_settings.dart';
import 'next_episode.dart';
import 'player_engine.dart';

/// 再生位置と長さ（秒）。毎秒変わるので、[NowPlaying] 本体とは別に知らせる
/// （一覧の行が毎秒描き直されないように。Swift 版 `PlaybackChromeState` と同じ考え）。
@immutable
class PlaybackTime {
  const PlaybackTime(this.position, this.duration);

  static const zero = PlaybackTime(0, 0);

  final double position;
  final double duration;

  @override
  bool operator ==(Object other) =>
      other is PlaybackTime &&
      other.position == position &&
      other.duration == duration;

  @override
  int get hashCode => Object.hash(position, duration);
}

/// 今のエピソードと再生状態の、Flutter 側の写し。再生の正は iOS 側の [PlayerEngine] で、
/// ここは命令を送り、知らせを受けて画面へ渡し、再生位置をライブラリへ保存するだけ。
class NowPlaying extends ChangeNotifier {
  NowPlaying(this._engine, {Random? random, this._files})
    : _random = random ?? Random() {
    _subscription = _engine.events.listen(_onEvent);
  }

  final PlayerEngine _engine;
  final LocalFileAccess? _files;
  final Random _random;
  late final StreamSubscription<PlayerEvent> _subscription;
  LibraryStore? _store;
  AppSettings? _settings;
  Timer? _saveTimer;
  AppLifecycleListener? _lifecycle;
  bool _inBackground = false;

  /// フォアグラウンドで再生中、この間隔で位置を保存する（Swift 版と同じ 10 秒）。
  static const saveInterval = Duration(seconds: 10);

  Episode? get episode => _episode;
  Episode? _episode;

  bool get isPlaying => _isPlaying;
  bool _isPlaying = false;

  /// 再生位置と長さ。毎秒変わる。
  final ValueNotifier<PlaybackTime> time = ValueNotifier(PlaybackTime.zero);

  /// 終わったら最初から繰り返す（アプリを閉じると戻る。Swift と同じ）。
  bool get isRepeatEnabled => _isRepeatEnabled;
  bool _isRepeatEnabled = false;

  /// 再生しようとしているのに音が届いていない（「接続待ち」）。
  bool get isWaitingForConnection => _isWaiting;
  bool _isWaiting = false;

  /// 配信元からの転送が遅い。
  bool get isSourceSlow => _isSourceSlow;
  bool _isSourceSlow = false;

  /// 読み込めずに自動で止めた理由。次に再生を始めたら消える。
  PlaybackNotice? get notice => _notice;
  PlaybackNotice? _notice;

  /// 最後に再生できなかった理由（再生できない URL、読み込み失敗）。次に再生を始めたら消す。
  String? get failure => _failure;
  String? _failure;

  /// 再生できなかったのが File Provider の準備の失敗なら、その理由（表示用）。
  LocalFilePrepFailed? get preparationFailure => _prepFailure;
  LocalFilePrepFailed? _prepFailure;

  /// Dropbox などのファイルを取り寄せている間の表示（Swift `CloudFilePreparationState`）。
  CloudPreparation? get preparation => _preparation;
  CloudPreparation? _preparation;

  /// ライブラリが開けたら呼ぶ。位置の保存先と、前回のエピソードの記録に使う。
  void attach(LibraryStore store, AppSettings settings) {
    _store = store;
    _settings = settings;
    _lifecycle ??= AppLifecycleListener(onStateChange: _onLifecycle);
  }

  /// 一覧で押したエピソードを鳴らす（Swift `AudioPlayerService.play`）。
  /// 今のエピソードを押したら、再生と一時停止を切り替える。
  Future<void> select(Episode episode) async {
    if (_episode?.id == episode.id) {
      await togglePlayPause();
      return;
    }
    await _begin(episode, autoPlay: true, trigger: 'select');
  }

  Future<void> togglePlayPause() async {
    if (_episode == null) return;
    await _engine.toggle();
  }

  Future<void> play() async {
    if (_episode == null) return;
    await _engine.play();
  }

  Future<void> pause() => _engine.pause();

  Future<void> toggleRepeat() async {
    _isRepeatEnabled = !_isRepeatEnabled;
    notifyListeners();
    await _engine.setRepeat(_isRepeatEnabled);
  }

  /// 今のエピソードを再生済みにせず、次へ進む（Swift `skipToNextEpisode`）。
  /// 止まっているときは切り替えるだけで鳴らさない（誤タップで音が出ないように）。
  Future<void> skipToNext() async {
    final current = _episode;
    final store = _store;
    final settings = _settings;
    if (current == null || store == null || settings == null) return;
    final next = nextEpisode(store, settings, current, random: _random);
    if (next == null) return;
    await _begin(next, autoPlay: _isPlaying, trigger: 'skipNext');
  }

  /// 位置を動かす。一時停止中でもよく、次に再生するとそこから鳴る。
  Future<void> seek(double seconds) async {
    if (_episode == null) return;
    final d = time.value.duration;
    final target = d > 0
        ? seconds.clamp(0, d).toDouble()
        : math.max(0.0, seconds);
    // 表示はすぐ目標へ（エンジンの知らせを待たずに跳ね返らない）。
    time.value = PlaybackTime(target, d);
    await _engine.seek(target);
  }

  /// 15 秒戻る／進むなど。基準は表示中の位置。
  Future<void> skip(double seconds) => seek(time.value.position + seconds);

  /// 終了前に再生していたエピソードを、一時停止のまま戻す（Swift `restoreLastEpisodeIfNeeded`）。
  Future<void> restoreLastEpisode(
    LibraryStore store,
    AppSettings settings,
  ) async {
    attach(store, settings);
    final url = settings.lastPlayingEpisodeAudioURL;
    if (url == null || url.isEmpty || _episode != null) return;
    final episode = store.episodeByAudioURL(url);
    // 見つからない・最後まで聴いて続きがないなら、戻さず記録も消す。
    if (episode == null ||
        (episode.isPlayed && episode.playbackPosition <= 0)) {
      settings.lastPlayingEpisodeAudioURL = null;
      return;
    }
    await _begin(episode, autoPlay: false, trigger: 'restore');
  }

  /// 今の回を外し、再生を止める（ライブラリを全部消したとき）。
  Future<void> clear() async {
    _saveTimer?.cancel();
    _episode = null;
    _isPlaying = false;
    _failure = null;
    _prepFailure = null;
    _preparation = null;
    _notice = null;
    time.value = const PlaybackTime(0, 0);
    await _engine.stop();
    notifyListeners();
  }

  /// 再生できる場所。端末内のファイル（ダウンロード・取り込んだコピー）→ ネットの URL の順。
  /// ブックマーク経由のファイル（`localfile://` / `localfolder://`）は [_openLocal] で開く。
  static String? playableURL(Episode e) {
    final path = resolveStoredFilePath(e.downloadedAudioPath);
    if (path != null) return Uri.file(path).toString();
    if (LocalAudioRef.parse(e.audioURL) != null) return null;
    final uri = Uri.tryParse(e.audioURL.trim());
    if (uri == null || !(uri.isScheme('http') || uri.isScheme('https'))) {
      return null;
    }
    return uri.toString();
  }

  Future<void> _begin(
    Episode episode, {
    required bool autoPlay,
    String trigger = 'app',
  }) async {
    _persist();
    _episode = episode;
    _isPlaying = false;
    _failure = null;
    _prepFailure = null;
    _preparation = null;
    _isWaiting = false;
    _isSourceSlow = false;
    _notice = null;
    time.value = PlaybackTime(episode.playbackPosition, episode.totalDuration);
    // アプリを強制終了しても次の起動で戻せるよう、始めた時点で記録する。
    _settings?.lastPlayingEpisodeAudioURL = episode.audioURL;
    notifyListeners();
    if (autoPlay && episode.isNew) {
      episode.isNew = false;
      unawaited(_store?.saveEpisode(episode));
    }
    var url = playableURL(episode);
    if (url == null &&
        _files != null &&
        LocalAudioRef.parse(episode.audioURL) != null) {
      url = await _openLocal(episode);
      if (!identical(_episode, episode)) return; // 待つ間に別の回へ移った
    }
    if (url == null) {
      _failure ??= 'unplayable';
      _preparation = null;
      await _engine.stop();
      notifyListeners();
      return;
    }
    final show = _store?.show(episode.showId);
    final own = episode.artworkURL?.trim();
    await _engine.load(
      id: episode.audioURL,
      url: url,
      title: episode.title,
      artist: show?.title ?? '',
      artworkURL: (own != null && own.isNotEmpty) ? own : show?.artworkURL,
      position: episode.playbackPosition,
      duration: episode.totalDuration,
      autoPlay: autoPlay,
      trigger: trigger,
    );
  }

  /// ローカルファイルの場所を開き、File Provider の実体が無ければ取り寄せてから返す
  /// （Swift `prepareBookmarkedFileAndStartPlayback`）。開けなければ null。
  Future<String?> _openLocal(Episode episode) async {
    final files = _files!;
    final path = await files.resolve(episode);
    if (path == null || !identical(_episode, episode)) return null;
    if (await files.needsPreparation(path)) {
      if (!identical(_episode, episode)) return null;
      _preparation = CloudPreparation(fileName: path.split('/').last);
      notifyListeners();
      try {
        await files.prepare(
          path,
          onProgress: (value) {
            if (!identical(_episode, episode)) return;
            _preparation = _preparation?.withProgress(value);
            notifyListeners();
          },
        );
      } on LocalFilePrepFailed catch (e) {
        if (identical(_episode, episode)) {
          _prepFailure = e;
          _failure = 'preparation';
        }
        return null;
      }
      if (!identical(_episode, episode)) return null;
      _preparation = _preparation?.startingPlayback();
      notifyListeners();
    }
    return Uri.file(path).toString();
  }

  void _onEvent(PlayerEvent event) {
    final e = _episode;
    // 前のエピソードの遅れた知らせは捨てる。
    if (e == null || event.id != e.audioURL) return;
    switch (event) {
      case PlayerStateEvent():
        time.value = PlaybackTime(event.position, event.duration);
        if (event.duration > 0 && event.duration != e.totalDuration) {
          e.totalDuration = event.duration;
        }
        // 取り寄せのあと、読み込めたら表示を消す。
        if ((_preparation?.isStartingPlayback ?? false) &&
            (event.isPlaying || event.duration > 0)) {
          _preparation = null;
          notifyListeners();
        }
        if (event.waiting != _isWaiting ||
            event.sourceSlow != _isSourceSlow ||
            event.notice != _notice) {
          _isWaiting = event.waiting;
          _isSourceSlow = event.sourceSlow;
          _notice = event.notice;
          notifyListeners();
        }
        if (event.isPlaying != _isPlaying) {
          _isPlaying = event.isPlaying;
          if (_isPlaying) {
            _failure = null;
            _startPeriodicSave();
          } else {
            _saveTimer?.cancel();
            // 止まったところはすぐ書く（いつ戻ってくるか分からない）。
            _persist(force: true);
          }
          notifyListeners();
        }
      case PlayerEndedEvent():
        _saveTimer?.cancel();
        _isPlaying = false;
        e
          ..isPlayed = true
          ..isNew = false
          ..playbackPosition = 0;
        time.value = PlaybackTime(0, time.value.duration);
        unawaited(_store?.saveEpisode(e));
        notifyListeners();
        unawaited(_advanceAfterEnd(e));
      case PlayerFailedEvent():
        _failure = event.message.isEmpty ? 'failed' : event.message;
        _preparation = null;
        notifyListeners();
    }
  }

  /// 終わったら次へ。次が無ければ止まり、エンジンが待っていたセッションを手放す。
  Future<void> _advanceAfterEnd(Episode finished) async {
    final store = _store;
    final settings = _settings;
    final next = store == null || settings == null
        ? null
        : nextEpisode(store, settings, finished, random: _random);
    if (next == null) {
      await _engine.finishQueue();
      return;
    }
    await _begin(next, autoPlay: true, trigger: 'autoNext');
  }

  void _startPeriodicSave() {
    _saveTimer?.cancel();
    _saveTimer = Timer.periodic(saveInterval, (_) => _persist());
  }

  /// 今の位置をライブラリへ書く（変わったときだけ）。バックグラウンドでは [force] のときだけ書く。
  void _persist({bool force = false}) {
    final e = _episode;
    final store = _store;
    if (e == null || store == null) return;
    if (_inBackground && !force) return;
    final position = time.value.position;
    final changed =
        e.playbackPosition != position ||
        (time.value.duration > 0 && e.totalDuration != time.value.duration);
    if (!changed) return;
    e.playbackPosition = position;
    if (position > 0) e.isNew = false;
    unawaited(store.saveEpisode(e));
  }

  void _onLifecycle(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.inactive:
        // まだフォアグラウンドの延長なので、ここで書いておく。
        _persist(force: true);
      case AppLifecycleState.hidden || AppLifecycleState.paused:
        _inBackground = true;
      case AppLifecycleState.resumed:
        _inBackground = false;
        _persist();
      case AppLifecycleState.detached:
        break;
    }
  }

  @override
  void dispose() {
    _saveTimer?.cancel();
    _lifecycle?.dispose();
    unawaited(_subscription.cancel());
    time.dispose();
    super.dispose();
  }
}

/// Dropbox などのファイルを取り寄せている間の表示。[progress] は 0〜1、分からなければ null。
@immutable
class CloudPreparation {
  const CloudPreparation({
    required this.fileName,
    this.progress,
    this.isStartingPlayback = false,
  });

  final String fileName;
  final double? progress;

  /// 取り寄せが済み、再生を始めているところ。
  final bool isStartingPlayback;

  int? get percent =>
      progress == null ? null : (progress! * 100).clamp(0, 100).toInt();

  CloudPreparation withProgress(double? value) =>
      CloudPreparation(fileName: fileName, progress: value);

  CloudPreparation startingPlayback() =>
      CloudPreparation(fileName: fileName, isStartingPlayback: true);
}
