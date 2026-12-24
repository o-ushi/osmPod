import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

/// 設定・データ管理で使う iOS の機能（`ios/Runner/AppServicesChannel.swift`）。
/// テストでは関数を差し替える。
class PlatformServices extends ChangeNotifier {
  PlatformServices({
    Future<({String version, String build})> Function()? appVersion,
    Future<bool> Function(String path)? shareFile,
    Future<String?> Function()? pickJSON,
    Future<String> Function()? exportDebugLog,
    Future<void> Function(double volume)? playClick,
    Future<void> Function()? resetFiles,
    Future<String> Function()? temporaryDirectory,
  }) : temporaryDirectory = temporaryDirectory ?? _temporaryDirectory,
       appVersion = appVersion ?? _appVersion,
       shareFile = shareFile ?? _shareFile,
       pickJSON = pickJSON ?? _pickJSON,
       exportDebugLog = exportDebugLog ?? _exportDebugLog,
       playClick = playClick ?? _playClick,
       resetFiles = resetFiles ?? _resetFiles;

  static const _channel = MethodChannel('osm_pod/app_services');

  final Future<({String version, String build})> Function() appVersion;

  /// 共有する前にファイルを置く一時フォルダ。
  final Future<String> Function() temporaryDirectory;

  static Future<String> _temporaryDirectory() async =>
      (await getTemporaryDirectory()).path;

  /// 共有シートでファイルを渡す。閉じたらファイルは消える。渡せたら true。
  final Future<bool> Function(String path) shareFile;

  /// JSON を1つ選んで中身を返す。やめたら null。
  final Future<String?> Function() pickJSON;

  /// 開発者モードのログ（直近6時間）をファイルに書き、そのパスを返す。
  final Future<String> Function() exportDebugLog;

  /// 操作音。
  final Future<void> Function(double volume) playClick;

  /// 購入時の状態へ戻すとき、端末内のファイル・ブックマーク・一時データを消す。
  final Future<void> Function() resetFiles;

  static Future<({String version, String build})> _appVersion() async {
    try {
      final m = await _channel.invokeMapMethod<String, String>('appVersion');
      return (version: m?['version'] ?? '', build: m?['build'] ?? '');
    } on MissingPluginException {
      return (version: '', build: '');
    }
  }

  static Future<bool> _shareFile(String path) async =>
      await _channel.invokeMethod<bool>('shareFile', {'path': path}) ?? false;

  static Future<String?> _pickJSON() =>
      _channel.invokeMethod<String>('pickJSON');

  static Future<String> _exportDebugLog() async =>
      (await _channel.invokeMethod<String>('exportDebugLog'))!;

  static Future<void> _playClick(double volume) async {
    try {
      await _channel.invokeMethod('playClick', {'volume': volume});
    } on MissingPluginException {
      // テストなど。
    }
  }

  static Future<void> _resetFiles() => _channel.invokeMethod('resetFiles');

  /// Swift 版（1.86 まで）の端末内のライブラリ（JSON）。無ければ null。読めなければ PlatformException。
  static Future<String?> readSwiftLibrary() async {
    try {
      return await _channel.invokeMethod<String>('readSwiftLibrary');
    } on MissingPluginException {
      return null;
    }
  }

  /// 開発用の署名で入れたアプリか（Xcode から入れた版・シミュレータ）。
  /// App Store と TestFlight から入れたものでは false。起動時に1回だけ聞く。
  static Future<bool> isDeveloperBuild() async {
    try {
      return await _channel.invokeMethod<bool>('isDeveloperBuild') ?? false;
    } on MissingPluginException {
      return false;
    }
  }
}
