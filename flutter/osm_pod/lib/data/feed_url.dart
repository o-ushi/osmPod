/// フィード URL の扱い。番組の重複判定は、すべてここを通す（画面ごとに書かない）。
///
/// Swift 版の規則: 前後の空白を除いた文字列（`URL(string:)` の `absoluteString`）が完全一致したら同じ番組。
/// 大文字小文字や末尾の `/` の違いは別の番組として扱う（Swift 版と同じ。正規化を足さない）。
abstract final class FeedURL {
  static String normalize(String raw) => raw.trim();

  /// 既に登録済みの番組か。
  static bool isRegistered(String feedURL, Iterable<String> knownFeedURLs) {
    final key = normalize(feedURL);
    return knownFeedURLs.any((known) => known == key);
  }
}
