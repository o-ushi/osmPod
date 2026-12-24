import AVFoundation
import Flutter
import UIKit
import UniformTypeIdentifiers
import os.log

private let filesLog = Logger(subsystem: "com.osamushikubo.osmPod.flutter", category: "LocalFiles")

/// ローカルファイルの登録と再生の準備。正は Swift 版 `LocalFileImportService`、
/// `LocalFolderBookmarkStore`、`AudioPlayerService.resolveLocalFolderURL`、`BookmarkedFilePlaybackPreparer`。
///
/// - ファイルはコピーせず、ブックマークで元の場所から鳴らす（フォルダ1つ、またはファイルごと）。
/// - 「ファイルを個別に選択」だけは、Swift と同じくアプリ内へコピーする（`importFiles`）。
/// - 番組・エピソードを作るのは Dart 側。ここはファイルとブックマークだけを扱う。
final class LocalFilesChannel: NSObject, UIDocumentPickerDelegate {
  static let shared = LocalFilesChannel()

  private var channel: FlutterMethodChannel?
  private var pendingPick: (mode: String, result: FlutterResult)?
  /// 再生中のブックマーク先へのアクセス（次を開くまで保つ）。
  private var activeAccess: (url: URL, accessed: Bool)?

  static let audioExtensions: Set<String> = ["mp3", "m4a", "wav", "aac", "flac", "aiff", "aif"]

  static func register(with messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(name: "osm_pod/local_files", binaryMessenger: messenger)
    shared.channel = channel
    channel.setMethodCallHandler { call, result in shared.handle(call, result: result) }
  }

  private func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    let args = call.arguments as? [String: Any] ?? [:]
    switch call.method {
    case "pick":
      present(mode: args["mode"] as? String ?? "register", result: result)
    case "resolve":
      result(resolve(audioURL: args["audioURL"] as? String ?? "", copiedPath: args["copiedPath"] as? String))
    case "needsPreparation":
      guard let path = args["path"] as? String else { return result(false) }
      Task { result(await Self.needsPreparation(at: URL(fileURLWithPath: path))) }
    case "prepare":
      guard let path = args["path"] as? String else { return result(nil) }
      prepare(path: path, result: result)
    case "deleteBookmark":
      if let key = args["key"] as? String { BookmarkStore.delete(for: key) }
      result(nil)
    case "debugRegisterFolder":
      // 確認用: 選ぶ画面を出さずに、指定したフォルダを「フォルダとして登録」と同じ処理に通す。
      guard let path = args["path"] as? String else { return result(nil) }
      result(registerPicked([URL(fileURLWithPath: path, isDirectory: true)]))
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  // MARK: - 選ぶ

  private func present(mode: String, result: @escaping FlutterResult) {
    if let pending = pendingPick {
      pending.result(nil)
      pendingPick = nil
    }
    let types: [UTType] = mode == "copy" ? [.audio] : [.folder, .audio]
    let picker = UIDocumentPickerViewController(forOpeningContentTypes: types, asCopy: false)
    picker.allowsMultipleSelection = true
    picker.delegate = self
    guard let top = Self.topViewController() else { return result(nil) }
    pendingPick = (mode, result)
    top.present(picker, animated: true)
  }

  func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController) {
    pendingPick?.result(nil)
    pendingPick = nil
  }

  func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
    guard let pending = pendingPick else { return }
    pendingPick = nil
    guard !urls.isEmpty else { return pending.result(nil) }
    if pending.mode == "copy" {
      pending.result(copyFiles(urls))
    } else {
      pending.result(registerPicked(urls))
    }
  }

  /// Swift `AddShowView.handleFolderImport` の分かれ方: フォルダ1つ／ファイル1つ（そのフォルダ）／複数ファイル。
  private func registerPicked(_ urls: [URL]) -> [String: Any] {
    if urls.count == 1, Self.isDirectory(urls[0]) {
      return registerFolder(urls[0])
    }
    if urls.count == 1 {
      return registerFolderFromFile(urls[0])
    }
    return registerFiles(urls)
  }

  /// フォルダをブックマークし、中の音声ファイル名を返す。
  private func registerFolder(_ folderURL: URL) -> [String: Any] {
    let accessed = folderURL.startAccessingSecurityScopedResource()
    defer { if accessed { folderURL.stopAccessingSecurityScopedResource() } }
    let key = UUID().uuidString
    guard let data = try? folderURL.bookmarkData(options: [], includingResourceValuesForKeys: nil, relativeTo: nil)
    else { return ["kind": "none"] }
    try? BookmarkStore.save(data, for: key)
    let files = Self.audioFiles(in: folderURL)
    guard !files.isEmpty else {
      BookmarkStore.delete(for: key)
      return ["kind": "none"]
    }
    return ["kind": "folder", "key": key, "name": folderURL.lastPathComponent, "files": files.map(\.lastPathComponent)]
  }

  /// ファイル1つから、その親フォルダを番組にする。親を一覧できない（Dropbox など）ならファイルだけ。
  private func registerFolderFromFile(_ fileURL: URL) -> [String: Any] {
    let accessed = fileURL.startAccessingSecurityScopedResource()
    defer { if accessed { fileURL.stopAccessingSecurityScopedResource() } }
    let folderURL = fileURL.deletingLastPathComponent()
    let key = UUID().uuidString
    if let data = try? folderURL.bookmarkData(options: [], includingResourceValuesForKeys: nil, relativeTo: nil) {
      try? BookmarkStore.save(data, for: key)
    }
    let files = Self.audioFiles(in: folderURL)
    if files.isEmpty {
      BookmarkStore.delete(for: key)
      return registerFiles([fileURL])
    }
    return ["kind": "folder", "key": key, "name": folderURL.lastPathComponent, "files": files.map(\.lastPathComponent)]
  }

  /// ファイルごとにブックマークする。親が同じならその名前を番組名にする（違えば Dart 側の既定名）。
  private func registerFiles(_ urls: [URL]) -> [String: Any] {
    let sorted = urls
      .filter { Self.audioExtensions.contains($0.pathExtension.lowercased()) }
      .sorted { $0.lastPathComponent < $1.lastPathComponent }
    guard let first = sorted.first else { return ["kind": "none"] }
    let parent = first.deletingLastPathComponent()
    let sameParent = sorted.allSatisfy { $0.deletingLastPathComponent() == parent }
    var files: [[String: Any]] = []
    var failed = 0
    for url in sorted {
      let accessed = url.startAccessingSecurityScopedResource()
      defer { if accessed { url.stopAccessingSecurityScopedResource() } }
      let key = UUID().uuidString
      guard let data = try? url.bookmarkData(options: [], includingResourceValuesForKeys: nil, relativeTo: nil),
            (try? BookmarkStore.save(data, for: key)) != nil
      else {
        failed += 1
        continue
      }
      files.append(["key": key, "title": url.deletingPathExtension().lastPathComponent])
    }
    var out: [String: Any] = ["kind": "files", "files": files, "failed": failed]
    if sameParent, !parent.lastPathComponent.isEmpty { out["name"] = parent.lastPathComponent }
    return out
  }

  /// アプリ内（Application Support/LocalFileImports）へコピーする（Swift `importFiles`）。
  private func copyFiles(_ urls: [URL]) -> [String: Any] {
    let fm = FileManager.default
    let dir = Self.copiedDirectory
    try? fm.createDirectory(at: dir, withIntermediateDirectories: true)
    var files: [[String: Any]] = []
    var failed = 0
    for url in urls.sorted(by: { $0.lastPathComponent < $1.lastPathComponent }) {
      let accessed = url.startAccessingSecurityScopedResource()
      defer { if accessed { url.stopAccessingSecurityScopedResource() } }
      let id = UUID().uuidString
      let ext = url.pathExtension.isEmpty ? "mp3" : url.pathExtension
      let dest = dir.appendingPathComponent("\(id).\(ext)")
      do {
        try fm.copyItem(at: url, to: dest)
        files.append(["id": id, "path": dest.path, "title": url.deletingPathExtension().lastPathComponent])
      } catch {
        failed += 1
      }
    }
    return ["files": files, "failed": failed]
  }

  // MARK: - 開く

  /// エピソードの audioURL から、鳴らすファイルの場所を返す。ブックマーク先へのアクセスは次を開くまで保つ。
  private func resolve(audioURL: String, copiedPath: String?) -> String? {
    if audioURL.hasPrefix("local://") {
      // コピー済み。保存した絶対パスが無ければ（入れ直しでコンテナが変わったなど）同じ名前を探す。
      guard let copiedPath, !copiedPath.isEmpty else { return nil }
      if FileManager.default.fileExists(atPath: copiedPath) { return copiedPath }
      let moved = Self.copiedDirectory.appendingPathComponent((copiedPath as NSString).lastPathComponent)
      return FileManager.default.fileExists(atPath: moved.path) ? moved.path : nil
    }
    if audioURL.hasPrefix("localfile://") {
      let key = String(audioURL.dropFirst("localfile://".count))
      guard !key.hasPrefix("show/"), !key.isEmpty else { return nil }
      stopActiveAccess()
      guard let fileURL = BookmarkStore.resolveURL(for: key) else { return nil }
      activeAccess = (fileURL, fileURL.startAccessingSecurityScopedResource())
      return fileURL.path
    }
    let prefix = "localfolder://"
    guard audioURL.hasPrefix(prefix) else { return nil }
    let rest = String(audioURL.dropFirst(prefix.count))
    guard let slash = rest.firstIndex(of: "/") else { return nil }
    let key = String(rest[..<slash])
    let name = String(rest[rest.index(after: slash)...])
    guard !key.isEmpty, !name.isEmpty else { return nil }
    stopActiveAccess()
    guard let folderURL = BookmarkStore.resolveURL(for: key) else { return nil }
    activeAccess = (folderURL, folderURL.startAccessingSecurityScopedResource())
    return folderURL.appendingPathComponent(name).path
  }

  private func stopActiveAccess() {
    if let access = activeAccess, access.accessed {
      access.url.stopAccessingSecurityScopedResource()
    }
    activeAccess = nil
  }

  // MARK: - File Provider の準備

  static func needsPreparation(at url: URL) async -> Bool {
    do {
      return !(try await AVURLAsset(url: url).load(.isPlayable))
    } catch {
      return true
    }
  }

  /// プレースホルダーのままでは AVPlayer が読めないので、少しずつ読んで実体の取得を促す。
  /// 進みは `prepareProgress`（0〜1、分からなければ null）で知らせる。
  private func prepare(path: String, result: @escaping FlutterResult) {
    let url = URL(fileURLWithPath: path)
    let channel = self.channel
    let report: @Sendable (Double?) -> Void = { value in
      DispatchQueue.main.async {
        channel?.invokeMethod("prepareProgress", arguments: ["path": path, "progress": value as Any])
      }
    }
    Task {
      do {
        if await Self.needsPreparation(at: url) {
          report(nil)
          try await Task.detached(priority: .userInitiated) {
            try Self.prepareSync(at: url, timeout: 120, onProgress: report)
          }.value
          guard try await AVURLAsset(url: url).load(.isPlayable) else {
            throw PrepError.unreadable
          }
        }
        report(1.0)
        DispatchQueue.main.async { result(nil) }
      } catch {
        filesLog.error("cloud file prep failed: \(error.localizedDescription, privacy: .public)")
        let code = (error as? PrepError) == .timeout ? "timeout" : "unreadable"
        DispatchQueue.main.async { result(FlutterError(code: code, message: nil, details: nil)) }
      }
    }
  }

  private enum PrepError: Error { case timeout, unreadable }

  private static func prepareSync(at url: URL, timeout: TimeInterval, onProgress: (Double?) -> Void) throws {
    let fm = FileManager.default
    if fm.isUbiquitousItem(at: url) { try? fm.startDownloadingUbiquitousItem(at: url) }
    var coordinationError: NSError?
    var preparationError: Error?
    NSFileCoordinator().coordinate(readingItemAt: url, options: [], error: &coordinationError) { readingURL in
      do {
        try downloadChunks(at: readingURL, timeout: timeout, onProgress: onProgress)
      } catch {
        preparationError = error
      }
    }
    if let coordinationError { throw coordinationError }
    if let preparationError { throw preparationError }
  }

  private static func downloadChunks(at url: URL, timeout: TimeInterval, onProgress: (Double?) -> Void) throws {
    let chunkSize = 256 * 1024
    let deadline = Date().addingTimeInterval(timeout)
    let total = (try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0
    var read = 0
    var lastError: Error?
    func progress() -> Double? { total > 0 ? min(0.95, Double(read) / Double(total)) : nil }
    while Date() < deadline {
      if total > 0, read >= total {
        onProgress(0.95)
        return
      }
      do {
        let handle = try FileHandle(forReadingFrom: url)
        defer { try? handle.close() }
        if read > 0 { try handle.seek(toOffset: UInt64(read)) }
        if let chunk = try handle.read(upToCount: chunkSize), !chunk.isEmpty {
          read += chunk.count
          onProgress(progress())
        } else {
          onProgress(progress())
          Thread.sleep(forTimeInterval: 0.35)
          if FileManager.default.isUbiquitousItem(at: url) {
            try? FileManager.default.startDownloadingUbiquitousItem(at: url)
          }
        }
      } catch {
        lastError = error
        Thread.sleep(forTimeInterval: 0.35)
      }
    }
    filesLog.error("cloud file prep timed out: \(url.lastPathComponent, privacy: .public)")
    throw lastError ?? PrepError.timeout
  }

  // MARK: - 補助

  static var copiedDirectory: URL {
    FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
      .appendingPathComponent("LocalFileImports", isDirectory: true)
  }

  static func isDirectory(_ url: URL) -> Bool {
    (try? url.resourceValues(forKeys: [.isDirectoryKey]))?.isDirectory == true
  }

  static func audioFiles(in directory: URL) -> [URL] {
    let contents = (try? FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)) ?? []
    return contents
      .filter { audioExtensions.contains($0.pathExtension.lowercased()) }
      .sorted { $0.lastPathComponent < $1.lastPathComponent }
  }

  static func topViewController() -> UIViewController? {
    let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
    let window = scenes.flatMap(\.windows).first { $0.isKeyWindow } ?? scenes.first?.windows.first
    var top = window?.rootViewController
    while let presented = top?.presentedViewController { top = presented }
    return top
  }
}

/// ブックマークの置き場（Swift `LocalFolderBookmarkStore`。Application Support/FolderBookmarks/<key>.bookmark）。
enum BookmarkStore {
  static func save(_ data: Data, for key: String) throws {
    try data.write(to: fileURL(for: key))
  }

  static func resolveURL(for key: String) -> URL? {
    guard let data = try? Data(contentsOf: fileURL(for: key)) else { return nil }
    var isStale = false
    return try? URL(resolvingBookmarkData: data, options: [], relativeTo: nil, bookmarkDataIsStale: &isStale)
  }

  static func delete(for key: String) {
    try? FileManager.default.removeItem(at: fileURL(for: key))
  }

  private static func fileURL(for key: String) -> URL {
    let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
      .appendingPathComponent("FolderBookmarks", isDirectory: true)
    try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    return dir.appendingPathComponent("\(key).bookmark")
  }
}
