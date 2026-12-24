import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../data/feed_parser.dart';
import '../data/local_files.dart';
import '../data/podcast_search.dart';
import 'startup_link.dart';

/// 番組追加が外とやり取りする口（iTunes、RSS、ファイル、クリップボード、Safari）。
/// 画面はここ経由でだけ外へ出る。テストでは差し替える。変化は知らせない（[NotifierScope] で渡すため）。
class ShowServices extends ChangeNotifier {
  ShowServices({
    required this.directory,
    required this.fetcher,
    required this.files,
    Future<String?> Function()? readClipboard,
    Future<void> Function(String url)? openURL,
  }) : readClipboard = readClipboard ?? _readClipboard,
       openURL = openURL ?? openExternalURL;

  final PodcastDirectory directory;
  final FeedFetcher fetcher;
  final LocalFileAccess files;

  /// クリップボードの文字。押されたときだけ呼ぶ（画面を出しただけでは読まない）。
  final Future<String?> Function() readClipboard;

  /// Safari などで開く。
  final Future<void> Function(String url) openURL;

  static Future<String?> _readClipboard() async =>
      (await Clipboard.getData(Clipboard.kTextPlain))?.text;
}

/// 共有シートから届いた URL（Swift `ShareImportCoordinator`）。
/// Share Extension は名前付きペーストボードに URL を置き、`<scheme>://import-shared-shows` で本体を開く。
/// ペーストボード名は開発版と本番で分ける（iOS 側 `ShareInboxChannel`）。
class ShareInbox extends ChangeNotifier {
  ShareInbox({Future<List<String>> Function()? consume})
    : _consume = consume ?? _consumeFromPasteboard;

  static const _channel = MethodChannel('osm_pod/share_inbox');
  static const importHost = 'import-shared-shows';

  final Future<List<String>> Function() _consume;

  /// 取り込みの画面に出す URL。出したら [clear]。
  List<String> get pending => _pending;
  List<String> _pending = const [];

  /// 開かれた URL が取り込みの合図なら、置かれた URL を受け取る。
  Future<void> handleLink(String? link) async {
    final uri = link == null ? null : Uri.tryParse(link);
    if (uri == null || uri.host.toLowerCase() != importHost) return;
    await checkPending();
  }

  /// 置かれた URL があれば受け取る。起動時と、アプリが前に戻るたびに呼ぶ。
  /// iOS の共有拡張は本体を開けないことがあるので、合図の URL が無くても見る
  /// （Swift 版も画面が出たときに `presentConsumedURLs` で見ている）。
  Future<void> checkPending() async {
    final urls = await _consume();
    if (urls.isEmpty) return;
    _pending = urls;
    notifyListeners();
  }

  void clear() {
    if (_pending.isEmpty) return;
    _pending = const [];
    notifyListeners();
  }

  static Future<List<String>> _consumeFromPasteboard() async {
    try {
      final text = await _channel.invokeMethod<String>('consume');
      return parseSharedURLs(text ?? '');
    } on MissingPluginException {
      return const [];
    }
  }
}

/// 置かれた文字（1行1つ）から http(s) の URL を重複なしで取り出す（Swift `consumePendingURLs`）。
List<String> parseSharedURLs(String text) {
  final seen = <String>{};
  return [
    for (final line in text.trim().split(RegExp(r'[\r\n]+')))
      if (line.trim() case final url
          when url.isNotEmpty &&
              (Uri.tryParse(url)?.host.isNotEmpty ?? false) &&
              const {
                'http',
                'https',
              }.contains(Uri.parse(url).scheme.toLowerCase()) &&
              seen.add(url))
        url,
  ];
}
