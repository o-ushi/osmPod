import Flutter
import UIKit

/// Share Extension が名前付きペーストボードに置いた URL を受け取る（Swift `ShareImportStorage.consumePendingURLs`）。
/// 名前は Info.plist の `OsmSharePasteboard`（ビルド設定 `OSM_SHARE_PASTEBOARD`）。開発版は本番と別の名前。
enum ShareInboxChannel {
  static func register(with messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(name: "osm_pod/share_inbox", binaryMessenger: messenger)
    channel.setMethodCallHandler { call, result in
      switch call.method {
      case "consume":
        guard let pasteboard = pasteboard else { return result(nil) }
        let text = pasteboard.string
        // 読んだら空にする（同じ URL を2度取り込まない）。
        pasteboard.items = []
        result(text)
      default:
        result(FlutterMethodNotImplemented)
      }
    }
  }

  private static var pasteboard: UIPasteboard? {
    guard let name = Bundle.main.object(forInfoDictionaryKey: "OsmSharePasteboard") as? String,
          !name.isEmpty
    else { return nil }
    return UIPasteboard(name: UIPasteboard.Name(name), create: true)
  }
}
