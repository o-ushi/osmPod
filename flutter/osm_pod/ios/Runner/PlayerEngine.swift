@preconcurrency import AVFoundation
import Flutter
@preconcurrency import MediaPlayer
import Network
import UIKit
import os.log

private let playerLog = Logger(subsystem: "com.osamushikubo.osmPod.flutter", category: "Player")

/// 再生の正。AVPlayer・オーディオセッション・Now Playing・リモートコマンドをここだけで持つ。
/// Flutter は命令を送り、状態のイベントを受けて画面へ写すだけ（Swift 版 `AudioPlayerService` +
/// `NowPlayingSyncCoordinator` の再生まわりを移したもの）。次のエピソードを選ぶのはライブラリを持つ Flutter 側。
///
/// - 命令: `osm_pod/player`（load / play / pause / toggle / seek / skip / stop / setRepeat / finishQueue）
/// - 状態: `osm_pod/player/events`（`state` と、1回だけの `ended`、`failed`）
@MainActor
final class PlayerEngine: NSObject, FlutterStreamHandler {
  static let shared = PlayerEngine()

  static func register(with messenger: FlutterBinaryMessenger) {
    let engine = shared
    FlutterMethodChannel(name: "osm_pod/player", binaryMessenger: messenger)
      .setMethodCallHandler { call, result in
        MainActor.assumeIsolated { engine.handle(call, result: result) }
      }
    FlutterEventChannel(name: "osm_pod/player/events", binaryMessenger: messenger)
      .setStreamHandler(engine)
  }

  // MARK: - 状態

  private var player: AVPlayer?
  private var timeObserver: Any?
  private var endObserver: NSObjectProtocol?
  private var stalledObserver: NSObjectProtocol?
  private var statusObserver: NSKeyValueObservation?
  private var rateObserver: NSKeyValueObservation?
  private var timeControlObserver: NSKeyValueObservation?
  private var eventSink: FlutterEventSink?

  /// 今の音声の識別子（エピソードの audioURL）。イベントに付け、Flutter が別エピソードの通知を捨てられるようにする。
  private var episodeID: String?
  private var currentURL: URL?
  private var title = ""
  private var artist = ""
  private var artworkURL: URL?
  private var artworkImage: UIImage?
  private var artworkTask: Task<Void, Never>?

  /// ユーザーの再生意図。CC / ロック画面へ書くのもこれ。
  private(set) var isPlaying = false
  private var isRepeatEnabled = false
  private var currentTime: TimeInterval = 0
  private var duration: TimeInterval = 0
  /// エピソードを読み込むたびに増やす。古い再生の通知（時刻・終わり・長さ）を新しい再生へ混ぜない。
  private var playbackGeneration = 0
  /// 終わり処理は同じ再生で1回だけ。
  private var didReachPlaybackEnd = false

  /// seek 完了まで、周期サンプルで時刻を上書きしない。
  private var isSeeking = false
  /// seek のたびに増やす。古い seek の完了で、新しい seek の `isSeeking` を下ろさない。
  private var seekGeneration = 0
  /// 実時刻がここに近づくまで、seek 前に採った古いサンプルを捨てる（15秒戻るの跳ね返り防止）。
  private var pendingSeekTarget: TimeInterval?
  private var seekCompletedUptime: TimeInterval = 0
  private static let seekArrivalTolerance: TimeInterval = 3
  private static let seekArrivalTimeout: TimeInterval = 3
  /// 末尾までこれ以下で読み込みが止まったら、巻き戻して読み込み直さず終わりとして扱う
  /// （読み込み直すと同じ末尾がもう一度鳴る）。
  private static let nearEndThreshold: TimeInterval = 15

  // 読み込みの詰まり（Swift 版と同じ値）。
  /// 再生しようとしているのに音が届いていない（3秒続いたら立てる）。
  private var isWaitingForConnection = false
  /// 読み込みに失敗して、通信の回復を待っている。
  private var isNetworkStalled = false
  /// 配信元からの転送が、再生に必要な速さを大きく下回っている。
  private var isSourceSlow = false
  /// 読み込めずに自動で止めたときの知らせ（stalledGaveUp / sourceTooSlow）。次に再生を始めたら消す。
  private var notice: String?
  private var stallRetryCount = 0
  private static let maxStallRetries = 4
  private static let stallRetryTimeouts: [TimeInterval] = [15, 20, 30, 45, 60]
  private static let slowSourceGiveUpAfter: TimeInterval = 180
  private static let slowSourceRecheckInterval: TimeInterval = 30
  /// MP3 は必要な速さが分からないことが多いので、控えめに 64kbps とみなす。
  private static let fallbackRequiredBitrate: Double = 64_000
  private var slowWaitStartedUptime: TimeInterval?
  private var requiredBitrate: Double?
  private var currentItemStartedUptime: TimeInterval = 0
  /// 利用者の操作で鳴らし始めた時刻（再生の開始・再開）。直後のシェイクを無視するのに使う。
  private var userPlayStartedUptime: TimeInterval?
  /// 再生を始めてからこの秒数は、シェイクで戻さない（再生してすぐポケットにしまう動きで戻ってしまうため）。
  private static let shakeGraceAfterPlay: TimeInterval = 5
  private var lastStalledReloadUptime: TimeInterval = 0
  private var lastNetworkRecoveryUptime: TimeInterval = 0
  private var waitingIndicatorTask: Task<Void, Never>?
  private var watchdogTask: Task<Void, Never>?
  private var networkMonitor: NWPathMonitor?

  private var sessionIsActive = false
  private var isInBackground = false

  /// 開発者モードの記録に添える、直前の割り込み。
  private var lastInterruption: (summary: String, date: Date)?
  private var wasPlayingAtInterruption = false
  /// 終わったあと、Flutter が次のエピソードを決めるまでアプリを止めさせない。
  private var endBackgroundTask: UIBackgroundTaskIdentifier = .invalid
  private var endWaitTask: Task<Void, Never>?

  private var nowPlayingSession: MPNowPlayingSession?
  private var reassertTask: Task<Void, Never>?

  private var infoCenter: MPNowPlayingInfoCenter {
    nowPlayingSession?.nowPlayingInfoCenter ?? MPNowPlayingInfoCenter.default()
  }

  private var commandCenter: MPRemoteCommandCenter {
    nowPlayingSession?.remoteCommandCenter ?? MPRemoteCommandCenter.shared()
  }

  private override init() {
    super.init()
    do {
      try AVAudioSession.sharedInstance().setCategory(.playback, mode: .default, options: [])
    } catch {
      playerLog.error("setCategory failed: \(error.localizedDescription, privacy: .public)")
    }
    observeSession()
    observeLifecycle()
  }

  // MARK: - Flutter

  nonisolated func onListen(withArguments arguments: Any?, eventSink events: @escaping FlutterEventSink) -> FlutterError? {
    MainActor.assumeIsolated {
      eventSink = events
      emitState(trigger: "listen")
    }
    return nil
  }

  nonisolated func onCancel(withArguments arguments: Any?) -> FlutterError? {
    MainActor.assumeIsolated { eventSink = nil }
    return nil
  }

  private func handle(_ call: FlutterMethodCall, result: FlutterResult) {
    let args = call.arguments as? [String: Any] ?? [:]
    // 何が命令したか（開発者モードの記録用）。Flutter 側が渡さなければ "app"。
    let trigger = args["trigger"] as? String ?? "app"
    switch call.method {
    case "load":
      guard let id = args["id"] as? String,
            let raw = args["url"] as? String,
            let url = Self.playableURL(raw) else {
        result(FlutterError(code: "bad_url", message: "再生できない URL", details: nil))
        return
      }
      load(
        id: id,
        url: url,
        title: args["title"] as? String ?? "",
        artist: args["artist"] as? String ?? "",
        artwork: (args["artworkURL"] as? String).flatMap(Self.httpsURL),
        position: (args["position"] as? NSNumber)?.doubleValue ?? 0,
        duration: (args["duration"] as? NSNumber)?.doubleValue ?? 0,
        autoPlay: args["autoPlay"] as? Bool ?? true,
        trigger: trigger
      )
      result(nil)
    case "play": resume(trigger: trigger); result(nil)
    case "pause": pause(trigger: trigger); result(nil)
    case "toggle":
      if isPlaying { pause(trigger: trigger) } else { resume(trigger: trigger) }
      result(nil)
    case "seek":
      seek(to: (args["seconds"] as? NSNumber)?.doubleValue ?? 0, trigger: trigger)
      result(nil)
    case "skip":
      skip(by: (args["seconds"] as? NSNumber)?.doubleValue ?? 0, trigger: trigger)
      result(nil)
    case "stop": stop(); result(nil)
    case "setRepeat":
      isRepeatEnabled = args["enabled"] as? Bool ?? false
      result(nil)
    case "finishQueue":
      // 終わったあと次が無かった。セッションを他アプリへ返す。
      finishQueue()
      result(nil)
    case "debugRemote":
      // 確認用: ロック画面のボタンと同じ処理を呼ぶ（シミュレータでは押せないため）。
      switch args["command"] as? String {
      case "play": remotePlay()
      case "pause": remotePause()
      case "skipBackward": skip(by: -15, trigger: "remote")
      case "skipForward": skip(by: 15, trigger: "remote")
      case "seek": seek(to: (args["seconds"] as? NSNumber)?.doubleValue ?? 0, trigger: "remote")
      default: break
      }
      result(nil)
    case "debugSnapshot":
      result(debugSnapshot())
    default: result(FlutterMethodNotImplemented)
    }
  }

  private func emitState(trigger: String) {
    guard let eventSink else { return }
    eventSink([
      "type": "state",
      "id": episodeID as Any,
      "isPlaying": isPlaying,
      "position": currentTime,
      "duration": duration,
      "waiting": isWaitingForConnection,
      "sourceSlow": isSourceSlow,
      "notice": notice as Any,
      "trigger": trigger,
    ])
  }

  private func emit(_ type: String, extra: [String: Any] = [:]) {
    guard let eventSink else { return }
    var event: [String: Any] = ["type": type, "id": episodeID as Any]
    event.merge(extra) { _, new in new }
    eventSink(event)
  }

  // MARK: - 読み込み

  private func load(
    id: String,
    url: URL,
    title: String,
    artist: String,
    artwork: URL?,
    position: TimeInterval,
    duration: TimeInterval,
    autoPlay: Bool,
    trigger: String = "app"
  ) {
    record(autoPlay ? "start" : "loadPaused", trigger: trigger, extra: "newEpisodeID=\(id.suffix(10))")
    playerLog.info("load \(url.lastPathComponent, privacy: .public) at \(position)s autoPlay=\(autoPlay)")
    teardownPlayer()
    endWaitingForNext()
    playbackGeneration += 1
    let generation = playbackGeneration
    episodeID = id
    currentURL = url
    self.title = title
    self.artist = artist
    currentTime = max(position, 0)
    self.duration = duration
    didReachPlaybackEnd = false
    notice = nil
    requiredBitrate = nil
    resetStallTracking()
    if artworkURL != artwork {
      artworkURL = artwork
      artworkImage = nil
      loadArtwork()
    }

    let item = makeItem(url: url)
    let newPlayer = AVPlayer(playerItem: item)
    newPlayer.allowsExternalPlayback = false
    // ストリームはバッファ待ちを有効にして途切れを抑える。アプリ内のファイルは即時。
    // ブックマーク経由のファイル（アプリの外。Dropbox などの File Provider）は、実体の取得待ちが
    // あるので、ストリームと同じく待つ（Swift `startPlayback` の注記と同じ）。
    newPlayer.automaticallyWaitsToMinimizeStalling =
      !url.isFileURL || !url.standardizedFileURL.path.hasPrefix(NSHomeDirectory())
    player = newPlayer
    attachNowPlayingSession(to: newPlayer)
    attachPlayerObservers(generation: generation)
    attachItemObservers(item: item, generation: generation)
    Task { [weak self] in await self?.loadDuration(generation: generation) }

    if currentTime > 0 {
      // seek 完了前の周期サンプル（時刻 0）で表示を上書きしないよう、同じ経路で seek する。
      startTrackedSeek(to: currentTime)
    }

    if autoPlay {
      activateSession()
      playCurrentItem()
      isPlaying = true
      userPlayStartedUptime = ProcessInfo.processInfo.systemUptime
      applyNowPlayingInfo()
      scheduleReassert()
    } else {
      // 一時停止のまま待つ（前回の復元、止まっているときの「次へ」）。セッションは取らない。
      isPlaying = false
      newPlayer.defaultRate = 0
      applyNowPlayingInfo()
    }
    syncRemoteCommands()
    emitState(trigger: autoPlay ? "start" : "loadPaused")
  }

  private func makeItem(url: URL) -> AVPlayerItem {
    currentItemStartedUptime = ProcessInfo.processInfo.systemUptime
    let item = AVPlayerItem(asset: AVURLAsset(url: url))
    // 他アプリに CPU を取られても途切れにくいよう、ストリームだけ先読みを厚めにする。
    if !url.isFileURL { item.preferredForwardBufferDuration = 45 }
    return item
  }

  private func loadDuration(generation: Int) async {
    guard let asset = player?.currentItem?.asset,
          let value = try? await asset.load(.duration) else { return }
    let seconds = value.seconds
    guard seconds.isFinite, seconds > 0, generation == playbackGeneration else { return }
    duration = seconds
    applyNowPlayingInfo()
    emitState(trigger: "duration")
    // 「配信元が遅い」の判断に使う、再生に必要な速さ。
    if requiredBitrate == nil,
       let track = try? await asset.loadTracks(withMediaType: .audio).first,
       let rate = try? await track.load(.estimatedDataRate), rate > 0,
       generation == playbackGeneration {
      requiredBitrate = Double(rate)
    }
  }

  private func teardownPlayer() {
    player?.pause()
    if let timeObserver { player?.removeTimeObserver(timeObserver) }
    timeObserver = nil
    removeItemObservers()
    rateObserver?.invalidate()
    rateObserver = nil
    timeControlObserver?.invalidate()
    timeControlObserver = nil
    stopNetworkMonitor()
    cancelWatchdog()
    setWaitingForConnection(false)
    isNetworkStalled = false
    // 破棄する player の seek 完了は来ないか、来ても古い。次へ持ち越さない。
    seekGeneration += 1
    isSeeking = false
    pendingSeekTarget = nil
    reassertTask?.cancel()
    reassertTask = nil
    isPlaying = false
    player = nil
  }

  private func stop() {
    teardownPlayer()
    endWaitingForNext()
    playbackGeneration += 1
    episodeID = nil
    currentURL = nil
    currentTime = 0
    duration = 0
    notice = nil
    infoCenter.nowPlayingInfo = nil
    infoCenter.playbackState = .stopped
    syncRemoteCommands()
    releaseSession(notifyOthers: true)
    emitState(trigger: "stop")
  }

  // MARK: - 監視

  private func attachPlayerObservers(generation: Int) {
    let interval = CMTime(seconds: 1, preferredTimescale: 600)
    timeObserver = player?.addPeriodicTimeObserver(forInterval: interval, queue: .main) { [weak self] _ in
      MainActor.assumeIsolated { self?.onTimeTick(generation: generation) }
    }
    rateObserver = player?.observe(\.rate, options: [.new]) { [weak self] _, change in
      guard (change.newValue ?? 0) > 0 else { return }
      Task { @MainActor [weak self] in
        // 止めたつもりなのに AVPlayer が鳴り出した（バッファ補充後の自動再開など）。表示と音をそろえる。
        guard let self, !self.isPlaying else { return }
        playerLog.warning("rate>0 while paused; pausing again")
        self.player?.pause()
        self.player?.rate = 0
        self.applyNowPlayingInfo()
      }
    }
    timeControlObserver = player?.observe(\.timeControlStatus, options: [.new]) { [weak self] p, _ in
      let status = p.timeControlStatus
      Task { @MainActor [weak self] in
        guard let self, generation == self.playbackGeneration else { return }
        self.onTimeControl(status)
      }
    }
  }

  private func attachItemObservers(item: AVPlayerItem, generation: Int) {
    removeItemObservers()
    endObserver = NotificationCenter.default.addObserver(
      forName: .AVPlayerItemDidPlayToEndTime,
      object: item,
      queue: .main
    ) { [weak self] _ in
      MainActor.assumeIsolated { self?.onPlaybackEnded(generation: generation) }
    }
    stalledObserver = NotificationCenter.default.addObserver(
      forName: AVPlayerItem.playbackStalledNotification,
      object: item,
      queue: .main
    ) { [weak self] _ in
      MainActor.assumeIsolated {
        guard let self, generation == self.playbackGeneration else { return }
        self.handlePlaybackStall()
      }
    }
    statusObserver = item.observe(\.status, options: [.new]) { [weak self] item, _ in
      let failed = item.status == .failed
      let message = item.error?.localizedDescription ?? ""
      Task { @MainActor [weak self] in
        guard failed else { return }
        self?.onItemFailed(generation: generation, message: message)
      }
    }
  }

  private func removeItemObservers() {
    if let endObserver { NotificationCenter.default.removeObserver(endObserver) }
    endObserver = nil
    if let stalledObserver { NotificationCenter.default.removeObserver(stalledObserver) }
    stalledObserver = nil
    statusObserver?.invalidate()
    statusObserver = nil
  }

  private func onTimeTick(generation: Int) {
    guard generation == playbackGeneration, isPlaying,
          let player, player.currentItem?.status != .failed else { return }
    // 渡された時刻ではなく、今の実時刻を読む（間に seek が終わっていると古い）。
    let live = player.currentTime().seconds
    guard live.isFinite, live >= 0, acceptsTimeSample(live) else { return }
    currentTime = live
    // バックグラウンドでは Flutter への通知を間引く（画面は見えていない）。
    if !isInBackground || Int(live) % 5 == 0 {
      emitState(trigger: "tick")
    }
  }

  private func onTimeControl(_ status: AVPlayer.TimeControlStatus) {
    switch status {
    case .playing:
      // 実際に音が流れ始めた。読み込み直しの回数と「配信元が遅い」を戻す。
      let hadTrouble = isNetworkStalled || isSourceSlow || isWaitingForConnection
      resetStallTracking()
      isNetworkStalled = false
      refreshWaitingIndicator()
      if !isPlaying {
        player?.pause()
        player?.rate = 0
      }
      applyNowPlayingInfo()
      if hadTrouble { emitState(trigger: "flowing") }
    case .paused:
      if isPlaying {
        // 再生するつもりなのに止まっている（読み込み直しの途中など）。見張りを続ける。
        scheduleWatchdogIfNeeded()
      } else {
        cancelWatchdog()
      }
      refreshWaitingIndicator()
      applyNowPlayingInfo()
    case .waitingToPlayAtSpecifiedRate:
      refreshWaitingIndicator()
      if isPlaying {
        applyNowPlayingInfo()
        scheduleWatchdogIfNeeded()
      }
    @unknown default:
      break
    }
  }

  private func onItemFailed(generation: Int, message: String) {
    guard generation == playbackGeneration else { return }
    playerLog.error("item failed: \(message, privacy: .public)")
    guard isPlaying else {
      // 止まっているときの失敗は、次に再生するとき読み込み直す（resume）。
      return
    }
    if finishIfNearEnd(at: currentTime, reason: "item-failed") { return }
    // 通信が戻るのを待って、同じ位置から読み込み直す。そのあいだ CC には止まっていると書く。
    isNetworkStalled = true
    refreshWaitingIndicator()
    applyNowPlayingInfo()
    emitState(trigger: "failed")
    startNetworkMonitor(resumeAt: currentTime)
  }

  // MARK: - 終わり

  private func isNearEnd(_ position: TimeInterval) -> Bool {
    duration > 0 && duration - position <= Self.nearEndThreshold
  }

  /// いま分かっている一番新しい位置。seek 中でなければ AVPlayer の実時刻も見る。
  private func latestKnownPosition() -> TimeInterval {
    guard !isSeeking, pendingSeekTarget == nil, let player,
          player.currentItem?.status != .failed else { return currentTime }
    let live = player.currentTime().seconds
    return live.isFinite && live >= 0 ? max(currentTime, live) : currentTime
  }

  /// 終わり付近の詰まり・失敗は、読み込み直さずにエピソードの終わりとして1回だけ処理する。
  private func finishIfNearEnd(at position: TimeInterval, reason: String) -> Bool {
    if didReachPlaybackEnd { return true }
    guard isNearEnd(position) else { return false }
    playerLog.info("\(reason, privacy: .public) near end at \(position)s / \(self.duration)s → finish without reload")
    onPlaybackEnded(generation: playbackGeneration)
    return true
  }

  private func onPlaybackEnded(generation: Int) {
    // 同じ再生で終わり処理は1回だけ。遅れて届いた通知や、別エピソードの通知では動かない。
    guard generation == playbackGeneration, !didReachPlaybackEnd, episodeID != nil else { return }
    if isRepeatEnabled {
      record("start", trigger: "repeat")
      startTrackedSeek(to: 0)
      currentTime = 0
      playCurrentItem()
      isPlaying = true
      applyNowPlayingInfo(elapsed: 0)
      emitState(trigger: "repeat")
      return
    }
    playerLog.info("ended \(self.currentURL?.lastPathComponent ?? "", privacy: .public)")
    didReachPlaybackEnd = true
    player?.pause()
    isPlaying = false
    currentTime = 0
    reassertTask?.cancel()
    // 終わったあとの読み込み直し・通信の回復で、末尾をもう一度鳴らさない。
    cancelWatchdog()
    stopNetworkMonitor()
    isNetworkStalled = false
    setWaitingForConnection(false)
    applyNowPlayingInfo(elapsed: 0)
    syncRemoteCommands()
    // 次のエピソードは Flutter が決める。決まるまでアプリを止めさせず、セッションも手放さない
    // （バックグラウンドで続けて鳴らすため）。来なければ少し待って手放す。
    beginWaitingForNext()
    emit("ended")
    emitState(trigger: "ended")
  }

  private func beginWaitingForNext() {
    endWaitingForNext()
    endBackgroundTask = UIApplication.shared.beginBackgroundTask(withName: "osmPod.next") { [weak self] in
      MainActor.assumeIsolated { self?.finishQueue() }
    }
    endWaitTask = Task { @MainActor [weak self] in
      try? await Task.sleep(for: .seconds(10))
      guard !Task.isCancelled else { return }
      self?.finishQueue()
    }
  }

  private func endWaitingForNext() {
    endWaitTask?.cancel()
    endWaitTask = nil
    if endBackgroundTask != .invalid {
      UIApplication.shared.endBackgroundTask(endBackgroundTask)
      endBackgroundTask = .invalid
    }
  }

  private func finishQueue() {
    endWaitingForNext()
    guard !isPlaying else { return }
    releaseSession(notifyOthers: true)
  }

  // MARK: - 再生・停止

  private func playCurrentItem() {
    guard let player else { return }
    player.defaultRate = 1
    player.play()
  }

  private func resume(trigger: String) {
    guard let player, !isPlaying else { return }
    record("resume", trigger: trigger)
    endWaitingForNext()
    activateSession()
    resetStallTracking()
    notice = nil
    if didReachPlaybackEnd {
      // 終わったエピソードをもう一度押したら、最初から。
      didReachPlaybackEnd = false
      startTrackedSeek(to: 0)
      currentTime = 0
    }
    isPlaying = true
    userPlayStartedUptime = ProcessInfo.processInfo.systemUptime
    if player.currentItem?.status == .failed {
      // 失敗した item は回復しない。同じ位置から作り直す。
      reloadStream(resumeAt: currentTime, trigger: "resumeFailedItem")
    } else {
      playCurrentItem()
    }
    applyNowPlayingInfo()
    syncRemoteCommands()
    scheduleReassert()
    emitState(trigger: trigger)
  }

  private func pause(trigger: String) {
    guard let player, isPlaying else { return }
    record("pause", trigger: trigger)
    let pausedAt = player.currentTime().seconds
    isPlaying = false
    wasPlayingAtInterruption = false
    player.pause()
    stopNetworkMonitor()
    isNetworkStalled = false
    cancelWatchdog()
    refreshWaitingIndicator()
    // seek の途中・seek 前の位置のままなら、実時刻で上書きしない。
    if player.currentItem?.status != .failed, pausedAt.isFinite, pausedAt >= 0,
       acceptsTimeSample(pausedAt) {
      currentTime = pausedAt
    }
    publishPaused(notifyOthers: true)
    emitState(trigger: trigger)
  }

  /// ユーザー操作以外で止まった（割り込み・機器の切断）。勝手に再開しない。
  private func pauseWithoutUserAction(trigger: String, notifyOthers: Bool) {
    guard let player, isPlaying else { return }
    if trigger == "audioDeviceDisconnected" { record("pause", trigger: trigger) }
    let pausedAt = player.currentTime().seconds
    player.pause()
    isPlaying = false
    stopNetworkMonitor()
    isNetworkStalled = false
    cancelWatchdog()
    refreshWaitingIndicator()
    if pausedAt.isFinite, pausedAt >= 0, acceptsTimeSample(pausedAt) { currentTime = pausedAt }
    publishPaused(notifyOthers: notifyOthers)
    emitState(trigger: trigger)
  }

  private func publishPaused(notifyOthers: Bool) {
    applyNowPlayingInfo()
    syncRemoteCommands()
    scheduleReassert()
    releaseSession(notifyOthers: notifyOthers)
  }

  // MARK: - 読み込みの詰まり（Swift 版の見張りと読み込み直し）

  private func resetStallTracking() {
    stallRetryCount = 0
    slowWaitStartedUptime = nil
    isSourceSlow = false
    cancelWatchdog()
  }

  /// 「接続待ち」の表示を今の状態に合わせる。止めた・鳴り始めたらすぐ消す。
  private func refreshWaitingIndicator() {
    guard isPlaying else { return setWaitingForConnection(false) }
    if isNetworkStalled { return setWaitingForConnection(true) }
    guard player?.timeControlStatus == .waitingToPlayAtSpecifiedRate else {
      return setWaitingForConnection(false)
    }
    guard !isWaitingForConnection, waitingIndicatorTask == nil else { return }
    // 再生開始や seek 直後の短い読み込みでちらつかないよう、3秒続いたら出す。
    waitingIndicatorTask = Task { @MainActor [weak self] in
      try? await Task.sleep(for: .seconds(3))
      guard let self, !Task.isCancelled else { return }
      self.waitingIndicatorTask = nil
      if self.isPlaying, self.player?.timeControlStatus == .waitingToPlayAtSpecifiedRate {
        self.setWaitingForConnection(true)
      }
    }
  }

  private func setWaitingForConnection(_ value: Bool) {
    if !value {
      waitingIndicatorTask?.cancel()
      waitingIndicatorTask = nil
    }
    guard isWaitingForConnection != value else { return }
    isWaitingForConnection = value
    emitState(trigger: value ? "waiting" : "waitingCleared")
  }

  /// 音が出ないままの待ちを見張る。既に見張っていれば延長しない。
  private func scheduleWatchdogIfNeeded(timeout: TimeInterval? = nil) {
    guard watchdogTask == nil else { return }
    let index = min(stallRetryCount, Self.stallRetryTimeouts.count - 1)
    let wait = timeout ?? Self.stallRetryTimeouts[index]
    watchdogTask = Task { @MainActor [weak self] in
      try? await Task.sleep(for: .seconds(wait))
      guard let self, !Task.isCancelled else { return }
      self.watchdogTask = nil
      guard self.isPlaying, self.player?.timeControlStatus != .playing else { return }
      self.handleWaitingTimeout(after: wait)
    }
  }

  private func cancelWatchdog() {
    watchdogTask?.cancel()
    watchdogTask = nil
  }

  /// 音が出ないまま [wait] 秒たった。配信元が遅いだけなら待ち続け、そうでなければ間隔を延ばして読み込み直す。
  /// どちらも限度を超えたら止めて知らせる。
  private func handleWaitingTimeout(after wait: TimeInterval) {
    if finishIfNearEnd(at: latestKnownPosition(), reason: "waiting-stall") { return }
    isNetworkStalled = true
    refreshWaitingIndicator()
    applyNowPlayingInfo()

    if let rates = measuredTransferRates(), rates.observed < rates.required * 0.8 {
      let now = ProcessInfo.processInfo.systemUptime
      if !isSourceSlow {
        isSourceSlow = true
        emitState(trigger: "sourceSlow")
      }
      let startedAt = slowWaitStartedUptime ?? (now - wait)
      slowWaitStartedUptime = startedAt
      if now - startedAt >= Self.slowSourceGiveUpAfter {
        giveUp(notice: "sourceTooSlow")
        return
      }
      scheduleWatchdogIfNeeded(timeout: Self.slowSourceRecheckInterval)
      return
    }

    guard stallRetryCount < Self.maxStallRetries else {
      giveUp(notice: "stalledGaveUp")
      return
    }
    stallRetryCount += 1
    playerLog.warning("waiting-stall: no audio for \(wait)s — reload \(self.stallRetryCount)/\(Self.maxStallRetries)")
    handlePlaybackStall()
  }

  /// 配信元からの転送の速さと、再生に必要な速さ（bit/s）。何も届いていない・まだ測れないなら nil。
  private func measuredTransferRates() -> (observed: Double, required: Double)? {
    guard let events = player?.currentItem?.accessLog()?.events, let last = events.last else { return nil }
    let bytes = events.reduce(Int64(0)) { $0 + max($1.numberOfBytesTransferred, 0) }
    guard bytes > 0 else { return nil }
    let required = requiredBitrate ?? Self.fallbackRequiredBitrate
    if last.observedBitrate.isFinite, last.observedBitrate > 0 {
      return (last.observedBitrate, required)
    }
    let elapsed = ProcessInfo.processInfo.systemUptime - currentItemStartedUptime
    guard elapsed >= 5 else { return nil }
    return (Double(bytes) * 8 / elapsed, required)
  }

  private func giveUp(notice: String) {
    playerLog.warning("giving up stalled playback: \(notice, privacy: .public)")
    cancelWatchdog()
    pause(trigger: "stall-give-up")
    self.notice = notice
    emitState(trigger: "notice")
  }

  private func handlePlaybackStall() {
    guard isPlaying else { return }
    if finishIfNearEnd(at: latestKnownPosition(), reason: "stall") { return }
    // 配信元が遅いだけなら、読み込み直すと読み込み済みの分を捨てるだけ。
    if isSourceSlow {
      scheduleWatchdogIfNeeded(timeout: Self.slowSourceRecheckInterval)
      return
    }
    let now = ProcessInfo.processInfo.systemUptime
    let sinceLast = now - lastStalledReloadUptime
    guard sinceLast > 10 else {
      scheduleWatchdogIfNeeded(timeout: max(10 - sinceLast, 1))
      return
    }
    lastStalledReloadUptime = now
    reloadStream(resumeAt: latestKnownPosition(), trigger: "stall")
  }

  /// 今の位置から item を作り直す（同じ player のまま）。終わり処理のあとはしない。
  private func reloadStream(resumeAt: TimeInterval, trigger: String) {
    guard !didReachPlaybackEnd, let player, let url = currentURL else { return }
    recordPositionChange("reload", trigger: trigger, to: resumeAt)
    playerLog.info("reload (\(trigger, privacy: .public)) at \(resumeAt)s")
    let generation = playbackGeneration
    let item = makeItem(url: url)
    player.replaceCurrentItem(with: item)
    attachItemObservers(item: item, generation: generation)
    // 読み込み直しても「待ち」のままだと KVO が来ないので、ここで見張りを掛け直す。
    if isPlaying {
      cancelWatchdog()
      scheduleWatchdogIfNeeded()
    }
    currentTime = resumeAt
    startTrackedSeek(to: resumeAt) { [weak self] in
      guard let self, self.playbackGeneration == generation, self.isPlaying else { return }
      self.activateSession()
      self.playCurrentItem()
      self.applyNowPlayingInfo(elapsed: resumeAt)
    }
  }

  /// 失敗した item は、通信が戻ったら同じ位置から読み込み直す。
  private func startNetworkMonitor(resumeAt: TimeInterval) {
    stopNetworkMonitor()
    let monitor = NWPathMonitor()
    networkMonitor = monitor
    monitor.pathUpdateHandler = { [weak self] path in
      guard path.status == .satisfied else { return }
      Task { @MainActor [weak self] in
        guard let self, self.networkMonitor === monitor else { return }
        self.stopNetworkMonitor()
        guard self.isPlaying, self.player?.currentItem?.status == .failed else { return }
        let now = ProcessInfo.processInfo.systemUptime
        guard now - self.lastNetworkRecoveryUptime >= 5 else { return }
        self.lastNetworkRecoveryUptime = now
        if self.finishIfNearEnd(at: resumeAt, reason: "network-recovery") { return }
        self.reloadStream(resumeAt: resumeAt, trigger: "networkRecovery")
      }
    }
    monitor.start(queue: .global(qos: .utility))
  }

  private func stopNetworkMonitor() {
    networkMonitor?.cancel()
    networkMonitor = nil
  }

  // MARK: - 開発者モードの記録

  /// 再生の開始・停止・位置の移動のきっかけを残す（Swift `recordPlaybackTrigger`）。状態を変える前に呼ぶ。
  private func record(_ event: String, trigger: String, extra: String = "") {
    guard PlaybackRecord.isEnabled else { return }
    PlaybackRecord.append(PlaybackRecord.line(
      event: event,
      trigger: trigger,
      wasPlaying: isPlaying,
      episodeID: episodeID,
      position: currentTime,
      lastInterruption: lastInterruption,
      extra: extra
    ))
  }

  /// 位置が動いた理由を残す。移動前は AVPlayer の実時刻を使う（Swift `recordPositionChange`）。
  private func recordPositionChange(_ event: String, trigger: String, to target: TimeInterval) {
    guard PlaybackRecord.isEnabled else { return }
    var from = currentTime
    if !isSeeking, let player, player.currentItem?.status == .readyToPlay, !isInBackground {
      let live = player.currentTime().seconds
      if live.isFinite, live >= 0 { from = live }
    }
    record(event, trigger: trigger, extra: String(format: "from=%.1f to=%.1f delta=%+.1f", from, target, target - from))
  }

  // MARK: - シェイク

  /// シェイクで設定の秒数だけ戻る（Swift `seekBackward(by: shakeRewindSeconds, trigger: "shake")`）。
  /// 一時停止中でも戻す。文字を入力している間は戻さない（入力の取り消しなどと取り違えないように）。
  /// 設定でオフのとき（Flutter 版の `shakeRewindEnabled`）と、再生を始めた直後は戻さない。
  func shakeRewind() {
    guard episodeID != nil, !didReachPlaybackEnd, !Self.isTextInputActive() else { return }
    guard UserDefaults.standard.object(forKey: "shakeRewindEnabled") as? Bool ?? true else { return }
    if isPlaying, let started = userPlayStartedUptime {
      let since = ProcessInfo.processInfo.systemUptime - started
      if since < Self.shakeGraceAfterPlay {
        record("shakeIgnored", trigger: "shake", extra: String(format: "sincePlayStarted=%.1fs", since))
        return
      }
    }
    let stored = UserDefaults.standard.object(forKey: "shakeRewindSeconds") as? Double
    let seconds = min(max(stored ?? 15, 5), 180)
    skip(by: -seconds, trigger: "shake")
  }

  /// 文字の入力欄に入力の焦点があるか。いまの first responder がキーボード入力を受けるかで見る。
  private static func isTextInputActive() -> Bool {
    FirstResponderProbe.current = nil
    UIApplication.shared.sendAction(
      #selector(UIResponder.osm_captureFirstResponder), to: nil, from: nil, for: nil)
    defer { FirstResponderProbe.current = nil }
    return FirstResponderProbe.current is UIKeyInput
  }

  // MARK: - シーク

  private func skip(by seconds: TimeInterval, trigger: String) {
    // 基準は表示中の時刻（連打したら前の目標から積み上がる）。
    let raw = currentTime + seconds
    let target = duration > 0 ? min(max(raw, 0), duration) : max(raw, 0)
    seek(to: target, trigger: trigger)
  }

  private func seek(to seconds: TimeInterval, trigger: String) {
    let target = duration > 0 ? min(max(seconds, 0), duration) : max(seconds, 0)
    recordPositionChange("seek", trigger: trigger, to: target)
    currentTime = target
    if player != nil {
      startTrackedSeek(to: target)
    }
    applyNowPlayingInfo(elapsed: target)
    emitState(trigger: "seek")
  }

  /// AVPlayer を seek し、完了まで（＋実時刻が目標付近になるまで）周期サンプルでの上書きを止める。
  private func startTrackedSeek(to seconds: TimeInterval, onLatestFinished: (@MainActor () -> Void)? = nil) {
    guard let player else { return }
    seekGeneration += 1
    let generation = seekGeneration
    isSeeking = true
    pendingSeekTarget = seconds
    let time = CMTime(seconds: seconds, preferredTimescale: 600)
    player.seek(to: time, toleranceBefore: .zero, toleranceAfter: .zero) { [weak self] finished in
      Task { @MainActor [weak self] in
        guard let self, self.seekGeneration == generation else { return }
        self.isSeeking = false
        self.seekCompletedUptime = ProcessInfo.processInfo.systemUptime
        // 中断された seek は目標に着かない。目標待ちを残すと時刻が止まる。
        if !finished { self.pendingSeekTarget = nil }
        onLatestFinished?()
      }
    }
  }

  /// 周期サンプルを時刻として採用してよいか。seek 中や、seek 前の位置のままのサンプルは捨てる。
  private func acceptsTimeSample(_ seconds: TimeInterval) -> Bool {
    guard !isSeeking else { return false }
    guard let target = pendingSeekTarget else { return true }
    if abs(seconds - target) <= Self.seekArrivalTolerance
      || ProcessInfo.processInfo.systemUptime - seekCompletedUptime >= Self.seekArrivalTimeout {
      pendingSeekTarget = nil
      return true
    }
    return false
  }

  // MARK: - オーディオセッション

  private func activateSession() {
    let session = AVAudioSession.sharedInstance()
    do {
      try session.setActive(true, options: [])
      sessionIsActive = true
    } catch {
      try? session.setCategory(.playback, mode: .default, options: [])
      sessionIsActive = (try? session.setActive(true, options: [])) != nil
      if !sessionIsActive {
        playerLog.error("setActive failed: \(error.localizedDescription, privacy: .public)")
      }
    }
  }

  private func releaseSession(notifyOthers: Bool) {
    guard sessionIsActive else { return }
    let options: AVAudioSession.SetActiveOptions = notifyOthers ? .notifyOthersOnDeactivation : []
    do {
      try AVAudioSession.sharedInstance().setActive(false, options: options)
      sessionIsActive = false
    } catch {
      playerLog.error("setActive(false) failed: \(error.localizedDescription, privacy: .public)")
    }
  }

  private func observeSession() {
    let center = NotificationCenter.default
    let session = AVAudioSession.sharedInstance()
    center.addObserver(forName: AVAudioSession.interruptionNotification, object: session, queue: .main) { [weak self] note in
      let type = (note.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt)
        .flatMap(AVAudioSession.InterruptionType.init(rawValue:))
      MainActor.assumeIsolated { self?.applyInterruption(type) }
    }
    center.addObserver(forName: AVAudioSession.routeChangeNotification, object: session, queue: .main) { [weak self] note in
      let reason = (note.userInfo?[AVAudioSessionRouteChangeReasonKey] as? UInt)
        .flatMap(AVAudioSession.RouteChangeReason.init(rawValue:))
      MainActor.assumeIsolated {
        // イヤホン・Bluetooth が外れたら止める。新しい機器がつながっても再開しない。
        guard reason == .oldDeviceUnavailable else { return }
        self?.pauseWithoutUserAction(trigger: "audioDeviceDisconnected", notifyOthers: true)
      }
    }
  }

  private func applyInterruption(_ type: AVAudioSession.InterruptionType?) {
    switch type {
    case .began:
      record("interruptionBegan", trigger: "system")
      lastInterruption = (summary: "began wasPlaying=\(isPlaying)", date: .now)
      wasPlayingAtInterruption = isPlaying && player != nil
      // 通話・Siri の最中は、他アプリへ再開を促さない。
      pauseWithoutUserAction(trigger: "interruptionBegan", notifyOthers: false)
    case .ended:
      record("interruptionEnded", trigger: "system", extra: "wasPlayingAtInterruption=\(wasPlayingAtInterruption)")
      lastInterruption = (summary: "ended", date: .now)
      // 割り込みが終わっても勝手に再開しない（shouldResume でも同じ）。
      // システムが再生中へ戻すことがあるので、止まっていることを書き直す。
      if wasPlayingAtInterruption {
        publishPaused(notifyOthers: true)
      }
      wasPlayingAtInterruption = false
    default:
      break
    }
  }

  private func observeLifecycle() {
    let center = NotificationCenter.default
    center.addObserver(forName: UIApplication.didEnterBackgroundNotification, object: nil, queue: .main) { [weak self] _ in
      MainActor.assumeIsolated {
        guard let self else { return }
        self.isInBackground = true
        // 止まっているのにセッションが残っていると、CC が ⏸ のままになる（次を待っているときは除く）。
        if !self.isPlaying, self.episodeID != nil, self.endWaitTask == nil {
          self.applyNowPlayingInfo()
          self.releaseSession(notifyOthers: false)
        }
      }
    }
    center.addObserver(forName: UIApplication.willEnterForegroundNotification, object: nil, queue: .main) { [weak self] _ in
      MainActor.assumeIsolated {
        guard let self else { return }
        self.isInBackground = false
        // バックグラウンド中に間引いた時刻を、実時刻で取り直す（seek 直後なら捨てる）。
        if let player = self.player, player.currentItem?.status != .failed {
          let live = player.currentTime().seconds
          if live.isFinite, live >= 0, self.acceptsTimeSample(live) { self.currentTime = live }
        }
        self.applyNowPlayingInfo()
        self.emitState(trigger: "foreground")
      }
    }
  }

  // MARK: - Now Playing

  /// プレイヤーが変わるたびセッションごと作り直す（players の入れ替えは OS 側とずれて落ちることがある）。
  private func attachNowPlayingSession(to player: AVPlayer) {
    let session = MPNowPlayingSession(players: [player])
    // 手動で書く（rate / playbackState を isPlaying に合わせるため）。
    session.automaticallyPublishesNowPlayingInfo = false
    nowPlayingSession = session
    setupRemoteCommands()
    session.becomeActiveIfPossible { [weak self] isActive in
      Task { @MainActor [weak self] in
        guard isActive else { return }
        self?.applyNowPlayingInfo()
      }
    }
  }

  private func setupRemoteCommands() {
    let center = commandCenter
    center.togglePlayPauseCommand.isEnabled = false
    center.playCommand.addTarget { [weak self] _ in
      Self.onMain { self?.remotePlay() }
    }
    center.pauseCommand.addTarget { [weak self] _ in
      Self.onMain { self?.remotePause() }
    }
    center.skipForwardCommand.preferredIntervals = [15]
    center.skipForwardCommand.addTarget { [weak self] _ in
      Self.onMain { self?.skip(by: 15, trigger: "remote") }
    }
    center.skipBackwardCommand.preferredIntervals = [15]
    center.skipBackwardCommand.addTarget { [weak self] _ in
      Self.onMain { self?.skip(by: -15, trigger: "remote") }
    }
    center.changePlaybackPositionCommand.addTarget { [weak self] event in
      guard let event = event as? MPChangePlaybackPositionCommandEvent else { return .commandFailed }
      let position = event.positionTime
      return Self.onMain { self?.seek(to: position, trigger: "remote") }
    }
    syncRemoteCommands()
  }

  private func remotePlay() {
    resume(trigger: "remote")
  }

  private func remotePause() {
    if isPlaying {
      pause(trigger: "remote")
    } else {
      // 割り込みがすでに止めていたときなど。手動停止として扱い、CC の ⏸ を下ろす。
      wasPlayingAtInterruption = false
      publishPaused(notifyOthers: true)
    }
  }

  /// 確認用: アプリの正・AVPlayer の実値・ロック画面へ書いた値を一度に読む。
  private func debugSnapshot() -> [String: Any] {
    let info = infoCenter.nowPlayingInfo
    let live = player?.currentTime().seconds ?? -1
    let state: String = switch infoCenter.playbackState {
    case .playing: "playing"
    case .paused: "paused"
    case .stopped: "stopped"
    default: "other"
    }
    return [
      "id": episodeID as Any,
      "isPlaying": isPlaying,
      "position": currentTime,
      "duration": duration,
      "avTime": live.isFinite ? live : -1,
      "avRate": Double(player?.rate ?? -1),
      "npRate": (info?[MPNowPlayingInfoPropertyPlaybackRate] as? NSNumber)?.doubleValue ?? -1,
      "npElapsed": (info?[MPNowPlayingInfoPropertyElapsedPlaybackTime] as? NSNumber)?.doubleValue ?? -1,
      "npTitle": info?[MPMediaItemPropertyTitle] as? String ?? "",
      "npState": state,
      "sessionActive": sessionIsActive,
      "background": isInBackground,
      "repeat": isRepeatEnabled,
    ]
  }

  private nonisolated static func onMain(_ action: @MainActor () -> Void) -> MPRemoteCommandHandlerStatus {
    if Thread.isMainThread {
      MainActor.assumeIsolated(action)
    } else {
      DispatchQueue.main.sync { MainActor.assumeIsolated(action) }
    }
    return .success
  }

  /// play / pause は止まっていても有効（無効にすると ▶︎ が薄くなる）。
  private func syncRemoteCommands() {
    let center = commandCenter
    let active = episodeID != nil && !didReachPlaybackEnd
    center.playCommand.isEnabled = active
    center.pauseCommand.isEnabled = active
    center.skipForwardCommand.isEnabled = active
    center.skipBackwardCommand.isEnabled = active
    center.changePlaybackPositionCommand.isEnabled = active
  }

  /// 実際には無音（通信待ち・終わり）なら 0。
  private var publishedRate: Double {
    (isPlaying && !didReachPlaybackEnd && !isNetworkStalled) ? 1 : 0
  }

  /// CC / ロック画面へ isPlaying を書く。
  private func applyNowPlayingInfo(elapsed: TimeInterval? = nil) {
    guard episodeID != nil else { return }
    let rate = publishedRate
    // DefaultPlaybackRate や AVPlayer.defaultRate が 1 のままだと、CC は再生中とみなして ⏸ に戻す。
    player?.defaultRate = rate > 0 ? 1 : 0
    var info: [String: Any] = [
      MPMediaItemPropertyTitle: title.isEmpty ? "—" : title,
      MPMediaItemPropertyArtist: artist.isEmpty ? "osmPod" : artist,
      MPNowPlayingInfoPropertyMediaType: NSNumber(value: MPNowPlayingInfoMediaType.audio.rawValue),
      MPNowPlayingInfoPropertyElapsedPlaybackTime: NSNumber(value: elapsed ?? liveElapsed()),
      MPNowPlayingInfoPropertyPlaybackRate: NSNumber(value: rate),
      MPNowPlayingInfoPropertyDefaultPlaybackRate: NSNumber(value: rate > 0 ? 1.0 : 0.0),
    ]
    if duration > 0 { info[MPMediaItemPropertyPlaybackDuration] = duration }
    info[MPMediaItemPropertyArtwork] = makeArtwork(artworkImage ?? Self.fallbackArtwork)
    let state: MPNowPlayingPlaybackState = rate > 0 ? .playing : .paused
    infoCenter.nowPlayingInfo = info
    infoCenter.playbackState = state
    suppressStaleDefaultCenter(rate: rate)
    // nowPlayingInfo の代入が playbackState を非同期で戻すことがあるので、次のターンで書き直す。
    Task { @MainActor [weak self] in
      guard let self, self.publishedRate == rate else { return }
      self.infoCenter.playbackState = state
    }
  }

  /// セッション経由で書くあいだ、`.default()` に残ったレートで CC が戻らないよう同じ状態を重ねる。
  private func suppressStaleDefaultCenter(rate: Double) {
    guard nowPlayingSession != nil else { return }
    let shared = MPNowPlayingInfoCenter.default()
    guard shared !== infoCenter else { return }
    if var info = shared.nowPlayingInfo {
      info[MPNowPlayingInfoPropertyPlaybackRate] = NSNumber(value: rate)
      info[MPNowPlayingInfoPropertyDefaultPlaybackRate] = NSNumber(value: rate > 0 ? 1.0 : 0.0)
      shared.nowPlayingInfo = info
    }
    shared.playbackState = rate > 0 ? .playing : .paused
  }

  private func liveElapsed() -> TimeInterval {
    // seek の途中は、目標（表示中の時刻）を書く。
    guard !isSeeking, pendingSeekTarget == nil, let player,
          player.currentItem?.status == .readyToPlay else { return currentTime }
    let live = player.currentTime().seconds
    return live.isFinite && live >= 0 ? live : currentTime
  }

  /// AVPlayer の自動更新が rate を上書きすることがあるので、何度か書き直す。
  /// 再生側では一度 0→1 の変化を作り、CC の再生ボタンを確実に描き直させる。
  private func scheduleReassert() {
    reassertTask?.cancel()
    let expected = isPlaying
    reassertTask = Task { @MainActor [weak self] in
      guard let self else { return }
      if expected {
        var info = self.infoCenter.nowPlayingInfo ?? [:]
        info[MPNowPlayingInfoPropertyPlaybackRate] = NSNumber(value: 0.0)
        self.infoCenter.nowPlayingInfo = info
        try? await Task.sleep(for: .milliseconds(30))
        // 途中で取り消されても、再生中なら rate=0 のまま残さない。
        self.applyNowPlayingInfo()
      }
      for ms in [80, 200, 400, 800] {
        try? await Task.sleep(for: .milliseconds(ms))
        guard !Task.isCancelled, self.isPlaying == expected else { return }
        if !expected, (self.player?.rate ?? 0) > 0 {
          self.player?.pause()
          self.player?.rate = 0
        }
        self.applyNowPlayingInfo()
      }
      self.syncRemoteCommands()
    }
  }

  private func loadArtwork() {
    artworkTask?.cancel()
    guard let url = artworkURL else { return }
    artworkTask = Task { @MainActor [weak self] in
      guard let (data, _) = try? await URLSession.shared.data(from: url),
            !Task.isCancelled,
            let image = UIImage(data: data),
            let self, self.artworkURL == url else { return }
      self.artworkImage = image
      self.applyNowPlayingInfo()
    }
  }

  private static let fallbackArtwork: UIImage = {
    let size = CGSize(width: 600, height: 600)
    return UIGraphicsImageRenderer(size: size).image { context in
      UIColor(red: 0.24, green: 0.35, blue: 0.58, alpha: 1).setFill()
      context.fill(CGRect(origin: .zero, size: size))
      let config = UIImage.SymbolConfiguration(pointSize: 200, weight: .regular)
      UIImage(systemName: "waveform", withConfiguration: config)?
        .withTintColor(.white, renderingMode: .alwaysOriginal)
        .draw(in: CGRect(x: 150, y: 150, width: 300, height: 300))
    }
  }()

  // MARK: - URL

  /// `file://` と http(s) だけ。http はそのまま（ATS の扱いは Swift 版と同じ）。
  static func playableURL(_ raw: String) -> URL? {
    guard let url = URL(string: raw.trimmingCharacters(in: .whitespacesAndNewlines)),
          let scheme = url.scheme?.lowercased(),
          ["file", "http", "https"].contains(scheme) else { return nil }
    return url
  }

  /// アートワークは https に寄せる（Swift 版 `resolvedArtworkURL` と同じ）。
  static func httpsURL(_ raw: String) -> URL? {
    let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !trimmed.isEmpty, var components = URLComponents(string: trimmed) else { return nil }
    if components.scheme?.lowercased() == "http" { components.scheme = "https" }
    guard components.scheme?.lowercased() == "https" else { return nil }
    return components.url
  }
}

/// `MPMediaItemArtwork` のハンドラは別キューで呼ばれる。actor 隔離の付かない場所で作る。
private func makeArtwork(_ image: UIImage) -> MPMediaItemArtwork {
  MPMediaItemArtwork(boundsSize: CGSize(width: 600, height: 600)) { @Sendable _ in image }
}

/// first responder を見つけるための小さな仕掛け（宛先なしの action は first responder に届く）。
enum FirstResponderProbe {
  nonisolated(unsafe) static weak var current: UIResponder?
}

extension UIResponder {
  @objc func osm_captureFirstResponder() {
    FirstResponderProbe.current = self
  }
}
