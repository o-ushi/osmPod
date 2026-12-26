import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:osm_pod/data/episode_downloads.dart';
import 'package:osm_pod/data/feed_parser.dart';
import 'package:osm_pod/data/library_actions.dart';
import 'package:osm_pod/data/library_refresh.dart';
import 'package:osm_pod/data/library_sorting.dart';
import 'package:osm_pod/data/library_store.dart';
import 'package:osm_pod/data/models.dart';
import 'package:osm_pod/playback/now_playing.dart';

import 'support/app_harness.dart';

/// ダウンロード・更新・新着（ステップ13）。
void main() {
  final dir = useTestEnvironment();

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 4; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 30)),
      );
      await tester.pumpAndSettle();
    }
  }

  /// ダウンロード中はくるくるが回り続けるので、実時間で進めながら終わりを待つ。
  Future<void> tapAndWait(WidgetTester tester, Harness h, Finder f) async {
    await tester.tap(f);
    for (var i = 0; i < 40; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump(const Duration(milliseconds: 50));
      final busy = h.library.episodes.any(h.downloads.isDownloading);
      if (!busy && i > 2) break;
    }
    await settle(tester);
  }

  Future<Harness> open(
    WidgetTester tester, {
    Future<void> Function(Harness h)? seed,
  }) async {
    setSize(tester, const Size(393, 852));
    final h = await bootApp(tester, dir(), before: noGuides, seed: seed);
    await tester.pumpWidget(h.app());
    await tester.pumpAndSettle();
    return h;
  }

  Future<Show> addFeedShow(Harness h, {String url = 'https://a/f'}) async {
    h.feeds.add(url, '朝の番組', episodes: 2);
    final show = (await h.library.addShow(
      title: '朝の番組',
      feedURL: url,
      folderId: h.library.rootFolders[1].id,
      isPaid: true,
    )).show;
    final feed = await h.feeds.fetch(url);
    await h.library.insertEpisodes(show.id, [
      for (final (i, e) in feed.episodes.indexed)
        EpisodeDraft(
          title: e.title,
          audioURL: e.audioURL,
          publishedAt: e.publishedAt,
          sortOrder: i,
        ),
    ]);
    return show;
  }

  testWidgets('行のボタンでダウンロードし、再生はダウンロードしたファイルから。消すとネットへ戻る', (tester) async {
    late Show show;
    final h = await open(
      tester,
      seed: (h) async => show = await addFeedShow(h),
    );
    await tester.tap(find.text('朝の番組'));
    await settle(tester);
    // 一覧のいちばん上（日付の古い順の先頭）の回。
    final episode = h.library.sortedEpisodesOfShow(show.id, h.settings).first;
    h.audioBodies[episode.audioURL] = List.filled(2048, 7);

    final buttons = find.bySemanticsLabel(ja.download);
    expect(buttons, findsNWidgets(2));
    await tapAndWait(tester, h, buttons.first);

    final path = h.library.episode(episode.id)!.downloadedAudioPath;
    expect(path, isNotNull);
    expect(File(path!).lengthSync(), 2048);
    expect(path, endsWith(EpisodeDownloads.safeFileName(episode.audioURL)));
    expect(find.bySemanticsLabel(ja.downloaded), findsOneWidget);
    // 途中のファイルは残らない。
    expect(File('$path.part').existsSync(), isFalse);

    // 再生はファイルから（ネットに出なくても鳴る）。
    await tester.runAsync(() => h.nowPlaying.select(episode));
    await settle(tester);
    expect(h.engine.lastURL, Uri.file(path).toString());
    await tester.runAsync(() => h.nowPlaying.pause());

    // 消すとファイルも消え、次はネットの URL から。
    await tapAndWait(tester, h, find.bySemanticsLabel(ja.downloaded));
    expect(File(path).existsSync(), isFalse);
    expect(h.library.episode(episode.id)!.downloadedAudioPath, isNull);
    expect(NowPlaying.playableURL(episode), episode.audioURL);
  });

  testWidgets('ダウンロードに失敗したら知らせ、何も残さない', (tester) async {
    late Show show;
    final h = await open(
      tester,
      seed: (h) async => show = await addFeedShow(h),
    );
    await tester.tap(find.text('朝の番組'));
    await settle(tester);
    // 中身を用意しない = 404。
    await tapAndWait(tester, h, find.bySemanticsLabel(ja.download).first);
    expect(find.text(ja.downloadFailed), findsOneWidget);
    await tester.tap(find.text(ja.ok));
    await settle(tester);
    final episode = h.library.episodesOfShow(show.id).first;
    expect(episode.downloadedAudioPath, isNull);
    final dir = Directory('${h.supportDir}/EpisodeDownloads');
    expect(dir.existsSync() ? dir.listSync() : const [], isEmpty);
  });

  testWidgets('再生画面のダウンロードボタン', (tester) async {
    late Show show;
    final h = await open(
      tester,
      seed: (h) async => show = await addFeedShow(h),
    );
    final episode = h.library.episodesOfShow(show.id).first;
    h.audioBodies[episode.audioURL] = [1, 2, 3];
    await tester.runAsync(() => h.nowPlaying.select(episode));
    await settle(tester);
    // ミニプレーヤーから再生画面を開く。
    await tester.tap(find.text(episode.title).last);
    await settle(tester);
    await tapAndWait(tester, h, find.bySemanticsLabel(ja.download).last);
    expect(h.library.episode(episode.id)!.downloadedAudioPath, isNotNull);
    expect(find.bySemanticsLabel(ja.downloaded), findsWidgets);
  });

  test('保存したパスが古い入れ物のものでも、今の Application Support で見つける', () async {
    final tmp = await Directory.systemTemp.createTemp('osm_resolve');
    addTearDown(() => tmp.delete(recursive: true));
    final file = File('${tmp.path}/EpisodeDownloads/a_b.mp3')
      ..createSync(recursive: true);
    const old =
        '/var/mobile/Containers/Data/Application/OLD/Library/Application Support/EpisodeDownloads/a_b.mp3';
    expect(resolveStoredFilePath(old, supportDirectory: tmp.path), file.path);
    expect(
      resolveStoredFilePath(file.path, supportDirectory: tmp.path),
      file.path,
    );
    expect(
      resolveStoredFilePath(
        '/x/Library/Application Support/EpisodeDownloads/none.mp3',
        supportDirectory: tmp.path,
      ),
      isNull,
    );
    expect(resolveStoredFilePath(null), isNull);
  });

  test('ファイル名は Swift と同じ置き換え。末尾は元の拡張子', () {
    expect(
      EpisodeDownloads.safeFileName('https://a.b/c/d.mp3?x=1&y=2'),
      'a.b_c_d.mp3_x=1_y=2.mp3',
    );
    expect(EpisodeDownloads.safeFileName('https://a.b/c/d.mp3'), 'a.b_c_d.mp3');
    expect(
      EpisodeDownloads.safeFileName('https://a.b/c/stream'),
      'a.b_c_stream',
    );
  });

  testWidgets('更新で増えた回は新着になる（既存の最新より後、または日付なし）', (tester) async {
    late Show show;
    final h = await open(
      tester,
      seed: (h) async => show = await addFeedShow(h),
    );
    final before = h.library.episodesOfShow(show.id);
    expect(before.where((e) => e.isNew), isEmpty);
    // フィードに3つ足す: 新しい日付・古い日付・日付なし。
    final feed = h.feeds.feeds[show.feedURL]!;
    h.feeds.feeds[show.feedURL] = ParsedFeed(
      title: feed.title,
      episodes: [
        ParsedEpisode(
          title: '新しい回',
          audioURL: 'https://a/f/new.mp3',
          publishedAt: DateTime.utc(2026, 2, 1),
          summary: '',
        ),
        ...feed.episodes,
        ParsedEpisode(
          title: '古い回',
          audioURL: 'https://a/f/old.mp3',
          publishedAt: DateTime.utc(2020, 1, 1),
          summary: '',
        ),
        const ParsedEpisode(
          title: '日付なし',
          audioURL: 'https://a/f/nodate.mp3',
          summary: '',
        ),
      ],
    );
    final result = await tester.runAsync(() => h.refresher.refreshAll(ja));
    await settle(tester);
    expect(result!.addedEpisodes, 3);
    final byTitle = {
      for (final e in h.library.episodesOfShow(show.id)) e.title: e,
    };
    expect(byTitle['新しい回']!.isNew, isTrue);
    expect(byTitle['古い回']!.isNew, isFalse);
    expect(byTitle['日付なし']!.isNew, isTrue);
    // ライブラリの番組とフォルダに 🟢 が付く。
    expect(h.library.showHasNew(show.id), isTrue);
  });

  test('新着の決め方（Swift shouldMarkAsNew）', () {
    final base = DateTime.utc(2026);
    expect(isNewArrival(null, base), isTrue);
    expect(isNewArrival(base, null), isTrue);
    expect(isNewArrival(base.add(const Duration(seconds: 1)), base), isTrue);
    expect(isNewArrival(base, base), isFalse);
  });

  testWidgets('自動の更新: 前に始めてから間隔が経つまでは読まない', (tester) async {
    late Show show;
    final h = await open(
      tester,
      seed: (h) async => show = await addFeedShow(h),
    );
    var now = DateTime.utc(2026, 1, 1, 12);
    DateTime clock() => now;
    h.feeds.fetched.clear();

    // 起動直後は間隔 0 で読む。
    await tester.runAsync(
      () => h.refresher.refreshIfNeeded(
        ja,
        minimumInterval: Duration.zero,
        now: clock,
      ),
    );
    expect(h.feeds.fetched, [show.feedURL]);

    // 前面に戻った（30 秒）: 10 秒後は読まない、31 秒後は読む。
    now = now.add(const Duration(seconds: 10));
    final skipped = await tester.runAsync(
      () => h.refresher.refreshIfNeeded(ja, now: clock),
    );
    expect(skipped, isNull);
    expect(h.feeds.fetched, hasLength(1));
    now = now.add(const Duration(seconds: 21));
    await tester.runAsync(() => h.refresher.refreshIfNeeded(ja, now: clock));
    expect(h.feeds.fetched, hasLength(2));

    // 使っている間の繰り返し（600 秒）。
    now = now.add(const Duration(seconds: 599));
    await tester.runAsync(
      () => h.refresher.refreshIfNeeded(
        ja,
        minimumInterval: const Duration(seconds: 600),
        now: clock,
      ),
    );
    expect(h.feeds.fetched, hasLength(2));
    now = now.add(const Duration(seconds: 1));
    await tester.runAsync(
      () => h.refresher.refreshIfNeeded(
        ja,
        minimumInterval: const Duration(seconds: 600),
        now: clock,
      ),
    );
    expect(h.feeds.fetched, hasLength(3));
  });
}
