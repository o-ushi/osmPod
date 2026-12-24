import AVFoundation
import AudioToolbox
import Flutter
import OSLog
import UIKit
import UniformTypeIdentifiers

/// 設定・データ管理で使う iOS の機能（チャンネル `osm_pod/app_services`）。
/// - `appVersion`: 版と build
/// - `shareFile`: ファイルを共有シートで渡す（閉じたらファイルを消す）
/// - `pickJSON`: JSON を1つ選んで中身を返す
/// - `exportDebugLog`: 開発者モードのログを書き出してパスを返す（Swift `DebugLogExporter`）
/// - `playClick`: 操作音（Swift `HapticManager.playSound`）
/// - `resetFiles`: 購入時の状態へ戻すとき、端末内のファイルと一時データを消す
/// - `readSwiftLibrary`: Swift 版（1.86 まで）の端末内のライブラリを JSON で返す。無ければ nil
/// - `isDeveloperBuild`: 開発用の署名で入れたアプリか（osmStroll と同じ見分け方）
final class AppServicesChannel: NSObject, UIDocumentPickerDelegate {
  static let shared = AppServicesChannel()

  private var pendingPick: FlutterResult?
  private let click = ClickSound()

  static func register(with messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(name: "osm_pod/app_services", binaryMessenger: messenger)
    channel.setMethodCallHandler { call, result in
      MainActor.assumeIsolated { shared.handle(call, result: result) }
    }
  }

  @MainActor
  private func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    let args = call.arguments as? [String: Any] ?? [:]
    switch call.method {
    case "appVersion":
      let info = Bundle.main.infoDictionary ?? [:]
      result([
        "version": info["CFBundleShortVersionString"] as? String ?? "",
        "build": info["CFBundleVersion"] as? String ?? "",
      ])
    case "shareFile":
      guard let path = args["path"] as? String else { return result(false) }
      shareFile(URL(fileURLWithPath: path), result: result)
    case "pickJSON":
      pickJSON(result: result)
    case "exportDebugLog":
      do {
        result(try DebugLogExporter.export(hoursBack: (args["hoursBack"] as? NSNumber)?.doubleValue ?? 6).path)
      } catch {
        result(FlutterError(code: "export_failed", message: error.localizedDescription, details: nil))
      }
    case "playClick":
      click.play(volume: (args["volume"] as? NSNumber)?.doubleValue ?? 0.5,
                 isPlaybackActive: PlayerEngine.shared.isPlaying)
      result(nil)
    case "resetFiles":
      resetFiles()
      result(nil)
    case "isDeveloperBuild":
      result(Self.isDeveloperBuild)
    case "readSwiftLibrary":
      DispatchQueue.global(qos: .userInitiated).async {
        let reply: Any?
        do {
          reply = try SwiftLibraryMigration.readLibrary()
        } catch {
          reply = FlutterError(
            code: "swiftLibrary", message: String(describing: error), details: nil)
        }
        DispatchQueue.main.async { result(reply) }
      }
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  /// 開発用の署名（Xcode から入れた版・Ad Hoc）には provisioning profile が入る。
  /// App Store と TestFlight から入れたものでは外れる。シミュレータは常に開発用。
  private static var isDeveloperBuild: Bool {
    #if targetEnvironment(simulator)
      return true
    #else
      return Bundle.main.url(forResource: "embedded", withExtension: "mobileprovision") != nil
    #endif
  }

  // MARK: - 共有

  @MainActor
  private func shareFile(_ url: URL, result: @escaping FlutterResult) {
    guard let top = LocalFilesChannel.topViewController() else { return result(false) }
    let controller = UIActivityViewController(activityItems: [url], applicationActivities: nil)
    controller.completionWithItemsHandler = { _, completed, _, _ in
      try? FileManager.default.removeItem(at: url)
      result(completed)
    }
    // iPad は吹き出しで出す。画面の中央下から。
    if let popover = controller.popoverPresentationController {
      popover.sourceView = top.view
      popover.sourceRect = CGRect(x: top.view.bounds.midX, y: top.view.bounds.maxY - 80, width: 1, height: 1)
      popover.permittedArrowDirections = []
    }
    top.present(controller, animated: true)
  }

  // MARK: - JSON を選ぶ

  @MainActor
  private func pickJSON(result: @escaping FlutterResult) {
    guard pendingPick == nil, let top = LocalFilesChannel.topViewController() else { return result(nil) }
    let picker = UIDocumentPickerViewController(forOpeningContentTypes: [.json], asCopy: true)
    picker.allowsMultipleSelection = false
    picker.delegate = self
    pendingPick = result
    top.present(picker, animated: true)
  }

  func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController) {
    pendingPick?(nil)
    pendingPick = nil
  }

  func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
    guard let url = urls.first else {
      pendingPick?(nil)
      pendingPick = nil
      return
    }
    let accessed = url.startAccessingSecurityScopedResource()
    defer { if accessed { url.stopAccessingSecurityScopedResource() } }
    do {
      let text = try String(contentsOf: url, encoding: .utf8)
      pendingPick?(text)
    } catch {
      pendingPick?(FlutterError(code: "read_failed", message: error.localizedDescription, details: nil))
    }
    pendingPick = nil
  }

  // MARK: - 購入時の状態へ

  /// Swift `deleteLocalFilesAndCaches` + `LocalFolderBookmarkStore.deleteAll` + `ShareImportStorage.clearPendingData`。
  @MainActor
  private func resetFiles() {
    let fm = FileManager.default
    let support = fm.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
    for name in ["EpisodeDownloads", "LocalFileImports", "FolderBookmarks"] {
      try? fm.removeItem(at: support.appendingPathComponent(name, isDirectory: true))
    }
    // Swift 版（1.86 まで）のライブラリ。引き継ぎのあとも残してあるので、ここで消す。
    for name in ["default.store", "default.store-shm", "default.store-wal"] {
      try? fm.removeItem(at: support.appendingPathComponent(name))
    }
    let temp = fm.temporaryDirectory
    if let entries = try? fm.contentsOfDirectory(at: temp, includingPropertiesForKeys: nil) {
      for url in entries where url.lastPathComponent.lowercased().hasPrefix("osmpod-") {
        try? fm.removeItem(at: url)
      }
    }
    if let name = Bundle.main.object(forInfoDictionaryKey: "OsmSharePasteboard") as? String, !name.isEmpty {
      UIPasteboard(name: UIPasteboard.Name(name), create: false)?.items = []
    }
    UserDefaults.standard.removeObject(forKey: PlaybackRecord.key)
  }
}

/// 開発者モードのログを書き出す（Swift `DebugLogExporter`）。
@MainActor
enum DebugLogExporter {
  private static let subsystem = "com.osamushikubo.osmPod.flutter"

  static func export(hoursBack: Double) throws -> URL {
    let store = try OSLogStore(scope: .currentProcessIdentifier)
    let position = store.position(date: Date().addingTimeInterval(-hoursBack * 3600))
    var lines: [String] = []
    for entry in try store.getEntries(at: position) {
      guard let log = entry as? OSLogEntryLog, log.subsystem == subsystem else { continue }
      lines.append("[\(PlaybackRecord.dateFormatter.string(from: log.date))] [\(log.category)] \(log.composedMessage)")
    }
    let body = lines.isEmpty
      ? "直近\(Int(hoursBack))時間以内のログが見つかりませんでした。（アプリが再起動されているとログストアが切り替わっている場合があります）"
      : lines.joined(separator: "\n")
    let triggers = PlaybackRecord.entries
    let text = [
      header(hoursBack: hoursBack),
      "=== 再生の開始・停止・位置の移動のきっかけ（直近\(triggers.count)件、アプリ再起動後も残る）===\n"
        + (triggers.isEmpty ? "記録なし" : triggers.joined(separator: "\n")),
      "=== 詳細ログ ===\n" + body,
    ].joined(separator: "\n\n")
    let url = FileManager.default.temporaryDirectory
      .appendingPathComponent("osmPod-debug-log-\(Int(Date().timeIntervalSince1970)).txt")
    try text.write(to: url, atomically: true, encoding: .utf8)
    return url
  }

  private static func header(hoursBack: Double) -> String {
    let info = Bundle.main.infoDictionary ?? [:]
    let onAt = (UserDefaults.standard.object(forKey: "developerModeEnabledAt") as? Double)
      .map { PlaybackRecord.dateFormatter.string(from: Date(timeIntervalSince1970: $0)) } ?? "unknown"
    return [
      "osmPod debug log export",
      "appVersion=\(info["CFBundleShortVersionString"] as? String ?? "?") (\(info["CFBundleVersion"] as? String ?? "?"))",
      "os=iOS \(UIDevice.current.systemVersion)",
      "developerModeEnabledAt=\(onAt)",
      "rangeHoursBack=\(Int(hoursBack))",
      "exportedAt=\(PlaybackRecord.dateFormatter.string(from: .now))",
    ].joined(separator: "\n")
  }
}

/// 操作音（Swift `HapticManager` の音のほう）。1200Hz・20ms の短い音。
/// 再生中は AVAudioEngine を起こさずシステム音にする（AVPlayer のセッションと競合してノイズになる）。
@MainActor
final class ClickSound {
  private let engine = AVAudioEngine()
  private let node = AVAudioPlayerNode()
  private var buffer: AVAudioPCMBuffer?
  private var isSetUp = false
  private let systemClick: SystemSoundID = 1104

  func play(volume: Double, isPlaybackActive: Bool) {
    guard volume > 0 else { return }
    if isPlaybackActive { return AudioServicesPlaySystemSound(systemClick) }
    setUpIfNeeded()
    if !engine.isRunning {
      do { try engine.start() } catch { return AudioServicesPlaySystemSound(systemClick) }
    }
    guard let buffer else { return AudioServicesPlaySystemSound(systemClick) }
    node.volume = Float(volume)
    node.stop()
    node.scheduleBuffer(buffer, at: nil, options: [], completionHandler: nil)
    node.play()
  }

  private func setUpIfNeeded() {
    guard !isSetUp else { return }
    isSetUp = true
    engine.attach(node)
    let format = engine.mainMixerNode.outputFormat(forBus: 0)
    engine.connect(node, to: engine.mainMixerNode, format: format)
    let frames = AVAudioFrameCount(format.sampleRate * 0.02)
    guard let b = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frames),
          let data = b.floatChannelData else { return }
    b.frameLength = frames
    for channel in 0..<Int(format.channelCount) {
      for i in 0..<Int(frames) {
        let progress = Double(i) / Double(frames)
        data[channel][i] = Float(sin(2 * .pi * 1200 * Double(i) / format.sampleRate) * pow(1 - progress, 2))
      }
    }
    buffer = b
  }
}
