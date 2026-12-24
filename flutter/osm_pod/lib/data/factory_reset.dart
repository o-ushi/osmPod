import '../l10n/app_language.dart';
import '../l10n/app_strings.dart';
import '../playback/now_playing.dart';
import '../settings/app_settings.dart';
import '../settings/language_settings.dart';
import '../state/platform_services.dart';
import '../widgets/artwork.dart';
import 'cloud_sync.dart';
import 'library_store.dart';

/// 購入時の状態へ戻す。正は Swift 版 `LibraryImportExportService.resetToFactory`。
///
/// ライブラリ、この画面の設定、表示言語（英語へ）、検索の同意、ダウンロード・取り込んだファイル・
/// ブックマーク・共有の一時データ・画像のキャッシュ・開発者モードの記録を消し、既定のフォルダを入れ直す。
/// スタートアップ・使い方の表示とプランは残す（Swift と同じ）。
/// [deleteCloudData] のときは iCloud の同期データも消す（Swift と同じ）。
Future<void> resetToFactory({
  required LibraryStore store,
  required AppSettings settings,
  required LanguageSettings language,
  required SearchConsent consent,
  required NowPlaying nowPlaying,
  required PlatformServices platform,
  CloudSync? cloudSync,
  bool deleteCloudData = false,
}) async {
  await nowPlaying.clear();
  await store.deleteEverything();
  await settings.resetToDefaults();
  language.language = AppLanguage.defaultInstall;
  consent.reset();
  await platform.resetFiles();
  await ArtworkCache.instance.deleteAll();
  if (deleteCloudData) await cloudSync?.deleteCloudData();
  await store.seedDefaultFoldersIfEmpty(AppStrings(language.language));
}
