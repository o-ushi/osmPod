import 'package:flutter/services.dart';

/// 端末の種類。起動時に一度だけ iOS から読む。
abstract final class DeviceInfo {
  static const _channel = MethodChannel('osm_pod/device');

  /// iPad か（Swift: `UIDevice.current.userInterfaceIdiom == .pad`）。テストでは直接入れる。
  static bool isPad = false;

  static Future<void> load() async {
    try {
      isPad = await _channel.invokeMethod<bool>('isPad') ?? false;
    } on MissingPluginException {
      isPad = false;
    }
  }
}
