import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:osm_pod/data/cloud_sync.dart';
import 'package:osm_pod/data/library_store.dart';
import 'package:osm_pod/data/models.dart';
import 'package:osm_pod/settings/plan_store.dart';
import 'package:osm_pod/state/purchases.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/app_harness.dart';
import 'support/fake_cloud_store.dart';

/// iCloud 同期と購入（ステップ14）。
void main() {
  final dir = useTestEnvironment();
  setUpAll(initializeDateFormatting);

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 4; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pumpAndSettle();
    }
  }

  Future<void> tapIt(WidgetTester tester, Finder f) async {
    if (f.evaluate().isEmpty) {
      await tester.scrollUntilVisible(
        f,
        200,
        scrollable: find.byType(Scrollable).last,
      );
    }
    await tester.ensureVisible(f.first);
    await tester.pumpAndSettle();
    await tester.tap(f.first);
    await settle(tester);
  }

  Future<Harness> boot(
    WidgetTester tester, {
    Future<void> Function(Harness h)? seed,
    Future<void> Function(SharedPreferencesAsync p)? before,
  }) => bootApp(
    tester,
    dir(),
    before: (p) async {
      await noGuides(p);
      await before?.call(p);
    },
    seed: seed,
  );

  Future<Harness> open(
    WidgetTester tester, {
    Future<void> Function(Harness h)? seed,
  }) async {
    setSize(tester, const Size(393, 852));
    final h = await boot(tester, seed: seed);
    await tester.pumpWidget(h.app());
    await tester.pumpAndSettle();
    return h;
  }

  Future<void> openMenuItem(WidgetTester tester, String label) async {
    await tapIt(tester, find.bySemanticsLabel(ja.menuLabel));
    await tapIt(tester, find.text(label));
  }

  Future<void> openCloudPage(WidgetTester tester) async {
    await openMenuItem(tester, ja.settings);
    await tapIt(tester, find.text(ja.settingsGroupPlayback));
    await tapIt(tester, find.text(ja.dataManagementGroup));
    await tapIt(tester, find.text(ja.cloudSync));
  }

  /// フィードに番組を置き、ライブラリにも入れる（2台目はフィードから入れ直せる）。
  Future<Show> addShow(
    Harness h, {
    String title = '朝の番組',
    String feed = 'https://a/f',
    int folderIndex = 1,
  }) async {
    h.feeds.add(feed, title, episodes: 3);
    final show = (await h.library.addShow(
      title: title,
      feedURL: feed,
      artworkURL: 'https://img.example/art.jpg',
      folderId: h.library.rootFolders[folderIndex].id,
      isPaid: true,
    )).show;
    final parsed = await h.feeds.fetch(feed);
    await h.library.insertEpisodes(show.id, [
      for (final (i, e) in parsed.episodes.indexed)
        EpisodeDraft(
          title: e.title,
          audioURL: e.audioURL,
          publishedAt: e.publishedAt,
          sortOrder: i,
        ),
    ]);
    return show;
  }

  // ------------------------------------------------------------ iCloud

  testWidgets('同期は既定でオフ。オフの間は何も送らず、受けない', (tester) async {
    final h = await boot(tester, seed: (h) => addShow(h));
    expect(h.settings.cloudSyncEnabled, isFalse);
    await tester.runAsync(() async {
      await h.cloudSync.syncToCloud();
      await h.cloudSync.manualSync();
      h.cloud
        ..data = utf8.encode('{}')
        ..timestamp = 1e9;
      await h.cloudSync.syncOnForeground();
    });
    expect(h.cloud.writes, 0);
    expect(h.settings.lastCloudSyncDate, isNull);
  });

  testWidgets('画面: オンにして「今すぐ同期」で送り、最終同期が出る', (tester) async {
    final h = await open(tester, seed: (h) => addShow(h));
    await openCloudPage(tester);
    expect(find.text(ja.cloudSyncNow), findsNothing);
    await tapIt(tester, find.text(ja.cloudSyncEnable).last);
    expect(h.settings.cloudSyncEnabled, isTrue);
    expect(find.text(ja.cloudSyncNeverSynced), findsOneWidget);

    await tapIt(tester, find.text(ja.cloudSyncNow));
    expect(h.cloud.writes, 1);
    expect(h.settings.lastCloudSyncDate, isNotNull);
    expect(find.text(ja.cloudSyncLastSync), findsOneWidget);
  });

  testWidgets('画面: iCloud にサインインしていなければ、そう出して同期しない', (tester) async {
    final h = await open(tester, seed: (h) => addShow(h));
    h.cloud.available = false;
    await openCloudPage(tester);
    await tapIt(tester, find.text(ja.cloudSyncEnable).last);
    expect(find.text(ja.cloudSyncUnavailable), findsOneWidget);
    expect(find.text(ja.cloudSyncNow), findsNothing);
    await tester.runAsync(h.cloudSync.syncToCloud);
    expect(h.cloud.writes, 0);
    expect(h.cloudSync.status, CloudSyncStatus.unavailable);
  });

  testWidgets('同期データ: Swift と同じ形。設定・ダウンロードした音声・画像は入らない', (tester) async {
    final h = await boot(
      tester,
      seed: (h) async {
        final show = await addShow(h);
        final e = h.library.episodesOfShow(show.id).first
          ..isPlayed = true
          ..downloadedAudioPath =
              '/x/Library/Application Support/EpisodeDownloads/a.mp3';
        await h.library.saveEpisode(e);
      },
    );
    h.settings.cloudSyncEnabled = true;
    await tester.runAsync(h.cloudSync.syncToCloud);
    final text = utf8.decode(h.cloud.data!);
    final json = jsonDecode(text) as Map<String, Object?>;
    expect(json.keys.toSet(), {
      'version',
      'exportedAt',
      'rootFolders',
      'orphanShowFeedURLs',
      'showAssignments',
      'episodeStates',
    });
    expect(text, isNot(contains('settings')));
    expect(text, isNot(contains('EpisodeDownloads')));
    expect(text, isNot(contains('downloaded')));
    expect(text, isNot(contains('art.jpg')));
    expect(text, isNot(contains('artwork')));
    // 字下げしない（Swift の `.sortedKeys` だけ）。
    expect(text, isNot(contains('\n')));
    expect(h.cloud.data!.length, lessThan(CloudSync.maxBytes));
    // 送った時刻は 2001 年起点の秒（Swift `timeIntervalSinceReferenceDate`）。
    final sent = CloudSync.referenceDate.add(
      Duration(microseconds: (h.cloud.timestamp * 1e6).round()),
    );
    expect(
      sent.difference(h.settings.lastCloudSyncDate!).inSeconds.abs(),
      lessThan(2),
    );
  });

  testWidgets('2台目が受けると同じライブラリになり、何度受けてもフォルダは増えない', (tester) async {
    // 1台目: 番組と状態を送る。
    final a = await boot(
      tester,
      seed: (h) async {
        final show = await addShow(h);
        final sub = await h.library.createFolder(
          name: '朝',
          parentId: h.library.rootFolders[1].id,
          isPaid: true,
        );
        await h.library.linkShowToFolder(show.id, sub.id);
        final e = h.library.episodesOfShow(show.id).first
          ..isPlayed = true
          ..isFavorite = true
          ..playbackPosition = 12;
        await h.library.saveEpisode(e);
      },
    );
    a.settings.cloudSyncEnabled = true;
    await tester.runAsync(a.cloudSync.syncToCloud);

    // 2台目: 同じ iCloud、フィードは取れる。
    final b = await boot(tester);
    b.feeds.feeds.addAll(a.feeds.feeds);
    b.cloud
      ..data = a.cloud.data
      ..timestamp = a.cloud.timestamp;
    b.settings.cloudSyncEnabled = true;
    final foldersBefore = b.library.folders.length;
    await tester.runAsync(b.cloudSync.syncOnForeground);
    expect(b.cloudSync.status, CloudSyncStatus.idle);
    final show = b.library.showByFeedURL('https://a/f')!;
    final e = b.library
        .episodesOfShow(show.id)
        .firstWhere((e) => e.audioURL == 'https://a/f/ep1.mp3');
    expect(e.isPlayed, isTrue);
    expect(e.isFavorite, isTrue);
    expect(e.playbackPosition, 12);
    // 既定の3フォルダは同じ名前なので使い、増えたのは「朝」だけ。
    expect(b.library.folders.length, foldersBefore + 1);
    expect(b.library.folders.where((f) => f.name.contains('(2)')), isEmpty);

    // 相手がまた新しくなったら、もう一度受けても増えない。
    b.cloud.timestamp += 100;
    await tester.runAsync(b.cloudSync.syncOnForeground);
    expect(b.library.folders.length, foldersBefore + 1);
    expect(b.library.shows, hasLength(1));
  });

  testWidgets('前面に戻ったとき、相手が新しくなければ受けない。他の端末の変更の知らせで受ける', (tester) async {
    final a = await boot(tester, seed: (h) => addShow(h));
    a.settings.cloudSyncEnabled = true;
    await tester.runAsync(a.cloudSync.syncToCloud);

    final b = await boot(tester);
    b.feeds.feeds.addAll(a.feeds.feeds);
    b.settings
      ..cloudSyncEnabled = true
      // 手元の方が新しい。
      ..lastCloudSyncDate = DateTime.now().add(const Duration(hours: 1));
    b.cloud
      ..data = a.cloud.data
      ..timestamp = a.cloud.timestamp;
    await tester.runAsync(b.cloudSync.syncOnForeground);
    expect(b.library.shows, isEmpty);

    await tester.runAsync(() async {
      // 知らせを受ける処理は、実際の時間で動く側で始める（データベースの読み書きが進むように）。
      b.cloudSync.startObserving();
      b.cloud.announceChange();
      await Future<void>.delayed(const Duration(milliseconds: 50));
      for (var i = 0; i < 100 && b.cloudSync.isWorking; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }
    });
    expect(b.cloudSync.errorMessage, isNull);
    expect(b.cloudSync.status, CloudSyncStatus.idle);
    expect(b.library.shows, hasLength(1));
  });

  testWidgets('iCloud のデータを消すと、同期もオフになる。購入時の状態へ戻すで選んだときも消える', (tester) async {
    final h = await boot(tester, seed: (h) => addShow(h));
    h.settings.cloudSyncEnabled = true;
    await tester.runAsync(h.cloudSync.syncToCloud);
    expect(h.cloud.data, isNotNull);
    await tester.runAsync(h.cloudSync.deleteCloudData);
    expect(h.cloud.data, isNull);
    expect(h.settings.cloudSyncEnabled, isFalse);
    expect(h.settings.lastCloudSyncDate, isNull);
  });

  testWidgets('購入時の状態へ戻す: iCloud を選ぶと同期データも消える', (tester) async {
    setSize(tester, const Size(393, 852));
    final h = await boot(tester, seed: (h) => addShow(h));
    h.settings.cloudSyncEnabled = true;
    await tester.runAsync(h.cloudSync.syncToCloud);
    await tester.pumpWidget(h.app());
    await tester.pumpAndSettle();
    await openMenuItem(tester, ja.settings);
    await tapIt(tester, find.text(ja.settingsGroupPlayback));
    await tapIt(tester, find.text(ja.dataManagementGroup));
    await tapIt(tester, find.text(ja.dataManagement));
    await tapIt(tester, find.text(ja.resetAlsoDeletesCloudData));
    await tapIt(tester, find.text(ja.resetToPurchaseState));
    await tester.tap(find.text(ja.resetToPurchaseState).last);
    for (var i = 0; i < 20; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 30)),
      );
      await tester.pump(const Duration(milliseconds: 100));
    }
    await settle(tester);
    expect(h.cloud.data, isNull);
    expect(h.library.shows, isEmpty);
  });

  // ------------------------------------------------------------ 購入

  testWidgets('購入前は FREE。買うと PREMIUM になり、知らせが出る', (tester) async {
    final h = await open(tester);
    expect(h.plan.plan, AppPlan.free);
    await openMenuItem(tester, ja.planManagementMenu);
    expect(find.text(ja.planNameFree), findsWidgets);
    await tapIt(tester, find.text(ja.planUpgradeButton));
    expect(h.store.purchaseCalls, 1);
    expect(h.plan.plan, AppPlan.paid);
    expect(find.text(ja.planPurchaseSuccess), findsOneWidget);
  });

  testWidgets('取り消したら何も出さず FREE のまま。通信の失敗はその知らせ', (tester) async {
    final h = await open(tester);
    await openMenuItem(tester, ja.planManagementMenu);
    h.store.nextOutcome = PurchaseOutcome.cancelled;
    await tapIt(tester, find.text(ja.planUpgradeButton));
    expect(h.plan.plan, AppPlan.free);
    expect(find.text(ja.planNoticeTitle), findsNothing);

    h.store.nextOutcome = PurchaseOutcome.network;
    await tapIt(tester, find.text(ja.planUpgradeButton));
    expect(find.text(ja.planPurchaseErrorNetwork), findsOneWidget);
    expect(h.plan.plan, AppPlan.free);
  });

  testWidgets('復元: 買ってあれば PREMIUM、無ければ「見つからない」で FREE', (tester) async {
    final h = await open(tester);
    await openMenuItem(tester, ja.planManagementMenu);
    await tapIt(tester, find.text(ja.planRestorePurchases));
    expect(find.text(ja.planRestoreNothingFound), findsOneWidget);
    expect(h.plan.plan, AppPlan.free);
    await tapIt(tester, find.text(ja.ok));

    h.store.owned = true;
    await tapIt(tester, find.text(ja.planRestorePurchases));
    expect(h.store.restoreCalls, 2);
    expect(find.text(ja.planRestoreSuccess), findsOneWidget);
    expect(h.plan.plan, AppPlan.paid);
  });

  testWidgets('起動時の突き合わせ: 権利が無ければ FREE に戻す。他の端末の購入の知らせで PREMIUM', (
    tester,
  ) async {
    final h = await boot(
      tester,
      before: (p) => p.setString(PlanStore.storageKey, 'paid'),
    );
    expect(h.plan.plan, AppPlan.paid);
    await tester.runAsync(h.purchases.syncPlanWithStore);
    expect(h.plan.plan, AppPlan.free);

    h.purchases.start();
    await tester.runAsync(() async {
      h.store.announce(true);
      await Future<void>.delayed(const Duration(milliseconds: 20));
    });
    expect(h.plan.plan, AppPlan.paid);
  });

  testWidgets('開発用の署名のアプリ: 権利が無くても、切り替えた PREMIUM を FREE に戻さない', (tester) async {
    await tester.runAsync(() async {
      final prefs = SharedPreferencesAsync();
      await prefs.setString(PlanStore.storageKey, 'paid');
      final plan = await PlanStore.load(prefs, isDeveloperBuild: true);
      final purchases = Purchases(plan, FakeStore());
      await purchases.syncPlanWithStore();
      expect(plan.plan, AppPlan.paid);
      expect(await purchases.restore(), isTrue);
      expect(plan.plan, AppPlan.paid);
    });
  });
}
