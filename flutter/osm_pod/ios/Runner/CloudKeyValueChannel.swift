import Flutter
import UIKit

/// iCloud のキー値（Swift `ICloudSyncManager` の `NSUbiquitousKeyValueStore` の部分だけ）。
/// 何を送り何を受けるかは Dart（`CloudSync`）が決める。キーは Swift と同じ
/// `osmPod-sync-v1` / `osmPod-sync-v1-ts`。キー値は Bundle ID に紐づくので、開発用
/// （`com.osamushikubo.osmPod.flutter`）は Swift 版本番の値と混ざらない。
final class CloudKeyValueChannel: NSObject, FlutterStreamHandler {
  static let dataKey = "osmPod-sync-v1"
  static let timestampKey = "osmPod-sync-v1-ts"

  private let store = NSUbiquitousKeyValueStore.default
  private var sink: FlutterEventSink?
  private var observer: NSObjectProtocol?

  static func register(with messenger: FlutterBinaryMessenger) {
    let instance = CloudKeyValueChannel()
    let channel = FlutterMethodChannel(name: "osm_pod/icloud", binaryMessenger: messenger)
    channel.setMethodCallHandler { call, result in instance.handle(call, result) }
    FlutterEventChannel(name: "osm_pod/icloud/changes", binaryMessenger: messenger)
      .setStreamHandler(instance)
    // アプリが動いている間は生かしておく。
    retained.append(instance)
  }

  private static var retained: [CloudKeyValueChannel] = []

  private func handle(_ call: FlutterMethodCall, _ result: @escaping FlutterResult) {
    switch call.method {
    case "isAvailable":
      // iCloud にサインイン済みか（Swift `isICloudAvailable`）。
      result(FileManager.default.ubiquityIdentityToken != nil)
    case "read":
      store.synchronize()
      let data = store.data(forKey: Self.dataKey)
      result([
        "data": data.map { FlutterStandardTypedData(bytes: $0) } as Any,
        "timestamp": store.double(forKey: Self.timestampKey),
      ])
    case "readTimestamp":
      store.synchronize()
      result(store.double(forKey: Self.timestampKey))
    case "write":
      guard let args = call.arguments as? [String: Any],
            let data = args["data"] as? FlutterStandardTypedData,
            let timestamp = args["timestamp"] as? Double
      else { return result(FlutterError(code: "bad_args", message: nil, details: nil)) }
      store.set(data.data, forKey: Self.dataKey)
      store.set(timestamp, forKey: Self.timestampKey)
      store.synchronize()
      result(nil)
    case "remove":
      store.removeObject(forKey: Self.dataKey)
      store.removeObject(forKey: Self.timestampKey)
      store.synchronize()
      result(nil)
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  /// 他の端末からの変更（Swift `startObserving`）。同期データのキーが変わったときだけ知らせる。
  func onListen(withArguments arguments: Any?, eventSink events: @escaping FlutterEventSink) -> FlutterError? {
    sink = events
    observer = NotificationCenter.default.addObserver(
      forName: NSUbiquitousKeyValueStore.didChangeExternallyNotification,
      object: store,
      queue: .main
    ) { [weak self] note in
      let keys = note.userInfo?[NSUbiquitousKeyValueStoreChangedKeysKey] as? [String] ?? []
      guard keys.contains(Self.dataKey) else { return }
      self?.sink?(true)
    }
    store.synchronize()
    return nil
  }

  func onCancel(withArguments arguments: Any?) -> FlutterError? {
    if let observer { NotificationCenter.default.removeObserver(observer) }
    observer = nil
    sink = nil
    return nil
  }
}
