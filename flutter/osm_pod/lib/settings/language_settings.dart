import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../l10n/app_language.dart';
import '../l10n/app_strings.dart';

/// 表示言語の設定。正は Swift 版 `LanguageSettings`（キー `appLanguage`、未保存なら `en` を保存）。
class LanguageSettings extends ChangeNotifier {
  LanguageSettings._(this._prefs, this._language);

  static const storageKey = 'appLanguage';

  final SharedPreferencesAsync _prefs;
  AppLanguage _language;

  static Future<LanguageSettings> load(SharedPreferencesAsync prefs) async {
    final saved = AppLanguage.fromCode(await prefs.getString(storageKey));
    if (saved != null) return LanguageSettings._(prefs, saved);
    // Swift 版と同じく、未保存なら既定を保存しておく。
    await prefs.setString(storageKey, AppLanguage.defaultInstall.code);
    return LanguageSettings._(prefs, AppLanguage.defaultInstall);
  }

  AppLanguage get language => _language;

  AppStrings get strings => AppStrings(_language);

  set language(AppLanguage value) {
    if (value == _language) return;
    _language = value;
    notifyListeners();
    _prefs.setString(storageKey, value.code);
  }
}
