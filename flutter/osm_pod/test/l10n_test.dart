import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:osm_pod/l10n/app_language.dart';
import 'package:osm_pod/l10n/app_strings.dart';
import 'package:osm_pod/l10n/date_display.dart';
import 'package:osm_pod/settings/language_settings.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

void main() {
  setUp(() {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
  });

  test('未保存なら en を既定として保存し、端末言語では決めない', () async {
    final prefs = SharedPreferencesAsync();
    final settings = await LanguageSettings.load(prefs);
    expect(settings.language, AppLanguage.english);
    expect(await prefs.getString('appLanguage'), 'en');
  });

  test('言語を変えると appLanguage に保存され、次の起動で読まれる', () async {
    final prefs = SharedPreferencesAsync();
    final settings = await LanguageSettings.load(prefs);
    settings.language = AppLanguage.japanese;
    await Future<void>.delayed(Duration.zero);
    expect(await prefs.getString('appLanguage'), 'ja');
    expect((await LanguageSettings.load(prefs)).language, AppLanguage.japanese);
  });

  test('知らない保存値は既定に戻す', () async {
    final prefs = SharedPreferencesAsync();
    await prefs.setString('appLanguage', 'fr');
    expect((await LanguageSettings.load(prefs)).language, AppLanguage.english);
  });

  test('同じ項目が3言語で Swift 版と同じ文言になる', () {
    const ja = AppStrings(AppLanguage.japanese);
    const en = AppStrings(AppLanguage.english);
    const vi = AppStrings(AppLanguage.vietnamese);
    expect(
      [ja.settings, en.settings, vi.settings],
      ['設定', 'Settings', 'Cài đặt'],
    );
    expect(ja.ok, 'OK');
    expect(en.secondsLabel(15), '15 sec');
    expect(ja.secondsLabel(15), '15秒');
    expect(
      en.refreshResultMessage(shows: 1, updated: 2, added: 3, failed: 4),
      'Shows: 1 updated\nEpisodes updated: 2\nEpisodes added: 3\nFailed: 4',
    );
    expect(ja.privacy.title, 'プライバシー');
    expect(vi.privacy.consentAgreeButton, 'Đồng ý');
  });

  test('手で写した関数', () async {
    await initializeDateFormatting();
    const ja = AppStrings(AppLanguage.japanese);
    const en = AppStrings(AppLanguage.english);
    expect(en.resolvedEpisodeTitle('  Untitled Episode '), en.untitledEpisode);
    expect(en.resolvedEpisodeTitle(' Hello '), 'Hello');
    expect(ja.localFilesImportedCount(3, failed: 0), '3件を読み込みました');
    expect(en.localFilesImportedCount(3, failed: 1), '3 imported, 1 failed');
    final urls = [for (var i = 0; i < 10; i++) 'https://e/$i'];
    final message = en.discoverRSSFetchConfirmMessage(urls: urls);
    expect(message, contains('https://e/7'));
    expect(message, isNot(contains('https://e/8')));
    expect(message, endsWith('\nand 2 more'));
    expect(
      en.discoverWithAIQuery(topic: ''),
      startsWith('Please list 3 recommended'),
    );
    expect(ja.discoverWithAIQuery(topic: '英語'), startsWith('「英語」'));
    expect(
      ja.showManagementRegisteredAt(DateTime(2026, 12, 3)),
      '登録: 2026/12/03',
    );
    expect(
      en.showManagementRegisteredAt(DateTime(2026, 12, 3)),
      'Added: Dec 3, 2026',
    );
  });

  test('日付は設定 dateFormat に従う。既定は yyyy/MM/dd', () {
    final date = DateTime(2026, 3, 9);
    expect(DateFormatSetting.fromRaw(null), DateFormatSetting.yyyyMMdd);
    expect(
      compactDisplayString(date, DateFormatSetting.yyyyMMdd),
      '2026/03/09',
    );
    expect(
      compactDisplayString(date, DateFormatSetting.fromRaw('dd/MM/yyyy')),
      '09/03/2026',
    );
  });
}
