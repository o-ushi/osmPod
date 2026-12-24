import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    // Swift 版から更新したとき、Dart が設定を読む前に、型の違う設定を直す。
    SwiftLibraryMigration.convertUserDefaultsIfNeeded()
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    let messenger = engineBridge.applicationRegistrar.messenger()
    SfSymbolChannel.register(with: messenger)
    SystemFontChannel.register(with: messenger)
    DeviceChannel.register(with: messenger)
    PlayerEngine.register(with: messenger)
    LocalFilesChannel.register(with: messenger)
    ShareInboxChannel.register(with: messenger)
    AppServicesChannel.register(with: messenger)
    CloudKeyValueChannel.register(with: messenger)
    StoreChannel.register(with: messenger)
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "OsmLink") {
      LinkChannel.register(with: registrar)
    }
  }
}
