import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:osm_pod/data/library_store.dart';
import 'package:osm_pod/data/models.dart';
import 'package:osm_pod/data/podcast_search.dart';
import 'package:osm_pod/l10n/app_language.dart';
import 'package:osm_pod/l10n/app_strings.dart';
import 'package:osm_pod/screens/add_show/add_show_sheet.dart';
import 'package:osm_pod/screens/add_show/share_import_sheet.dart';
import 'package:osm_pod/screens/add_show/show_preview_sheet.dart';
import 'package:osm_pod/screens/add_to_folder_sheet.dart';
import 'package:osm_pod/screens/episode_picker_sheet.dart';
import 'package:osm_pod/screens/folder_edit_sheet.dart';
import 'package:osm_pod/screens/library_screen.dart';
import 'package:osm_pod/screens/settings/data_management_page.dart';
import 'package:osm_pod/screens/settings/help_sheet.dart';
import 'package:osm_pod/screens/settings/plan_sheet.dart';
import 'package:osm_pod/screens/settings/playback_options_page.dart';
import 'package:osm_pod/screens/settings/settings_sheet.dart';
import 'package:osm_pod/screens/settings/show_management_page.dart';
import 'package:osm_pod/state/device_info.dart';
import 'package:osm_pod/widgets/fitted_text.dart';
import 'package:osm_pod/widgets/settings_parts.dart';
import 'package:osm_pod/widgets/trailing_row.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

import '../test/support/app_harness.dart';

/// 文字を大きくしても、短い題が横の部品に押されて折り返したり、切れたり、縮んだり、
/// ボタンや別の字にぶつかったりしないかを、全画面で調べる（osmStroll の点検と同じ考え方）。本物の書体で測るので、シミュレータで動かす。
///
/// `flutter test integration_test/text_fit_test.dart -d <シミュレータ>`
/// 見つかったものは `FIT|` で始まる行に出し、画面の絵を `FIT_OUT`（無ければ端末の一時フォルダ）の
/// `text_fit` に置く。`--dart-define=FIT_ALL_SHOTS=true` なら、見つからなくても全画面の絵を残す。
/// 絞り込み: `--dart-define=FIT_LANGS=ja,en`、`FIT_SCALES=1,1.353`、`FIT_SIZES=402x874,375x667`。
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  List<String> option(String value, String fallback) =>
      (value.isEmpty ? fallback : value).split(',');

  final languages = option(
    const String.fromEnvironment('FIT_LANGS'),
    'ja,en,vi',
  );
  // 1.353 は iOS の「さらに大きな文字」を使わない範囲で最大の大きさ（本文 23pt）。
  final scales = [
    for (final s in option(
      const String.fromEnvironment('FIT_SCALES'),
      '1,1.353',
    ))
      double.parse(s),
  ];
  final sizes = [
    for (final s in option(const String.fromEnvironment('FIT_SIZES'), ''))
      if (s.isNotEmpty)
        Size(double.parse(s.split('x')[0]), double.parse(s.split('x')[1])),
  ];

  for (final size in sizes.isEmpty ? <Size?>[null] : sizes) {
    for (final scale in scales) {
      for (final language in languages) {
        final name =
            '${size == null ? 'device' : '${size.width.toInt()}x${size.height.toInt()}'}'
            '-x$scale-$language';
        testWidgets(
          name,
          (tester) => _Audit(tester, name, language, scale, size).run(),
        );
      }
    }
  }
}

class _Audit {
  _Audit(this.tester, this.name, this.language, this.scale, this.size);

  final WidgetTester tester;
  final String name;
  final String language;
  final double scale;
  final Size? size;
  final _seen = <String>{};
  final _findings = <String>[];
  String _screen = '';

  /// はみ出しが出たので、次に調べるときに絵を残す。
  bool _pendingShot = false;
  late final Directory _shots;
  late final Directory _dir;

  AppStrings get s => AppStrings(AppLanguage.fromCode(language)!);

  Future<void> run() async {
    const out = String.fromEnvironment('FIT_OUT');
    _shots = Directory(
      '${out.isEmpty ? Directory.systemTemp.path : out}/text_fit/$name',
    )..createSync(recursive: true);
    _dir = Directory.systemTemp.createTempSync('osm_pod_fit');
    addTearDown(() => _dir.deleteSync(recursive: true));
    if (size case final size?) {
      tester.view.physicalSize = size * tester.view.devicePixelRatio;
      addTearDown(tester.view.resetPhysicalSize);
    }
    final view = tester.view.physicalSize / tester.view.devicePixelRatio;
    DeviceInfo.isPad = view.shortestSide >= 600;
    addTearDown(() => DeviceInfo.isPad = false);
    tester.platformDispatcher.textScaleFactorTestValue = scale;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final original = FlutterError.onError;
    FlutterError.onError = (details) {
      final text = details.exceptionAsString().split('\n').first;
      if (text.contains('Guarded function conflict')) return;
      _record('ERROR', text, '');
      _pendingShot = true;
    };
    try {
      await _visitAll();
    } finally {
      FlutterError.onError = original;
      for (final line in _findings) {
        debugPrint(line);
      }
      debugPrint('FIT-DONE|$name|${_findings.length}');
    }
  }

  Future<Harness> _boot({
    required Future<void> Function(SharedPreferencesAsync p) before,
    Future<void> Function(Harness h)? seed,
  }) async {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    final h = await bootApp(
      tester,
      _dir,
      before: (p) async {
        await before(p);
        await p.setString('appLanguage', language);
      },
      seed: seed,
    );
    await tester.pumpWidget(h.app());
    await _settle();
    return h;
  }

  Future<void> _visitAll() async {
    // スタートアップと使い方（検索の同意は起動時には聞かない）。
    _screen = 'startup';
    await _boot(before: decided);
    await _audit();
    await _tapText(s.startupStart);
    _screen = 'usage';
    await _audit();

    // ライブラリ。長い題の番組と回、子フォルダ、途中まで聴いた回、再生中の回。
    await tester.pumpWidget(const SizedBox());
    late Show longShow;
    final h = await _boot(
      before: noGuides,
      seed: (h) async {
        longShow = await _seed(h.library);
        h.settings.lastPlayingEpisodeAudioURL = 'https://x/long/0.mp3';
        await h.nowPlaying.restoreLastEpisode(h.library, h.settings);
      },
    );
    BuildContext root() => tester.element(find.byType(LibraryScreen));

    _screen = 'library';
    await _audit();
    // 番組を開いて回を見せる。
    await _tapText(longShow.title);
    _screen = 'library-open';
    await _audit();

    // 検索。
    _screen = 'search';
    await tester.enterText(find.byType(EditableText).first, '第');
    await _settle();
    await _audit();
    await tester.enterText(find.byType(EditableText).first, 'zzzz');
    await _settle();
    _screen = 'search-empty';
    await _audit();
    await tester.enterText(find.byType(EditableText).first, '');
    FocusManager.instance.primaryFocus?.unfocus();
    await _settle();

    // 再生画面（iPhone はミニプレーヤーから、iPad は右に出ている）。
    if (!DeviceInfo.isPad) {
      await _sheet('player', () async {
        final mini = find.text(h.nowPlaying.episode!.title).last;
        await tester.tap(mini, warnIfMissed: false);
      }, gesture: true);
    }

    await _sheet('more-menu', () async {
      await tester.tap(find.bySemanticsLabel(s.menuLabel).first);
    }, gesture: true);
    await _sheet('sort', () async {
      await tester.tap(find.bySemanticsLabel(s.sortLabel).first);
    }, gesture: true);
    await _sheet('folder-menu', () async {
      await tester.longPress(find.text(ja.defaultFolderListenLater).first);
    }, gesture: true);

    for (final method in AddShowMethod.values) {
      await _sheet(
        'add-show-${method.name}',
        () => AddShowSheet.open(root()),
        then: () => _tapText(method.label(s)),
      );
    }
    // 検索の同意がまだのとき、検索の中でその場で聞く。
    h.consent.deny();
    await _sheet(
      'add-show-consent',
      () => AddShowSheet.open(root()),
      then: () => _tapText(AddShowMethod.inAppSearch.label(s)),
    );
    h.consent.grant();
    await _sheet(
      'show-preview',
      () => AddShowSheet.open(root()),
      then: () {
        // 試聴の画面は「番組を追加」の中から開く（追加先などを共有するため）。
        final inside = find
            .descendant(
              of: find.byType(AddShowSheet),
              matching: find.byType(Text),
            )
            .first;
        unawaited(
          ShowPreviewSheet.open(
            tester.element(inside),
            const PodcastSearchResult(
              collectionId: 1,
              collectionName: 'とても長い名前のポッドキャスト番組 Very Long Podcast Name',
              artistName: '長い名前の配信者 Publisher With A Long Name',
              feedUrl: 'https://x/preview.xml',
              primaryGenreName: 'Education',
            ),
          ),
        );
      },
    );
    await _sheet(
      'share-import',
      () => ShareImportSheet.open(root(), [
        'https://example.com/a/very/long/path/to/the/podcast/feed.xml',
        'https://example.com/b.xml',
      ]),
    );
    await _sheet('folder-new', () => FolderEditSheet.open(root()));
    await _sheet('episode-picker', () => EpisodePickerSheet.openAll(root()));
    await _sheet(
      'add-to-folder',
      () => AddToFolderSheet.open(
        root(),
        h.library.episodesOfShow(longShow.id).take(2).toList(),
      ),
    );
    await _sheet('settings', () => SettingsSheet.open(root()), expand: true);
    for (final (page, widget) in <(String, Widget)>[
      ('playback-options', const PlaybackOptionsPage()),
      ('shake', const ShakeRewindPage()),
      ('autoplay-excluded', const AutoPlayExcludedShowsPage()),
      ('cloud', const CloudSyncPage()),
      ('data', const DataManagementPage()),
      ('show-management', const ShowManagementPage()),
    ]) {
      await _sheet(
        'settings/$page',
        () => SettingsSheet.open(root()),
        then: () => _push(widget),
      );
    }
    // 自動再生をオンにすると出る行も見る。
    h.settings.autoPlayEnabled = true;
    await _sheet(
      'settings/playback-options-autoplay',
      () => SettingsSheet.open(root()),
      then: () => _push(const PlaybackOptionsPage()),
    );
    await _sheet('help', () => HelpSheet.open(root()), expand: true);
    await _sheet('plan', () => PlanSheet.open(root()));
  }

  /// シートの中の次の画面を開く（閉じるまで待たない）。
  void _push(Widget page) => unawaited(
    pushSheetPage(tester.element(find.byType(SheetPage).last), page),
  );

  /// 長い題の番組・回と、子フォルダを入れる。
  Future<Show> _seed(LibraryStore library) async {
    final folders = library.rootFolders;
    final later = folders[1];
    final long = (await library.addShow(
      title: 'とても長い名前のポッドキャスト番組・毎週更新 A Very Long Podcast Title',
      feedURL: 'https://x/long.xml',
      folderId: later.id,
      isPaid: true,
    )).show;
    await library.insertEpisodes(long.id, [
      for (var i = 0; i < 12; i++)
        EpisodeDraft(
          title: i.isEven
              ? '第${i + 1}回 とても長いエピソードの題名がここに入ります Episode title'
              : '第${i + 1}回 短い回',
          audioURL: 'https://x/long/$i.mp3',
          publishedAt: DateTime.utc(2025, 12, 12 - i),
          summary: '概要の文章。' * 20,
          isNew: i == 0,
        ),
    ]);
    final e = library.episodesOfShow(long.id)[1];
    e.playbackPosition = 1200;
    await library.saveEpisode(e);
    final sub = await library.createFolder(
      name: 'とても長い名前の子フォルダ Long Subfolder Name',
      parentId: later.id,
      isPaid: true,
    );
    final short = (await library.addShow(
      title: '番組',
      feedURL: 'https://x/short.xml',
      folderId: sub.id,
      isPaid: true,
    )).show;
    await library.insertEpisodes(short.id, [
      EpisodeDraft(title: '回', audioURL: 'https://x/short/0.mp3'),
    ]);
    return long;
  }

  Future<void> _tapText(String text) async {
    final f = find.text(text);
    if (f.evaluate().isEmpty) {
      _record('MISSING', text, 'タップ先が見つからない');
      return;
    }
    await tester.ensureVisible(f.first);
    await tester.pump();
    await tester.tap(f.first, warnIfMissed: false);
    await _settle();
  }

  /// シートを開いて調べ、閉じる。[expand] なら、開閉の行をすべて開く。
  Future<void> _sheet(
    String screen,
    FutureOr<void> Function() open, {
    bool expand = false,
    bool gesture = false,
    FutureOr<void> Function()? then,
  }) async {
    _screen = screen;
    final navigator = Navigator.of(
      tester.element(find.byType(LibraryScreen)),
      rootNavigator: true,
    );
    // 押す・長押しは終わるまで待つ。シートを開く関数は閉じるまで終わらないので待たない。
    if (gesture) {
      await open();
    } else {
      unawaited(Future.sync(open));
    }
    await _settle();
    if (then != null) {
      await then();
      await _settle();
    }
    if (expand) {
      // 開いた行の中に別の開閉の行があることもあるので、数を毎回数え直す。
      for (var i = 0; i < 20; i++) {
        final rows = find.byType(DisclosureRow);
        if (i >= rows.evaluate().length) break;
        // 送ると一覧の外の行は作り直されるので、行そのものを掴んでから送る。
        final element = rows.evaluate().elementAt(i);
        final row = find.byElementPredicate((e) => e == element);
        await _scrollTo(row);
        if (!element.mounted) continue;
        final title = find.descendant(of: row, matching: find.byType(Text));
        if (title.evaluate().isEmpty) continue;
        await tester.tap(title.first, warnIfMissed: false);
        await _settle();
      }
    }
    await _audit();
    navigator.popUntil((route) => route.isFirst);
    await _settle();
  }

  Future<void> _scrollTo(Finder finder) async {
    try {
      await Scrollable.ensureVisible(tester.element(finder), alignment: 0.3);
    } on Object {
      // 送れない画面ならそのまま。
    }
    await tester.pump();
  }

  Future<void> _settle() async {
    for (var i = 0; i < 3; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 30)),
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

  /// 今いちばん上の画面を、下まで送りながら調べる。
  Future<void> _audit() async {
    final scrollables = [
      for (final element in find.byType(Scrollable).evaluate())
        if (ModalRoute.of(element)?.isCurrent ?? true)
          if ((element as StatefulElement).state
              case final ScrollableState state)
            if (state.position.axis == Axis.vertical &&
                state.position.maxScrollExtent > 0)
              state,
    ];
    await _check();
    for (final state in scrollables) {
      final position = state.position;
      while (position.pixels < position.maxScrollExtent - 1) {
        position.jumpTo(
          (position.pixels + position.viewportDimension * 0.6).clamp(
            0,
            position.maxScrollExtent,
          ),
        );
        await tester.pump();
        await _settle();
        await _check();
      }
    }
  }

  Future<void> _check() async {
    final view = tester.view.physicalSize / tester.view.devicePixelRatio;
    final screen = Offset.zero & view;
    var found = false;
    final texts = <(RenderParagraph, Rect)>[];
    final taps = <(RenderBox, Rect)>[];
    void visit(RenderObject object) {
      if (object is RenderParagraph && object.hasSize && object.attached) {
        found |= _paragraph(object, screen);
        if (_visibleRect(object, screen) != null) {
          texts.add((object, _inkRect(object)));
        }
      }
      // 折り返しの印を入れた文が、元の文より狭く測られていないか（狭いと最後の字の右が切れる）。
      if (object is RenderBalancedText &&
          object.hasSize &&
          object.child is RenderParagraph) {
        final plain = (object.child! as RenderParagraph).getMaxIntrinsicWidth(
          double.infinity,
        );
        if (object.naturalWidth < plain - 0.5) {
          found |= _record(
            'NARROW',
            (object.child! as RenderParagraph).text.toPlainText(),
            'marked=${object.naturalWidth.toStringAsFixed(1)} plain=${plain.toStringAsFixed(1)}',
          );
        }
      }
      // ボタン（TapArea と各種 Button）だけ。押せないもの（onTap が null）も場所は取るので数える。
      // 画面の端のスワイプ域やスクロールのような、見えない操作の領域は数えない。
      if (object is RenderSemanticsGestureHandler &&
          object.hasSize &&
          _isButton(object)) {
        if (_visibleRect(object, screen) case final rect?) {
          taps.add((object, rect));
        }
      }
      object.visitChildren(visit);
    }

    for (final renderView in tester.binding.renderViews) {
      visit(renderView);
    }
    found |= _collisions(texts, taps);
    found |= await _statusBar();
    if (found || _pendingShot || const bool.fromEnvironment('FIT_ALL_SHOTS')) {
      await _shot();
    }
    _pendingShot = false;
  }

  bool _paragraph(RenderParagraph paragraph, Rect screen) {
    final creator = paragraph.debugCreator;
    final element = creator is DebugCreator ? creator.element : null;
    final route = element == null ? null : ModalRoute.of(element);
    if (route != null && !route.isCurrent) return false;
    final rect = MatrixUtils.transformRect(
      paragraph.getTransformTo(null),
      Offset.zero & paragraph.size,
    );
    if (rect.isEmpty || !screen.overlaps(rect)) return false;
    // シートやメニューの後ろに隠れた文字は数えない。中心を押したときに届くものだけ。
    final center = rect.center;
    if (screen.contains(center)) {
      final hit = HitTestResult();
      tester.binding.hitTestInView(hit, center, tester.view.viewId);
      final near = <Object>{paragraph};
      for (
        RenderObject? parent = paragraph.parent;
        parent != null && near.length < 15;
      ) {
        near.add(parent);
        parent = parent.parent;
      }
      if (!hit.path.any((entry) => near.contains(entry.target))) return false;
    }
    final text = paragraph.text.toPlainText();
    if (text.trim().isEmpty) return false;
    final chain = element?.debugGetCreatorChain(8) ?? '';
    if (paragraph.parent case final RenderBalancedText balanced) {
      return _balanced(balanced, text, chain);
    }
    final painter = TextPainter(
      text: paragraph.text,
      textDirection: paragraph.textDirection,
      textScaler: paragraph.textScaler,
      maxLines: paragraph.maxLines,
      locale: paragraph.locale,
      strutStyle: paragraph.strutStyle,
      textWidthBasis: paragraph.textWidthBasis,
      textHeightBehavior: paragraph.textHeightBehavior,
    )..layout(maxWidth: paragraph.size.width);
    final lines = painter.computeLineMetrics();
    final natural = paragraph.getMaxIntrinsicWidth(double.infinity);
    var found = false;
    if (paragraph.didExceedMaxLines ||
        natural > paragraph.size.width + 0.5 && lines.length < 2) {
      found |= _record(
        'CUT',
        text,
        'w=${paragraph.size.width.round()} need=${natural.round()} $chain',
      );
    }
    if (lines.length > 1) {
      final beside = _besideWidth(paragraph);
      if (beside > 0 && natural <= paragraph.size.width + beside - 1) {
        found |= _record(
          'SQUEEZE',
          text,
          'lines=${lines.length} w=${paragraph.size.width.round()} '
              'need=${natural.round()} beside=${beside.round()} $chain',
        );
      }
      final last = painter
          .getPositionForOffset(Offset(0, painter.height - 1))
          .offset;
      final tail = text.substring(last.clamp(0, text.length)).trim();
      if (tail.isNotEmpty &&
          tail.runes.length <= 2 &&
          text.runes.length > 4 &&
          text.runes.length <= 40) {
        found |= _record(
          'ORPHAN',
          text,
          'tail="$tail" lines=${lines.length} $chain',
        );
      }
    }
    painter.dispose();
    return found;
  }

  /// いちばん手前に見えている（中心を押すと、最初に自分か自分の中の子に届く）なら画面上の矩形、
  /// そうでなければ null。上に別の行や隠れた画面が重なっているものは数えない。
  Rect? _visibleRect(RenderBox box, Rect screen) {
    final creator = box.debugCreator;
    final element = creator is DebugCreator ? creator.element : null;
    final route = element == null ? null : ModalRoute.of(element);
    if (route != null && !route.isCurrent) return null;
    final rect = MatrixUtils.transformRect(
      box.getTransformTo(null),
      Offset.zero & box.size,
    );
    if (rect.isEmpty || !screen.contains(rect.center)) return null;
    final hit = HitTestResult();
    tester.binding.hitTestInView(hit, rect.center, tester.view.viewId);
    // 字の中の文章のかたまり（TextSpan）は飛ばして、最初の部品を見る。
    final first = hit.path
        .map((e) => e.target)
        .whereType<RenderObject>()
        .firstOrNull;
    if (first == null) return null;
    return identical(first, box) || _isAncestor(box, first) ? rect : null;
  }

  /// 実際に字が描かれている範囲（画面座標）。行ごとの幅を合わせたもの。
  Rect _inkRect(RenderParagraph paragraph) {
    final painter = TextPainter(
      text: paragraph.text,
      textDirection: paragraph.textDirection,
      textAlign: paragraph.textAlign,
      textScaler: paragraph.textScaler,
      maxLines: paragraph.maxLines,
      ellipsis: paragraph.overflow == TextOverflow.ellipsis ? '…' : null,
      locale: paragraph.locale,
      strutStyle: paragraph.strutStyle,
      textWidthBasis: paragraph.textWidthBasis,
      textHeightBehavior: paragraph.textHeightBehavior,
    )..layout(minWidth: paragraph.size.width, maxWidth: paragraph.size.width);
    Rect? ink;
    var top = 0.0;
    for (final line in painter.computeLineMetrics()) {
      final r = Rect.fromLTWH(line.left, top, line.width, line.height);
      ink = ink == null ? r : ink.expandToInclude(r);
      top += line.height;
    }
    painter.dispose();
    final local = (ink ?? Rect.zero).intersect(Offset.zero & paragraph.size);
    return MatrixUtils.transformRect(paragraph.getTransformTo(null), local);
  }

  /// 字がスクロールの中にあって、先頭からずれているか、表示域の下半分にある（下に浮いた部品へ
  /// 続けてスクロールできる）なら true。
  bool _scrolledUnder(RenderBox paragraph, Rect ink) {
    final creator = paragraph.debugCreator;
    if (creator is! DebugCreator) return false;
    // 横に送る列（フォルダの丸ボタンなど）の中でも、縦のスクロールでもぐることがある。
    final state = Scrollable.maybeOf(creator.element, axis: Axis.vertical);
    if (state == null) return false;
    final position = state.position;
    if (!position.hasContentDimensions || position.maxScrollExtent <= 0) {
      return false;
    }
    if (position.pixels > position.minScrollExtent + 0.5) return true;
    final box = state.context.findRenderObject();
    if (box is! RenderBox || !box.hasSize) return false;
    final view = MatrixUtils.transformRect(
      box.getTransformTo(null),
      Offset.zero & box.size,
    );
    return ink.center.dy > view.center.dy;
  }

  bool _sameScrollable(RenderObject a, RenderObject b) {
    ScrollableState? of(RenderObject o) {
      final c = o.debugCreator;
      return c is DebugCreator
          ? Scrollable.maybeOf(c.element, axis: Axis.vertical)
          : null;
    }

    final sa = of(a);
    return sa != null && identical(sa, of(b));
  }

  bool _isButton(RenderObject object) {
    final creator = object.debugCreator;
    if (creator is! DebugCreator) return false;
    var found = false;
    var depth = 0;
    creator.element.visitAncestorElements((e) {
      final type = e.widget.runtimeType.toString();
      if (type == 'TapArea' || type.endsWith('Button')) found = true;
      return !found && ++depth < 6;
    });
    return found;
  }

  bool _isAncestor(RenderObject ancestor, RenderObject child) {
    for (RenderObject? p = child.parent; p != null; p = p.parent) {
      if (identical(p, ancestor)) return true;
    }
    return false;
  }

  /// 字がボタンや別の字に重なる・くっつく（横に [gap] 未満）ものを拾う。
  bool _collisions(
    List<(RenderParagraph, Rect)> texts,
    List<(RenderBox, Rect)> taps,
  ) {
    const gap = 4.0;
    var found = false;
    bool sameRow(Rect a, Rect b) {
      final overlap = math.min(a.bottom, b.bottom) - math.max(a.top, b.top);
      return overlap > math.min(a.height, b.height) * 0.5;
    }

    double hGap(Rect a, Rect b) =>
        math.max(a.left, b.left) - math.min(a.right, b.right);

    String describe(RenderObject o) {
      final c = o.debugCreator;
      return c is DebugCreator ? c.element.debugGetCreatorChain(6) : '$o';
    }

    for (final (paragraph, ink) in texts) {
      if (ink.isEmpty) continue;
      final text = paragraph.text.toPlainText().trim();
      if (text.isEmpty) continue;
      // 画面全体の倍率（端末の画素の比）を除いた、文字だけの縮み。
      RenderObject root = paragraph;
      for (var p = root.parent; p != null && p is! RenderView; p = p.parent) {
        root = p;
      }
      final scale =
          paragraph.getTransformTo(null).getMaxScaleOnAxis() /
          root.getTransformTo(null).getMaxScaleOnAxis();
      if (scale < 0.98) {
        found |= _record(
          'SHRUNK',
          text,
          'scale=${scale.toStringAsFixed(2)} ${describe(paragraph)}',
        );
      }
      final scrolled = _scrolledUnder(paragraph, ink);
      // スクロールの外に浮いている部品（題、閉じるボタン、ミニプレーヤー）の下へ、
      // 動いている途中のものがもぐるのは正常。どちらかがそうなら数えない。
      bool passing(RenderBox other, Rect rect) =>
          (scrolled || _scrolledUnder(other, rect)) &&
          !_sameScrollable(paragraph, other);
      for (final (button, rect) in taps) {
        if (_isAncestor(button, paragraph)) continue;
        if (passing(button, rect)) continue;
        if (rect.contains(ink.center)) continue;
        final g = hGap(ink, rect);
        if (ink.overlaps(rect) || (sameRow(ink, rect) && g < gap)) {
          found |= _record(
            'COLLIDE',
            text,
            'gap=${g.toStringAsFixed(1)} text=${_fmt(ink)} button=${_fmt(rect)} '
                '${describe(paragraph)} | ${describe(button)}',
          );
        }
      }
      for (final (other, rect) in texts) {
        if (identical(other, paragraph) || rect.isEmpty) continue;
        if (passing(other, rect)) continue;
        if (identical(other.parent, paragraph.parent)) continue;
        final otherText = other.text.toPlainText().trim();
        if (otherText.isEmpty) continue;
        // 同じ組を2回数えないように、片方の順でだけ見る。
        if (ink.left > rect.left ||
            (ink.left == rect.left && ink.top >= rect.top)) {
          continue;
        }
        final g = hGap(ink, rect);
        final overlap = ink.intersect(rect);
        if ((!overlap.isEmpty && overlap.width > 1 && overlap.height > 1) ||
            (sameRow(ink, rect) && g >= 0 && g < gap)) {
          found |= _record(
            'COLLIDE',
            '$text ↔ $otherText',
            'gap=${g.toStringAsFixed(1)} a=${_fmt(ink)} b=${_fmt(rect)} '
                '${describe(paragraph)}',
          );
        }
      }
    }
    return found;
  }

  /// ステータスバーの字の色（アプリが選んだ白か黒）が、その下に描かれている地の色に溶けていないか。
  /// 時計と電池の場所の地を絵から測り、字との明るさの比（WCAG）が 3 未満なら拾う。
  /// 上に帯が無く右に列がある端末（iPhone Duo）は、右の列の上を見る。
  Future<bool> _statusBar() async {
    final style = SystemChrome.latestStyle;
    final binding = tester.binding;
    final dpr = tester.view.devicePixelRatio;
    final view = tester.view.physicalSize / dpr;
    final top = binding.platformDispatcher.views.first.padding.top / dpr;
    final right = binding.platformDispatcher.views.first.padding.right / dpr;
    if (style == null) return false;
    final areas = top > 0
        ? [
            Rect.fromLTWH(20, 0, 90, top),
            Rect.fromLTWH(view.width - 110, 0, 90, top),
          ]
        : right > 0
        ? [Rect.fromLTWH(view.width - right, 0, right, 70)]
        : <Rect>[];
    if (areas.isEmpty) return false;
    final layer = binding.renderViews.first.debugLayer! as OffsetLayer;
    final data = await tester.runAsync(() async {
      final image = await layer.toImage(
        Offset.zero & tester.view.physicalSize,
        pixelRatio: 1 / dpr,
      );
      final bytes = await image.toByteData();
      final w = image.width;
      image.dispose();
      return (bytes!, w);
    });
    final (bytes, width) = data!;
    double channel(int v) {
      final c = v / 255;
      return c <= 0.03928
          ? c / 12.92
          : math.pow((c + 0.055) / 1.055, 2.4) * 1.0;
    }

    // iOS は statusBarBrightness が暗い（＝地が暗い）と字が白になる。
    final lightText = style.statusBarBrightness == Brightness.dark;
    var found = false;
    for (final area in areas) {
      var sum = 0.0;
      var n = 0;
      for (var y = area.top.floor(); y < area.bottom.floor(); y++) {
        for (var x = area.left.floor(); x < area.right.floor(); x++) {
          if (x < 0 || x >= width) continue;
          final i = (y * width + x) * 4;
          if (i + 3 >= bytes.lengthInBytes) continue;
          final l =
              0.2126 * channel(bytes.getUint8(i)) +
              0.7152 * channel(bytes.getUint8(i + 1)) +
              0.0722 * channel(bytes.getUint8(i + 2));
          sum += l;
          n++;
        }
      }
      if (n == 0) continue;
      final bg = sum / n;
      final contrast = lightText ? 1.05 / (bg + 0.05) : (bg + 0.05) / 0.05;
      if (contrast < 3) {
        found |= _record(
          'STATUSBAR',
          lightText ? 'white' : 'black',
          'contrast=${contrast.toStringAsFixed(2)} background=${bg.toStringAsFixed(2)} area=${_fmt(area)}',
        );
      }
    }
    return found;
  }

  String _fmt(Rect r) =>
      '${r.left.round()},${r.top.round()},${r.width.round()}x${r.height.round()}';

  bool _balanced(RenderBalancedText box, String text, String chain) {
    final lines = box.lines;
    final width = box.constraints.maxWidth;
    final natural = box.naturalWidth;
    var found = false;
    if (box.didExceedMaxLines) {
      found |= _record(
        'CUT',
        text,
        'w=${width.round()} need=${natural.round()} $chain',
      );
    }
    if (lines.length > 1) {
      final beside = _besideWidth(box);
      if (beside > 0 && natural <= width + beside - 1) {
        found |= _record(
          'SQUEEZE',
          text,
          'lines=${lines.length} w=${width.round()} need=${natural.round()} '
              'beside=${beside.round()} $chain',
        );
      }
      final tail = lines.last;
      // BalancedText は語の切れ目でしか折り返さないので、2文字の語（「更新」）は残ってよい。
      // 1文字だけ残るものを拾う。
      if (tail.runes.length <= 1 &&
          text.runes.length > 4 &&
          text.runes.length <= 40) {
        found |= _record(
          'ORPHAN',
          text,
          'tail="$tail" lines=${lines.length} $chain',
        );
      }
    }
    return found;
  }

  /// 文字より右に並んだ部品の幅の合計。横並びの親をたどる。
  double _besideWidth(RenderBox box) {
    var total = 0.0;
    RenderObject child = box;
    var parent = child.parent;
    for (var depth = 0; parent != null && depth < 12; depth++) {
      if (parent is RenderFlex &&
          parent.direction == Axis.horizontal &&
          child is RenderBox) {
        for (
          var next = parent.childAfter(child);
          next != null;
          next = parent.childAfter(next)
        ) {
          // 「›」のような小さな印は次の行へ回せないので数えない（TrailingRow と同じ決まり）。
          if (next.hasSize && next.size.width >= TrailingRow.minWrappingWidth) {
            total += next.size.width;
          }
        }
        // いちばん近い横並びだけを見る。その外の横並び（2列の升の隣の升など）は、
        // 文字を押している部品ではない。
        break;
      }
      if (parent is RenderTrailingRow &&
          !parent.isWrapped &&
          child is RenderBox) {
        final trailing = parent.trailing;
        if (trailing != child && trailing.hasSize) {
          total += trailing.size.width;
        }
      }
      child = parent;
      parent = child.parent;
    }
    return total;
  }

  bool _record(String kind, String text, String detail) {
    final short = text.replaceAll('\n', '⏎');
    final key = '$kind|$_screen|$short';
    if (!_seen.add(key)) return false;
    _findings.add('FIT|$name|$kind|$_screen|$short|$detail');
    return true;
  }

  Future<void> _shot() async {
    final layer = tester.binding.renderViews.first.debugLayer! as OffsetLayer;
    final bytes = await tester.runAsync(() async {
      final image = await layer.toImage(
        Offset.zero & tester.view.physicalSize,
        pixelRatio: 2 / tester.view.devicePixelRatio,
      );
      return (await image.toByteData(format: ui.ImageByteFormat.png))!.buffer
          .asUint8List();
    });
    final safe = _screen.replaceAll(RegExp(r'[^A-Za-z0-9_\-]'), '_');
    var n = 0;
    File file() => File('${_shots.path}/$safe-$n.png');
    while (file().existsSync()) {
      n++;
    }
    file().writeAsBytesSync(bytes!);
  }
}
