import Flutter
import UIKit

/// SF Symbols を PNG にして Dart へ返す。色は Dart 側で付ける。
enum SfSymbolChannel {
  static func register(with messenger: FlutterBinaryMessenger) {
    FlutterMethodChannel(name: "osm_pod/sf_symbol", binaryMessenger: messenger)
      .setMethodCallHandler { call, result in
        guard call.method == "render" else { return result(FlutterMethodNotImplemented) }
        guard let arguments = call.arguments as? [String: Any],
              let png = render(arguments) else { return result(nil) }
        result(FlutterStandardTypedData(bytes: png))
      }
  }

  private static func render(_ arguments: [String: Any]) -> Data? {
    guard let name = arguments["name"] as? String,
          let size = arguments["size"] as? Double,
          let pixelRatio = arguments["pixelRatio"] as? Double else { return nil }
    let configuration = UIImage.SymbolConfiguration(
      pointSize: size,
      weight: weight(arguments["weight"] as? String),
      scale: scale(arguments["scale"] as? String)
    )
    guard let symbol = UIImage(systemName: name, withConfiguration: configuration)?
      .withTintColor(.black, renderingMode: .alwaysOriginal) else { return nil }
    let format = UIGraphicsImageRendererFormat()
    format.scale = pixelRatio
    format.opaque = false
    return UIGraphicsImageRenderer(size: symbol.size, format: format).pngData { _ in
      symbol.draw(at: .zero)
    }
  }

  private static func weight(_ name: String?) -> UIImage.SymbolWeight {
    switch name {
    case "medium": return .medium
    case "semibold": return .semibold
    case "bold": return .bold
    default: return .regular
    }
  }

  private static func scale(_ name: String?) -> UIImage.SymbolScale {
    switch name {
    case "small": return .small
    case "large": return .large
    default: return .medium
    }
  }
}
