import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:osm_pod/data/cloud_sync.dart';
import 'package:osm_pod/data/episode_downloads.dart';
import 'package:osm_pod/data/feed_parser.dart';
import 'package:osm_pod/data/library_database.dart';
import 'package:osm_pod/data/library_refresh.dart';
import 'package:osm_pod/data/library_store.dart';
import 'package:osm_pod/data/podcast_search.dart';
import 'package:osm_pod/l10n/app_language.dart';
import 'package:osm_pod/l10n/app_strings.dart';
import 'package:osm_pod/main.dart';
import 'package:osm_pod/playback/now_playing.dart';
import 'package:osm_pod/settings/app_settings.dart';
import 'package:osm_pod/settings/language_settings.dart';
import 'package:osm_pod/settings/plan_store.dart';
import 'package:osm_pod/state/device_info.dart';
import 'package:osm_pod/state/episode_jump.dart';
import 'package:osm_pod/state/platform_services.dart';
import 'package:osm_pod/state/purchases.dart';
import 'package:osm_pod/state/show_services.dart';
import 'package:osm_pod/state/startup_link.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'fake_cloud_store.dart';
import 'fake_player_engine.dart';
import 'fake_show_services.dart';

/// アプリ全体を組むテストの土台（起動と同じ順で状態を作る）。
const ja = AppStrings(AppLanguage.japanese);

class Harness {
  late LanguageSettings language;
  late AppSettings settings;
  late StartupSettings startup;
  late SearchConsent consent;
  late StartupLink link;
  late NowPlaying nowPlaying;
  late LibraryStore library;
  late PlanStore plan;
  late LibraryRefresher refresher;
  late EpisodeDownloads downloads;
  late CloudSync cloudSync;
  late Purchases purchases;
  final cloud = FakeCloudStore();
  final store = FakeStore();

  /// ダウンロードの置き場所と、ダウンロードで返す中身（URL → バイト列）。
  late String supportDir;
  final audioBodies = <String, List<int>>{};
  final jump = EpisodeJump();
  final engine = FakePlayerEngine();
  final feeds = FakeFeeds();
  final itunes = FakeITunes();
  final files = FakeLocalFiles();
  String? clipboard;
  int clipboardReads = 0;
  final openedURLs = <String>[];

  /// 共有で置かれた文字（1行1つ）。
  String sharedText = '';
  late final inbox = ShareInbox(
    consume: () async {
      final text = sharedText;
      sharedText = '';
      return parseSharedURLs(text);
    },
  );

  late final services = ShowServices(
    directory: PodcastDirectory(
      isConsentGranted: () => consent.isGranted,
      client: itunes.client,
    ),
    fetcher: feeds,
    files: files,
    readClipboard: () async {
      clipboardReads++;
      return clipboard;
    },
    openURL: (url) async => openedURLs.add(url),
  );

  /// 共有したファイル・音・消したファイルの記録（iOS の機能の代わり）。
  final sharedFiles = <String>[];
  final clicks = <double>[];
  var resetFilesCalls = 0;
  String? pickedJSON;
  var debugLogPath = '/tmp/osmPod-debug-log.txt';

  late final platform = PlatformServices(
    appVersion: () async => (version: '1.0.0', build: '7'),
    shareFile: (path) async {
      sharedFiles.add(path);
      return true;
    },
    pickJSON: () async => pickedJSON,
    exportDebugLog: () async => debugLogPath,
    playClick: (v) async => clicks.add(v),
    resetFiles: () async => resetFilesCalls++,
    temporaryDirectory: () async => Directory.systemTemp.path,
  );

  Widget app() => OsmPodApp(
    languageSettings: language,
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
    jump: jump,
    services: services,
    inbox: inbox,
    platform: platform,
  );
}

/// フィードを読めない（ネットに出ない）。
class NoFeeds implements FeedFetcher {
  @override
  Future<ParsedFeed> fetch(String feedURL) =>
      Future.error(const FeedParseException(FeedParseErrorKind.networkError));
}

/// テストごとに一時フォルダと空の設定を用意する。一時フォルダを返す関数を返す。
Directory Function() useTestEnvironment() {
  sqfliteFfiInit();
  late Directory dir;
  setUp(() async {
    dir = await Directory.systemTemp.createTemp('osm_pod_app_test');
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
  });
  tearDown(() => dir.delete(recursive: true));
  return () => dir;
}

var _dbCounter = 0;

/// [before] で保存済みの設定を、[seed] でライブラリの中身を入れておける。
Future<Harness> bootApp(
  WidgetTester tester,
  Directory dir, {
  Future<void> Function(SharedPreferencesAsync prefs)? before,
  Future<void> Function(Harness h)? seed,
  FeedFetcher? fetcher,
}) async {
  final h = Harness();
  await tester.runAsync(() async {
    final prefs = SharedPreferencesAsync();
    await prefs.setString('appLanguage', 'ja');
    await before?.call(prefs);
    h
      ..language = await LanguageSettings.load(prefs)
      ..settings = await AppSettings.load(prefs)
      ..plan = await PlanStore.load(prefs)
      ..startup = await StartupSettings.load(prefs)
      ..consent = await SearchConsent.load(prefs)
      ..link = StartupLink()
      ..nowPlaying = NowPlaying(h.engine, files: h.files)
      ..library = await LibraryStore.load(
        await LibraryDatabase.open(
          path: '${dir.path}/l${_dbCounter++}.sqlite',
          factory: databaseFactoryFfi,
        ),
      );
    h.refresher = LibraryRefresher(h.library, fetcher ?? h.feeds);
    h.supportDir = '${dir.path}/support$_dbCounter';
    h.downloads = EpisodeDownloads(
      h.library,
      client: MockClient((request) async {
        final body = h.audioBodies[request.url.toString()];
        return body == null
            ? http.Response('', 404)
            : http.Response.bytes(body, 200);
      }),
      supportDirectory: () async => h.supportDir,
    );
    EpisodeDownloads.supportDirectoryCache = h.supportDir;
    h.cloudSync = CloudSync(
      cloud: h.cloud,
      store: h.library,
      settings: h.settings,
      language: h.language,
      plan: h.plan,
      fetcher: fetcher ?? h.feeds,
    );
    h.purchases = Purchases(h.plan, h.store);
    h.nowPlaying.attach(h.library, h.settings);
    await h.library.seedDefaultFoldersIfEmpty(ja);
    await seed?.call(h);
  });
  return h;
}

Future<void> decided(SharedPreferencesAsync prefs) =>
    prefs.setInt('privacy.searchConsent.version', 1);

/// 同意済みで、スタートアップも使い方も出さない（ライブラリから始める）。
Future<void> noGuides(SharedPreferencesAsync prefs) async {
  await decided(prefs);
  await prefs.setBool('showStartupScreen', false);
  await prefs.setBool('showUsageScreen', false);
}

/// 画面の大きさ。端末の種類は短い辺で決める（アプリは iOS の端末の種類で決める）。
void setSize(WidgetTester tester, Size size, {bool? isPad}) {
  DeviceInfo.isPad = isPad ?? size.shortestSide >= 600;
  addTearDown(() => DeviceInfo.isPad = false);
  tester.view.physicalSize = size * 3;
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
}
