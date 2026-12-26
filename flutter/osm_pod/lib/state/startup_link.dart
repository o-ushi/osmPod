import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

const _channel = MethodChannel('osm_pod/link');

/// URL での起動と、ホームからスタートアップへ戻る要求。正は Swift 版 `OsmStartupLink`。
class StartupLink extends ChangeNotifier {
  StartupLink() {
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'opened') await take();
    });
  }

  /// 他のアプリや共有から URL で開かれたか。開かれたら、この起動ではスタートアップと使い方を出さない。
  bool get opened => _opened;
  bool _opened = false;

  /// 受け取った URL（共有の取り込みはステップ11・14で読む）。
  String? get lastURL => _lastURL;
  String? _lastURL;

  /// URL を受け取った回数（同じ URL が続けて届いても見分けるため）。
  int get received => _received;
  int _received = 0;

  /// 戻る要求の回数。増えるたびにゲートが戻す。
  int get startupRequest => _startupRequest;
  int _startupRequest = 0;

  Future<void> take() async {
    try {
      final link = await _channel.invokeMethod<String>('take');
      if (link == null) return;
      _opened = true;
      _lastURL = link;
      _received++;
      notifyListeners();
    } on MissingPluginException {
      // テストなど、iOS の受け口が無いとき。
    }
  }

  void requestStartup() {
    _startupRequest++;
    notifyListeners();
  }
}

/// 外のアプリ（Safari など）で URL を開く。
Future<void> openExternalURL(String url) async {
  try {
    await _channel.invokeMethod('open', url);
  } on MissingPluginException {
    // テストでは何もしない。
  }
}
