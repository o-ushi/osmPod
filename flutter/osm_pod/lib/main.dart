import 'dart:async';

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'data/library_database.dart';
import 'data/library_store.dart';
import 'l10n/app_language.dart';
import 'playback/now_playing.dart';
import 'playback/player_check.dart';
import 'playback/player_engine.dart';
import 'data/cloud_sync.dart';
import 'data/episode_downloads.dart';
import 'state/auto_refresh.dart';
import 'data/swift_migration.dart';
import 'state/platform_services.dart';
import 'state/purchases.dart';
import 'widgets/cloud_preparation_overlay.dart';
import 'screens/data_check_screen.dart';
import 'screens/library_open_error_screen.dart';
import 'screens/root_screen.dart';
import 'settings/app_settings.dart';
import 'settings/language_settings.dart';
import 'settings/plan_store.dart';
import 'data/feed_parser.dart';
import 'data/library_refresh.dart';
import 'data/local_files.dart';
import 'data/podcast_search.dart';
import 'state/show_services.dart';
import 'state/device_info.dart';
import 'state/episode_jump.dart';
import 'state/notifier_scope.dart';
import 'state/startup_link.dart';
import 'theme/app_palette.dart';
import 'theme/system_font.dart';

/// 確認用。`--dart-define=GALLERY_LANG=ja|en|vi` で起動時に言語を切り替える。
const _forcedLanguage = String.fromEnvironment('GALLERY_LANG');

/// ステップ5・6の確認用。`--dart-define=HOME=data` でデータ確認画面を出す。
/// `DATA_ACTION=add_sample` で見本番組を入れる（何度起動しても1件のまま）。
/// `import` は Documents の `import.json` を取り込み、`export` は全部を Documents へ書き出す。
const _home = String.fromEnvironment('HOME');

/// ステップ7の確認用（シミュレータを手で回せないため）。`landscape` / `portrait` で向きを固定する。
const _forcedOrientation = String.fromEnvironment('FORCE_ORIENTATION');
const _dataAction = String.fromEnvironment('DATA_ACTION');

/// ステップ11からの確認用。iOS の UI テスト（XCUITest）が画面の部品を読めるよう、読み上げ用の木を常に作る。
const _uiTest = bool.fromEnvironment('UI_TEST');

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (_uiTest) SemanticsBinding.instance.ensureSemantics();
  await Future.wait([
    SystemJapaneseFont.load(),
    initializeDateFormatting(),
    DeviceInfo.load(),
  ]);
  switch (_forcedOrientation) {
    case 'landscape':
      await SystemChrome.setPreferredOrientations([
        DeviceOrientation.landscapeLeft,
      ]);
    case 'portrait':
      await SystemChrome.setPreferredOrientations([
        DeviceOrientation.portraitUp,
      ]);
  }
  final prefs = SharedPreferencesAsync();
  final languageSettings = await LanguageSettings.load(prefs);
  final forced = AppLanguage.fromCode(_forcedLanguage);
  if (forced != null) languageSettings.language = forced;
  final settings = await AppSettings.load(prefs);
  final plan = await PlanStore.load(
    prefs,
    isDeveloperBuild: await PlatformServices.isDeveloperBuild(),
  );
  final startup = await StartupSettings.load(prefs);
  final consent = await SearchConsent.load(prefs);
  final link = StartupLink();
  // 起動前に届いた URL を先に受ける（届いていればスタートアップを出さない）。
  await link.take();

  // 開けなければ、消さずに知らせる（Swift 版のように作り直さない）。
  LibraryStore? library;
  Object? openError;
  final localFiles = ChannelLocalFileAccess();
  final nowPlaying = NowPlaying(ChannelPlayerEngine(), files: localFiles);
  final fetcher = HttpFeedFetcher();
  final services = ShowServices(
    directory: PodcastDirectory(isConsentGranted: () => consent.isGranted),
    fetcher: fetcher,
    files: localFiles,
  );
  // 共有から開かれたら、置かれた URL を受け取る（起動前に届いた分も）。
  final inbox = ShareInbox();
  var handledLinks = link.received;
  link.addListener(() {
    if (link.received == handledLinks) return;
    handledLinks = link.received;
    inbox.handleLink(link.lastURL);
  });
  await inbox.checkPending();
  AppLifecycleListener(
    onStateChange: (state) {
      if (state == AppLifecycleState.resumed) inbox.checkPending();
    },
  );
  LibraryRefresher? refresher;
  EpisodeDownloads? downloads;
  CloudSync? cloudSync;
  // 購入: 起動時から StoreKit の知らせを受け、権利とプランを合わせる（Swift `PlanStore`）。
  final purchases = Purchases(plan, ChannelStoreGateway())..start();
  unawaited(purchases.syncPlanWithStore());
  try {
    final db = await LibraryDatabase.open();
    // Swift 版から更新した最初の起動で、端末内のライブラリを一度だけ写す。
    await SwiftLibraryMigration.runIfNeeded(
      db,
      prefs,
      PlatformServices.readSwiftLibrary,
    );
    library = await LibraryStore.load(db);
    refresher = LibraryRefresher(library, fetcher);
    downloads = EpisodeDownloads(library);
    await downloads.prepare();
    await library.seedDefaultFoldersIfEmpty(languageSettings.strings);
    switch (_dataAction) {
      case 'add_sample':
        DataCheckScreen.status = await DataCheckScreen.addSample(library);
      case 'import':
        DataCheckScreen.status = await DataCheckScreen.importFromDocuments(
          store: library,
          settings: settings,
          language: languageSettings,
          isPaid: plan.isPaid,
        );
      case 'export':
        DataCheckScreen.status = await DataCheckScreen.exportToDocuments(
          store: library,
          settings: settings,
          language: languageSettings,
        );
    }
    // 終了前のエピソードを、保存位置で一時停止のまま戻す。
    await nowPlaying.restoreLastEpisode(library, settings);
    unawaited(PlayerCheck.run(library, nowPlaying));
    // 起動直後・前面に戻ったとき・使っている間に、番組を読み直す。
    AutoRefresh(refresher, languageSettings).start();
    // iCloud 同期（既定はオフ）。起動時・前面で受け、裏へ回ったら送る。
    final sync = cloudSync = CloudSync(
      cloud: ChannelCloudKeyValueStore(),
      store: library,
      settings: settings,
      language: languageSettings,
      plan: plan,
      fetcher: fetcher,
    )..startObserving();
    unawaited(sync.syncOnForeground());
    AppLifecycleListener(
      onStateChange: (state) {
        switch (state) {
          case AppLifecycleState.resumed:
            unawaited(purchases.syncPlanWithStore());
            unawaited(sync.syncOnForeground());
          case AppLifecycleState.paused:
            unawaited(sync.syncToCloud());
          default:
            break;
        }
      },
    );
  } catch (error) {
    debugPrint('library open failed: $error');
    openError = error;
  }

  runApp(
    OsmPodApp(
      languageSettings: languageSettings,
      settings: settings,
      plan: plan,
      startup: startup,
      consent: consent,
      link: link,
      nowPlaying: nowPlaying,
      library: library,
      refresher: refresher,
      downloads: downloads,
      cloudSync: cloudSync,
      purchases: purchases,
      services: services,
      inbox: inbox,
      platform: PlatformServices(),
      jump: EpisodeJump(),
      openError: openError,
    ),
  );
}

class OsmPodApp extends StatelessWidget {
  const OsmPodApp({
    super.key,
    required this.languageSettings,
    required this.settings,
    required this.plan,
    required this.startup,
    required this.consent,
    required this.link,
    required this.nowPlaying,
    required this.library,
    required this.refresher,
    this.downloads,
    this.cloudSync,
    required this.purchases,
    required this.jump,
    required this.services,
    required this.inbox,
    required this.platform,
    this.openError,
  });

  final ShowServices services;
  final PlatformServices platform;
  final ShareInbox inbox;

  final LanguageSettings languageSettings;
  final AppSettings settings;
  final PlanStore plan;
  final StartupSettings startup;
  final SearchConsent consent;
  final StartupLink link;
  final NowPlaying nowPlaying;
  final LibraryStore? library;

  /// 全番組の更新（ライブラリが開けたときだけ）。
  final LibraryRefresher? refresher;

  /// エピソードのダウンロード（ライブラリが開けたときだけ）。
  final EpisodeDownloads? downloads;

  /// iCloud 同期（ライブラリが開けたときだけ）。
  final CloudSync? cloudSync;
  final Purchases purchases;
  final EpisodeJump jump;
  final Object? openError;

  @override
  Widget build(BuildContext context) {
    final Widget home = switch ((library, openError)) {
      (_, final Object error) => LibraryOpenErrorScreen(error: error),
      (final LibraryStore _, _) when _home == 'data' => const DataCheckScreen(),
      _ => const RootScreen(),
    };
    Widget app = CupertinoApp(
      title: 'osmPod',
      debugShowCheckedModeBanner: false,
      // ライトモード固定。
      theme: const CupertinoThemeData(
        brightness: Brightness.light,
        primaryColor: AppPalette.accent,
        scaffoldBackgroundColor: AppPalette.background,
      ),
      home: home,
      builder: (context, child) {
        // 左右の安全域（iPhone Duo は右上の時計の列が右に 84pt）は、全画面でまとめて避ける。
        // 一つずつの画面は上下の安全域だけを見ればよい。
        final padding = MediaQuery.paddingOf(context);
        return ColoredBox(
          color: AppPalette.background,
          child: Padding(
            padding: EdgeInsets.only(left: padding.left, right: padding.right),
            child: MediaQuery.removePadding(
              context: context,
              removeLeft: true,
              removeRight: true,
              // Dropbox などのファイルの取り寄せ中は、どの画面の上にも進み具合を出す。
              child: Stack(
                children: [
                  child!,
                  const Positioned.fill(child: CloudPreparationOverlay()),
                ],
              ),
            ),
          ),
        );
      },
    );
    if (cloudSync case final cloudSync?) {
      app = NotifierScope<CloudSync>(notifier: cloudSync, child: app);
    }
    app = NotifierScope<Purchases>(notifier: purchases, child: app);
    if (downloads case final downloads?) {
      app = NotifierScope<EpisodeDownloads>(notifier: downloads, child: app);
    }
    if (refresher case final refresher?) {
      app = NotifierScope<LibraryRefresher>(notifier: refresher, child: app);
    }
    if (library case final store?) {
      app = NotifierScope<LibraryStore>(notifier: store, child: app);
    }
    app = NotifierScope<EpisodeJump>(notifier: jump, child: app);
    app = NotifierScope<ShowServices>(notifier: services, child: app);
    app = NotifierScope<ShareInbox>(notifier: inbox, child: app);
    app = NotifierScope<PlatformServices>(notifier: platform, child: app);
    return NotifierScope<LanguageSettings>(
      notifier: languageSettings,
      child: NotifierScope<AppSettings>(
        notifier: settings,
        child: NotifierScope<PlanStore>(
          notifier: plan,
          child: NotifierScope<StartupSettings>(
            notifier: startup,
            child: NotifierScope<SearchConsent>(
              notifier: consent,
              child: NotifierScope<StartupLink>(
                notifier: link,
                child: NotifierScope<NowPlaying>(
                  notifier: nowPlaying,
                  child: app,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
