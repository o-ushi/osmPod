import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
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

/// 文字を大きくしても、短い題が横の部品に押されて折り返したり、切れたりしないかを、
/// 全画面で調べる（osmStroll の点検と同じ考え方）。本物の書体で測るので、シミュレータで動かす。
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
      ('data-group', const DataManagementGroupPage()),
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
    void visit(RenderObject object) {
      if (object is RenderParagraph && object.hasSize && object.attached) {
        found |= _paragraph(object, screen);
      }
      object.visitChildren(visit);
    }

    for (final renderView in tester.binding.renderViews) {
      visit(renderView);
    }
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
