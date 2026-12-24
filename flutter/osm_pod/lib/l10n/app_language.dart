/// 表示言語。正は Swift 版 `AppLanguage`（保存値は rawValue の `ja` / `en` / `vi`）。
/// 端末の言語では決めない（`detectSystemLanguage` は Swift 版でも未使用なので作らない）。
enum AppLanguage {
  japanese('ja', '日本語', '🇯🇵', 'ja_JP', 'jp'),
  english('en', 'English', '🇺🇸', 'en_US', 'us'),
  vietnamese('vi', 'Tiếng Việt', '🇻🇳', 'vi_VN', 'vn');

  const AppLanguage(
    this.code,
    this.displayName,
    this.flag,
    this.localeTag,
    this.itunesCountryCode,
  );

  /// 保存値（`appLanguage`）。
  final String code;
  final String displayName;
  final String flag;

  /// 日付書式などに使うロケール。
  final String localeTag;

  /// iTunes Search API の国コード（Swift: `AppLanguage.itunesCountryCode`）。
  final String itunesCountryCode;

  /// 未保存のときの既定（初回インストールと同じ）。Swift: `defaultInstallLanguage = .english`。
  static const defaultInstall = AppLanguage.english;

  /// 保存値から読む。知らない値なら null。
  static AppLanguage? fromCode(String? code) {
    for (final language in values) {
      if (language.code == code) return language;
    }
    return null;
  }
}
