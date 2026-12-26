import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:integration_test/integration_test.dart';
import 'package:osm_pod/data/library_store.dart';
import 'package:osm_pod/data/models.dart';
import 'package:osm_pod/screens/add_show/add_show_sheet.dart';
import 'package:osm_pod/screens/library_screen.dart';
import 'package:osm_pod/state/device_info.dart';
import 'package:osm_pod/widgets/artwork.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

import '../test/support/app_harness.dart';
import '../test/support/fake_show_services.dart';

/// App Store 用のスクリーンショットの場面を順に出す。架空の番組を入れたライブラリで、
/// 場面ごとに `SHOT|<名前>` を出して少し止まるので、その間に外から
/// `xcrun simctl io <端末> screenshot` で撮る（`tool/store_screenshots.sh`）。
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('store screenshots', (tester) async {
    // 横向き（iPad の2ペイン）は `--dart-define=SHOT_LANDSCAPE=true`。端末を横に回してから始める。
    if (const bool.fromEnvironment('SHOT_LANDSCAPE')) {
      await SystemChrome.setPreferredOrientations([
        DeviceOrientation.landscapeLeft,
      ]);
      addTearDown(() => SystemChrome.setPreferredOrientations([]));
      for (var i = 0; i < 50; i++) {
        final size = tester.view.physicalSize;
        if (size.width > size.height) break;
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 100)),
        );
        await tester.pump();
      }
    }
    final view = tester.view.physicalSize / tester.view.devicePixelRatio;
    DeviceInfo.isPad = view.shortestSide >= 600;
    addTearDown(() => DeviceInfo.isPad = false);
    final dir = Directory.systemTemp.createTempSync('osm_pod_shots');
    addTearDown(() => dir.deleteSync(recursive: true));

    // 絵柄は場で描く（実在の番組の絵は使わない）。
    final art = <String, List<int>>{};
    await tester.runAsync(() async {
      for (final (i, show) in _shows.indexed) {
        art[_artURL(i)] = await _drawArtwork(show.$1, show.$3, i);
      }
      for (final (i, r) in _searchResults.indexed) {
        art[_searchArtURL(i)] = await _drawArtwork(r.$1, r.$3, i + 3);
      }
    });
    ArtworkCache.instance.client = MockClient(
      (request) async => switch (art[request.url.toString()]) {
        final bytes? => http.Response.bytes(bytes, 200),
        null => http.Response('', 404),
      },
    );

    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    late List<Show> shows;
    final h = await bootApp(
      tester,
      dir,
      before: (p) async {
        await noGuides(p);
        await p.setString('osmPod_plan', 'paid');
      },
      seed: (h) async {
        shows = await _seed(h.library);
        final results = [
          for (final (i, r) in _searchResults.indexed)
            {
              ...FakeITunes.result(
                900 + i,
                r.$1,
                'https://example.com/podcasts/search-$i.xml',
                artist: r.$2,
              ),
              'artworkUrl600': _searchArtURL(i),
            },
        ];
        h.itunes.searchResults['英語'] = results;
        h.itunes.top = results.reversed.toList();
        final playing = h.library.episodesOfShow(shows.first.id)[1];
        h.settings.lastPlayingEpisodeAudioURL = playing.audioURL;
        await h.nowPlaying.restoreLastEpisode(h.library, h.settings);
      },
    );
    await tester.pumpWidget(h.app());
    await _settle(tester);
    BuildContext root() => tester.element(find.byType(LibraryScreen));

    // 1. ライブラリ：番組を一つ開いて回を見せる。
    await _tap(tester, shows.first.title);
    await _shot(tester, '01-library');

    // 2. 再生画面（iPad の横は右に出ている）。
    if (!DeviceInfo.isPad || view.width < view.height) {
      final mini = find.text(h.nowPlaying.episode!.title).last;
      await tester.tap(mini, warnIfMissed: false);
      await _settle(tester);
    }
    await _shot(tester, '02-player');
    _popAll(tester);
    await _settle(tester);

    // 3. 番組を探す。
    unawaited(AddShowSheet.open(root()));
    await _settle(tester);
    await _tap(tester, AddShowMethod.inAppSearch.label(ja));
    await tester.enterText(find.byType(EditableText).last, '英語');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await _settle(tester);
    FocusManager.instance.primaryFocus?.unfocus();
    await _settle(tester);
    await tester.ensureVisible(find.text(_searchResults[1].$1).last);
    await _settle(tester);
    await _shot(tester, '03-search');
    _popAll(tester);
    await _settle(tester);

    // 4. フォルダ：全部の番組を閉じて、フォルダの並びを見せる。
    await _tap(tester, shows.first.title);
    await _shot(tester, '04-folders');

    // 5. ライブラリの中を探す。
    await tester.enterText(find.byType(EditableText).first, '哲学');
    await _settle(tester);
    FocusManager.instance.primaryFocus?.unfocus();
    await _settle(tester);
    await _shot(tester, '05-library-search');
  });
}

/// 架空の番組：題、作者、絵の色。
const _shows = [
  ('朝5分のやさしい英会話', 'Morning English Lab', Color(0xFF3B6FD8)),
  ('となりの経済ニュース', 'Weekly Econ Desk', Color(0xFF1F9D8B)),
  ('はじめての哲学さんぽ', 'Philosophy Walk', Color(0xFF7A4FD0)),
  ('週末キャンプ日和', 'Camp Weekend', Color(0xFF3E8E41)),
  ('深夜の映画談義', 'Midnight Cinema Talk', Color(0xFFC0392B)),
  ('まいにち歴史ラジオ', 'Daily History Radio', Color(0xFFB7791F)),
  ('ことばの寄り道', 'Words Detour', Color(0xFFD35486)),
];

const _slugs = [
  'easy-english',
  'econ-news',
  'philosophy-walk',
  'camp-weekend',
  'midnight-cinema',
  'daily-history',
  'words-detour',
];

const _searchResults = [
  ('英語で雑談ラジオ', 'Small Talk English', Color(0xFF2E86C1)),
  ('ビジネス英語の朝ごはん', 'Business English Breakfast', Color(0xFFE67E22)),
  ('英語のニュースをゆっくり', 'Slow English News', Color(0xFF16A085)),
  ('旅する英語フレーズ', 'Travel Phrases', Color(0xFF8E44AD)),
  ('英語でミステリー朗読', 'Mystery Readings', Color(0xFF34495E)),
];

String _artURL(int i) => 'https://example.com/art/$i.png';
String _searchArtURL(int i) => 'https://example.com/search-art/$i.png';

const _episodeTitles = [
  [
    '自己紹介で使える5つの言い回し',
    'カフェで注文するときの英語',
    '道を聞かれたら？',
    '天気の話から始める雑談',
    '「すみません」の使い分け',
    '電話でよく使う表現',
    '旅行で困ったときのひとこと',
    '数字と日付の読み方',
  ],
  [
    '今週の為替と株価',
    '物価はなぜ上がる？',
    '新しいNISAのきほん',
    '円安と私たちの暮らし',
    '決算のニュースの読み方',
    '景気指標をやさしく',
  ],
  ['ソクラテスはなぜ問い続けた？', '「正しさ」ってなんだろう', '自由と責任', '幸せについて考える', 'ことばと世界'],
  ['はじめてのソロキャンプ', '焚き火のコツ', '雨の日のキャンプ', '冬キャンプの装備'],
  ['名作の結末を語ろう', '映画音楽の魅力', '今年のベスト10'],
  ['戦国時代の手紙', '江戸の食べ物', '古代ローマの一日'],
  ['方言のふしぎ', '言い間違いの研究', '外来語の旅'],
];

/// フォルダ：学び（英会話・経済・哲学・歴史・ことば）、趣味（キャンプ・映画）。
Future<List<Show>> _seed(LibraryStore library) async {
  final study = await library.createFolder(
    name: '学び',
    iconName: 'book',
    isPaid: true,
  );
  final hobby = await library.createFolder(
    name: '趣味',
    iconName: 'tent',
    isPaid: true,
  );
  final folderOf = [study, study, study, hobby, hobby, study, study];
  final shows = <Show>[];
  final now = DateTime.now();
  final random = math.Random(7);
  for (final (i, s) in _shows.indexed) {
    final show = (await library.addShow(
      title: s.$1,
      feedURL: 'https://example.com/podcasts/${_slugs[i]}.xml',
      artworkURL: _artURL(i),
      folderId: folderOf[i].id,
      isPaid: true,
    )).show;
    shows.add(show);
    final titles = _episodeTitles[i];
    final inserted = await library.insertEpisodes(show.id, [
      for (final (j, t) in titles.indexed)
        EpisodeDraft(
          title: '#${titles.length - j} $t',
          audioURL: 'https://example.com/audio/${_slugs[i]}/$j.mp3',
          publishedAt: now.subtract(Duration(days: j * 7 + i)),
          summary: '$tについて話します。',
          isNew: j == 0 && i < 3,
        ),
    ]);
    for (final (j, e) in inserted.indexed) {
      e.totalDuration = (18 + random.nextInt(30)) * 60.0 + random.nextInt(60);
      if (j >= titles.length - 3) e.isPlayed = true;
      if (j == 1) e.playbackPosition = e.totalDuration * 0.42;
      if (j == 2 && i == 0) e.isFavorite = true;
    }
    await library.saveEpisodes(inserted);
  }
  return shows;
}

/// 角丸なしの正方形の絵：色の濃淡に、題の頭の2文字。
Future<List<int>> _drawArtwork(String title, Color color, int seed) async {
  const size = 600.0;
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  final rect = const Offset(0, 0) & const Size(size, size);
  final hsl = HSLColor.fromColor(color);
  canvas.drawRect(
    rect,
    Paint()
      ..shader = ui.Gradient.linear(rect.topLeft, rect.bottomRight, [
        hsl.withLightness((hsl.lightness + 0.15).clamp(0, 1)).toColor(),
        hsl.withLightness((hsl.lightness - 0.12).clamp(0, 1)).toColor(),
      ]),
  );
  final circle = Paint()
    ..color = const Color(0xFFFFFFFF).withValues(alpha: 0.12);
  canvas.drawCircle(Offset(size * 0.85, size * 0.2), size * 0.32, circle);
  canvas.drawCircle(Offset(size * 0.1, size * 0.95), size * 0.25, circle);
  final builder =
      ui.ParagraphBuilder(
          ui.ParagraphStyle(textAlign: TextAlign.center, maxLines: 2),
        )
        ..pushStyle(
          ui.TextStyle(
            color: const Color(0xFFFFFFFF),
            fontSize: 120,
            fontWeight: FontWeight.w800,
          ),
        )
        ..addText(title.characters.take(2).toString());
  final paragraph = builder.build()
    ..layout(const ui.ParagraphConstraints(width: size));
  canvas.drawParagraph(paragraph, Offset(0, (size - paragraph.height) / 2));
  final image = await recorder.endRecording().toImage(600, 600);
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  return data!.buffer.asUint8List();
}

Future<void> _tap(WidgetTester tester, String text) async {
  final f = find.text(text);
  await tester.ensureVisible(f.first);
  await tester.pump();
  await tester.tap(f.first, warnIfMissed: false);
  await _settle(tester);
}

void _popAll(WidgetTester tester) => Navigator.of(
  tester.element(find.byType(LibraryScreen)),
  rootNavigator: true,
).popUntil((route) => route.isFirst);

/// 合図を出し、外から撮るあいだ止まる。
Future<void> _shot(WidgetTester tester, String name) async {
  await _settle(tester);
  debugPrint('SHOT|$name');
  await tester.runAsync(() => Future<void>.delayed(const Duration(seconds: 4)));
  await tester.pump();
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 3; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 60)),
    );
    await tester
        .pumpAndSettle(
          const Duration(milliseconds: 50),
          EnginePhase.sendSemanticsUpdate,
          const Duration(seconds: 3),
        )
        .catchError((_) => 0);
  }
}
