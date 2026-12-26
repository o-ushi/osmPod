import Flutter
import UIKit

/// URL で開かれたときの URL を Dart へ渡す。起動前に届いた分は、Dart が取りに来るまで持つ。
/// scheme は Info.plist の `OsmURLScheme`（ビルド設定 `OSM_URL_SCHEME`。開発中は `osmpod-flutter`）。
final class LinkChannel: NSObject, FlutterSceneLifeCycleDelegate {
  static let shared = LinkChannel()
  private var channel: FlutterMethodChannel?
  private var pending: String?

  static func register(with registrar: FlutterPluginRegistrar) {
    let channel = FlutterMethodChannel(name: "osm_pod/link", binaryMessenger: registrar.messenger())
    shared.channel = channel
    registrar.addSceneDelegate(shared)
    channel.setMethodCallHandler { call, result in
      switch call.method {
      case "take":
        result(shared.pending)
        shared.pending = nil
      case "open":
        guard let text = call.arguments as? String, let url = URL(string: text) else { return result(false) }
        UIApplication.shared.open(url) { result($0) }
      case "urlScheme":
        result(Bundle.main.object(forInfoDictionaryKey: "OsmURLScheme") as? String)
      default:
        result(FlutterMethodNotImplemented)
      }
    }
  }

  private func receive(_ contexts: Set<UIOpenURLContext>) -> Bool {
    guard let url = contexts.first?.url else { return false }
    pending = url.absoluteString
    channel?.invokeMethod("opened", arguments: nil)
    return true
  }

  func scene(
    _ scene: UIScene, willConnectTo session: UISceneSession,
    options connectionOptions: UIScene.ConnectionOptions?
  ) -> Bool {
    receive(connectionOptions?.urlContexts ?? [])
  }

  func scene(_ scene: UIScene, openURLContexts URLContexts: Set<UIOpenURLContext>) -> Bool {
    receive(URLContexts)
  }
}
