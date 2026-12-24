import Flutter
import UIKit

/// 端末の種類を Dart へ渡す。iPad の判定は Swift 版と同じく `userInterfaceIdiom`（窓の大きさでは決めない）。
enum DeviceChannel {
  static func register(with messenger: FlutterBinaryMessenger) {
    FlutterMethodChannel(name: "osm_pod/device", binaryMessenger: messenger)
      .setMethodCallHandler { call, result in
        switch call.method {
        case "isPad": result(UIDevice.current.userInterfaceIdiom == .pad)
        default: result(FlutterMethodNotImplemented)
        }
      }
  }
}
