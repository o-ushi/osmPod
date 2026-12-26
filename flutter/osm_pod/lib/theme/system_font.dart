import 'package:flutter/services.dart';

/// SwiftUI が日本語に使う書体を端末から読み、太さごとの名前で使えるようにする。
/// 読めないときは、Flutter が選ぶ標準の日本語書体で出る。
abstract final class SystemJapaneseFont {
  static const regular = 'SystemJapanese-regular';
  static const medium = 'SystemJapanese-medium';
  static const semibold = 'SystemJapanese-semibold';

  static Future<void> load() async {
    final Map<String, Uint8List>? fonts;
    try {
      fonts = await const MethodChannel('osm_pod/system_font')
          .invokeMapMethod<String, Uint8List>('japanese');
    } on MissingPluginException {
      return;
    }
    await Future.wait([
      for (final MapEntry(key: weight, value: bytes) in (fonts ?? {}).entries)
        (FontLoader(
          'SystemJapanese-$weight',
        )..addFont(Future.value(ByteData.sublistView(bytes)))).load(),
    ]);
  }
}
