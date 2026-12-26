import UIKit
import UniformTypeIdentifiers

/// 共有シートの osmPod（Swift 版 `osmPodShare/ShareViewController` と同じ動き）。
/// 共有された URL と文の中の URL を集め、名前付きペーストボードに置いて本体を
/// `<scheme>://import-shared-shows` で開く。scheme とペーストボード名は Info.plist から読む
/// （開発版は `osmpod-flutter` と `com.osamushikubo.osmPod.flutter.shareImport`。本番と混ざらない）。
final class ShareViewController: UIViewController {
  override func viewDidLoad() {
    super.viewDidLoad()
    view.isHidden = true
    Task { await processSharedContent() }
  }

  private var urlScheme: String {
    Bundle.main.object(forInfoDictionaryKey: "OsmURLScheme") as? String ?? "osmpod-flutter"
  }

  private var pasteboardName: String {
    Bundle.main.object(forInfoDictionaryKey: "OsmSharePasteboard") as? String
      ?? "com.osamushikubo.osmPod.flutter.shareImport"
  }

  private func processSharedContent() async {
    let items = extensionContext?.inputItems as? [NSExtensionItem] ?? []
    var collected: [String] = []
    for item in items {
      collected.append(contentsOf: await extractURLs(from: item))
    }
    var seen = Set<String>()
    let unique = collected.filter { seen.insert($0).inserted }
    await MainActor.run { finish(urls: unique) }
  }

  @MainActor
  private func finish(urls: [String]) {
    if !urls.isEmpty {
      UIPasteboard(name: UIPasteboard.Name(pasteboardName), create: true)?.string =
        urls.joined(separator: "\n")
      if let url = URL(string: "\(urlScheme)://import-shared-shows") {
        extensionContext?.open(url, completionHandler: nil)
      }
    }
    extensionContext?.completeRequest(returningItems: nil, completionHandler: nil)
  }

  private func extractURLs(from item: NSExtensionItem) async -> [String] {
    var urls: [String] = []
    var textChunks: [String] = []
    for provider in item.attachments ?? [] {
      if provider.hasItemConformingToTypeIdentifier(UTType.url.identifier),
         let loaded = try? await provider.loadItem(forTypeIdentifier: UTType.url.identifier) {
        if let url = loaded as? URL {
          urls.append(url.absoluteString)
        } else if let data = loaded as? Data, let url = URL(dataRepresentation: data, relativeTo: nil) {
          urls.append(url.absoluteString)
        }
      }
      if provider.hasItemConformingToTypeIdentifier(UTType.plainText.identifier),
         let text = try? await provider.loadItem(forTypeIdentifier: UTType.plainText.identifier) as? String {
        textChunks.append(text)
      }
    }
    if let title = item.attributedTitle?.string, !title.isEmpty { textChunks.append(title) }
    if let content = item.attributedContentText?.string, !content.isEmpty { textChunks.append(content) }
    urls.append(contentsOf: Self.extractURLs(from: textChunks.joined(separator: "\n")))
    // http(s) だけ（本体の取り込みも同じ条件で読む）。
    return urls.filter { $0.lowercased().hasPrefix("http://") || $0.lowercased().hasPrefix("https://") }
  }

  /// Swift `RSSURLExtractor` と同じ（本体の Dart 側 `extractFeedURLs` も同じ規則に全角の区切りを足したもの）。
  static func extractURLs(from text: String) -> [String] {
    let pattern = #"https?://[^\s\]\)\"'<>（）「」『』【】、。，　]+"#
    guard let regex = try? NSRegularExpression(pattern: pattern) else { return [] }
    var seen = Set<String>()
    var ordered: [String] = []
    for match in regex.matches(in: text, range: NSRange(text.startIndex..., in: text)) {
      guard let range = Range(match.range, in: text) else { continue }
      let raw = String(text[range]).trimmingCharacters(in: CharacterSet(charactersIn: ".,;:!?）】」\"'"))
      guard let url = URL(string: raw), let host = url.host, !host.isEmpty else { continue }
      if seen.insert(url.absoluteString).inserted { ordered.append(url.absoluteString) }
    }
    return ordered
  }
}
