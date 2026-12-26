import 'dart:async';

import 'package:cupertino_ui/cupertino_ui.dart';

import '../../data/feed_parser.dart';
import '../../data/library_actions.dart';
import '../../data/library_store.dart';
import '../../data/models.dart';
import '../../data/plan_limits.dart';
import '../../data/podcast_search.dart';
import '../../data/show_registration.dart';
import '../../l10n/app_strings.dart';
import '../../settings/app_settings.dart';
import '../../settings/language_settings.dart';
import '../../settings/plan_store.dart';
import '../../state/notifier_scope.dart';
import '../../state/show_services.dart';
import '../../theme/app_palette.dart';
import '../../theme/app_text.dart';
import '../../widgets/fitted_text.dart';
import '../../widgets/feedback.dart';
import '../../widgets/keyboard.dart';
import '../../widgets/osm_surface.dart';
import '../../widgets/sf_symbol.dart';
import '../../widgets/sheet.dart';
import '../../widgets/sheet_close_button.dart';
import '../../widgets/subpage.dart';
import '../../widgets/tap_area.dart';
import '../folder_edit_sheet.dart';
import 'google_ai_tab.dart';
import 'local_files_tab.dart';
import 'rss_tab.dart';
import 'search_tab.dart';

/// 追加の方法（Swift `AddShowMethod`）。
enum AddShowMethod {
  inAppSearch('magnifyingglass', Color(0xFF3D5993)),
  googleAI('sparkles', Color(0xFF8E5CE6)),
  directRSS('dot.radiowaves.left.and.right', Color(0xFFFF9F0A)),
  localFiles('folder', Color(0xFF30B0C7));

  const AddShowMethod(this.symbol, this.color);

  final String symbol;
  final Color color;

  String label(AppStrings s) => switch (this) {
    inAppSearch => s.addShowMethodInApp,
    googleAI => s.addShowMethodGoogleAI,
    directRSS => s.addShowMethodDirectRSS,
    localFiles => s.addShowMethodLocalFiles,
  };
}

/// 番組を追加する画面（Swift `AddShowView`）。
///
/// 利用者の指示で、Swift より手数を減らしている:
/// - 登録先フォルダを画面の上で選ぶ。全部の方法が同じ登録先を使う。フォルダの見出しから開くと、そのフォルダが入っている。
/// - 登録先の並びの先頭に「新しいフォルダ」。作ったらそのまま登録先になる。
/// - 追加しても閉じない。下に「追加しました」と出し、続けて追加できる。検索結果の ＋ で、プレビューを開かずに追加できる。
class AddShowSheet extends StatefulWidget {
  const AddShowSheet({super.key, this.initialFolderId, this.controller});

  final int? initialFolderId;
  final ScrollController? controller;

  /// [folder] を渡すと、そこが登録先に入った状態で開く。
  static Future<void> open(BuildContext context, {Folder? folder}) =>
      pushSheet<void>(
        context,
        (_, controller) =>
            AddShowSheet(initialFolderId: folder?.id, controller: controller),
      );

  @override
  State<AddShowSheet> createState() => _AddShowSheetState();
}

class _AddShowSheetState extends State<AddShowSheet> {
  late final AddShowSession _session;
  AddShowMethod _method = AddShowMethod.inAppSearch;
  final _visited = <AddShowMethod>{AddShowMethod.inAppSearch};
  final _rssText = TextEditingController();
  String? _toast;
  Timer? _toastTimer;

  @override
  void initState() {
    super.initState();
    final store = NotifierScope.read<LibraryStore>(context);
    _session = AddShowSession(
      store: store,
      services: NotifierScope.read<ShowServices>(context),
      // 既定は Swift と同じく、並びで最初のルートフォルダ。
      folderId: widget.initialFolderId ?? store.rootFolders.firstOrNull?.id,
      onToast: _showToast,
    );
  }

  @override
  void dispose() {
    _toastTimer?.cancel();
    _rssText.dispose();
    _session.dispose();
    super.dispose();
  }

  void _showToast(String message) {
    if (!mounted) return;
    _toastTimer?.cancel();
    setState(() => _toast = message);
    _toastTimer = Timer(const Duration(milliseconds: 2600), () {
      if (mounted) setState(() => _toast = null);
    });
  }

  void _select(AddShowMethod method) {
    if (method == _method) return;
    provideFeedback(context);
    dismissKeyboard();
    setState(() {
      _method = method;
      _visited.add(method);
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = NotifierScope.of<LanguageSettings>(context).strings;
    return NotifierScope<AddShowSession>(
      notifier: _session,
      child: Stack(
        children: [
          OsmSubpageScaffold(
            title: s.addShow,
            leading: SheetCloseButton(
              semanticLabel: s.close,
              onTap: () => Navigator.of(context).pop(),
            ),
            body: ListView(
              controller: widget.controller,
              padding: const EdgeInsets.only(top: 4, bottom: 120),
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              children: [
                const TargetFolderBar(),
                _MethodGrid(selected: _method, onSelect: _select),
                for (final method in AddShowMethod.values)
                  if (_visited.contains(method))
                    Visibility(
                      visible: method == _method,
                      maintainState: true,
                      child: switch (method) {
                        AddShowMethod.inAppSearch => const SearchTab(),
                        AddShowMethod.googleAI => GoogleAITab(
                          onPasteURL: (url) {
                            _rssText.text = url;
                            _select(AddShowMethod.directRSS);
                          },
                        ),
                        AddShowMethod.directRSS => RssTab(feedURL: _rssText),
                        AddShowMethod.localFiles => const LocalFilesTab(),
                      },
                    ),
              ],
            ),
          ),
          Positioned(
            left: 20,
            right: 20,
            bottom: MediaQuery.paddingOf(context).bottom + 24,
            child: IgnorePointer(
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 220),
                child: _toast == null
                    ? const SizedBox.shrink()
                    : AddedToast(key: ValueKey(_toast), message: _toast!),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// この画面の登録先と、追加の結果の知らせ。各方法の部品はここを通して登録する。
class AddShowSession extends ChangeNotifier {
  AddShowSession({
    required this.store,
    required this.services,
    required this._folderId,
    required this._onToast,
  }) {
    store.addListener(_onStoreChanged);
  }

  final LibraryStore store;
  final ShowServices services;
  final void Function(String) _onToast;

  late final registration = ShowRegistration(
    store: store,
    fetcher: services.fetcher,
  );

  int? get folderId => _folderId;
  int? _folderId;

  Folder? get folder => _folderId == null ? null : store.folder(_folderId!);

  set folderId(int? value) {
    if (value == _folderId) return;
    _folderId = value;
    notifyListeners();
  }

  /// 追加中の項目（検索結果の feedURL など）。
  final _busy = <String>{};
  bool isBusy(String key) => _busy.contains(key);

  Set<String> get knownFeedURLs => store.existingFeedURLs;

  bool isRegistered(String? feedURL) => registration.isRegistered(feedURL);

  void _onStoreChanged() {
    // 登録先が消されたら外す。
    if (_folderId != null && store.folder(_folderId!) == null) {
      _folderId = null;
    }
    notifyListeners();
  }

  @override
  void dispose() {
    store.removeListener(_onStoreChanged);
    super.dispose();
  }

  void toast(String message) => _onToast(message);

  /// 1件を登録する。終わったら「追加しました」を出す。失敗は警告で知らせ、null を返す。
  Future<Show?> register(
    BuildContext context, {
    required String busyKey,
    required Future<({Show show, bool created})> Function(
      int? folderId,
      bool isPaid,
      AppStrings strings,
    )
    action,
  }) async {
    if (_busy.contains(busyKey)) return null;
    final s = NotifierScope.read<LanguageSettings>(context).strings;
    final isPaid = NotifierScope.read<PlanStore>(context).isPaid;
    _busy.add(busyKey);
    notifyListeners();
    Object? failure;
    Show? added;
    try {
      final result = await action(_folderId, isPaid, s);
      added = result.show;
    } on Object catch (error) {
      failure = error;
    } finally {
      _busy.remove(busyKey);
      notifyListeners();
    }
    if (added != null) {
      if (context.mounted) provideFeedback(context);
      toast(s.addShowAdded(added.title, folder?.name));
      return added;
    }
    // 回り続ける輪を止めてから知らせる。
    if (context.mounted) {
      await showMessage(
        context,
        title: s.error,
        message: describeAddShowError(failure!, s),
      );
    }
    return null;
  }
}

/// 番組追加の失敗を、画面に出す文にする。
String describeAddShowError(Object error, AppStrings s) => switch (error) {
  InvalidFeedURL() => s.invalidURLError,
  FeedParseException() => error.message(s),
  SearchConsentRequired() => s.privacy.consentRequiredMessage,
  PlanLimitExceeded(kind: PlanLimitKind.showRegistration) =>
    s.showRegistrationLimitReached,
  PlanLimitExceeded() => s.folderCreationLimitReached,
  _ => '$error',
};

/// 登録先フォルダ。横に並べ、先頭に「新しいフォルダ」（フォルダが多くても隠れないように）。
class TargetFolderBar extends StatelessWidget {
  const TargetFolderBar({super.key});

  @override
  Widget build(BuildContext context) {
    final s = NotifierScope.of<LanguageSettings>(context).strings;
    final store = NotifierScope.of<LibraryStore>(context);
    final settings = NotifierScope.of<AppSettings>(context);
    final session = NotifierScope.of<AddShowSession>(context);
    final items = store.flattenedFolders(settings);
    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(22, 4, 22, 10),
            child: Text(
              s.targetFolder,
              style: AppText.headline.copyWith(color: AppPalette.primaryText),
            ),
          ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            child: Row(
              spacing: 8,
              children: [
                FolderChip(
                  key: const ValueKey('targetFolder-new'),
                  label: s.addShowNewFolder,
                  symbol: 'plus',
                  color: AppPalette.accent,
                  isSelected: false,
                  isOutlined: true,
                  onTap: () async {
                    final created = await FolderEditSheet.open(context);
                    if (created != null) session.folderId = created.id;
                  },
                ),
                for (final item in items)
                  FolderChip(
                    key: ValueKey('targetFolder-${item.folder.id}'),
                    label: item.depth == 0
                        ? item.folder.name
                        : store.displayPath(item.folder),
                    symbol: item.folder.iconName,
                    color: AppPalette.folderTint(item.folder.iconName),
                    isSelected: session.folderId == item.folder.id,
                    onTap: () {
                      provideFeedback(context);
                      session.folderId = item.folder.id;
                    },
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// 丸い札（登録先フォルダやムード）。選ぶと色で塗る。
class FolderChip extends StatelessWidget {
  const FolderChip({
    super.key,
    required this.label,
    required this.symbol,
    required this.color,
    required this.isSelected,
    required this.onTap,
    this.isOutlined = false,
  });

  final String label;
  final String symbol;
  final Color color;
  final bool isSelected;
  final bool isOutlined;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final foreground = isSelected
        ? AppPalette.onAccent
        : AppPalette.primaryText;
    return TapArea(
      onTap: onTap,
      semanticLabel: label,
      isSelected: isSelected,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        constraints: const BoxConstraints(maxWidth: 240),
        padding: const EdgeInsets.fromLTRB(8, 7, 14, 7),
        decoration: ShapeDecoration(
          gradient: isSelected ? shadedGradient(color) : null,
          color: isSelected ? null : AppPalette.surface,
          shape: StadiumBorder(
            side: isOutlined
                ? BorderSide(color: color.withValues(alpha: 0.5), width: 1.2)
                : BorderSide.none,
          ),
          shadows: [
            BoxShadow(
              color: (isSelected ? color : AppPalette.primaryText).withValues(
                alpha: isSelected ? 0.28 : 0.06,
              ),
              blurRadius: isSelected ? 10 : 6,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 7,
          children: [
            Container(
              width: 26,
              height: 26,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: isSelected
                    ? AppPalette.onAccent.withValues(alpha: 0.22)
                    : color.withValues(alpha: 0.14),
              ),
              alignment: Alignment.center,
              child: SfSymbol(
                symbol,
                size: 13,
                weight: SfWeight.semibold,
                color: isSelected ? AppPalette.onAccent : color,
              ),
            ),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppText.subheadline.semibold.copyWith(color: foreground),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 追加の方法を選ぶ2×2のタイル。
class _MethodGrid extends StatelessWidget {
  const _MethodGrid({required this.selected, required this.onSelect});

  final AddShowMethod selected;
  final ValueChanged<AddShowMethod> onSelect;

  @override
  Widget build(BuildContext context) {
    final s = NotifierScope.of<LanguageSettings>(context).strings;
    Widget tile(AddShowMethod m) => Expanded(
      child: _MethodTile(
        method: m,
        label: m.label(s),
        isSelected: m == selected,
        onTap: () => onSelect(m),
      ),
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(6, 0, 6, 10),
            child: Text(
              s.addShowMethodSection,
              style: AppText.headline.copyWith(color: AppPalette.primaryText),
            ),
          ),
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 10,
              children: [
                tile(AddShowMethod.inAppSearch),
                tile(AddShowMethod.googleAI),
              ],
            ),
          ),
          const SizedBox(height: 10),
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 10,
              children: [
                tile(AddShowMethod.directRSS),
                tile(AddShowMethod.localFiles),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MethodTile extends StatelessWidget {
  const _MethodTile({
    required this.method,
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  final AddShowMethod method;
  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  TextStyle get style =>
      AppText.subheadline.semibold.copyWith(color: AppPalette.primaryText);

  @override
  Widget build(BuildContext context) => TapArea(
    onTap: onTap,
    semanticLabel: label,
    isSelected: isSelected,
    child: AnimatedContainer(
      duration: const Duration(milliseconds: 160),
      padding: const EdgeInsets.all(12),
      decoration: ShapeDecoration(
        color: isSelected ? AppPalette.selectedSurface : AppPalette.surface,
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(18),
          side: isSelected
              ? BorderSide(color: method.color, width: 1.6)
              : BorderSide.none,
        ),
        shadows: const [
          BoxShadow(
            color: Color(0x0F1B3A4B),
            blurRadius: 10,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        spacing: 10,
        children: [
          GradientBadge(symbol: method.symbol, color: method.color, size: 34),
          Expanded(
            // 2行になるときは行の長さをそろえ、日本語は語の切れ目でだけ折り返す
            // （「Google AIで探／す」「読み込／む」にしない）。
            child: BalancedText(label, style: style),
          ),
        ],
      ),
    ),
  );
}

/// 「追加しました」の知らせ。
class AddedToast extends StatelessWidget {
  const AddedToast({super.key, required this.message});

  final String message;

  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: ShapeDecoration(
        color: AppPalette.primaryText.withValues(alpha: 0.92),
        shape: const StadiumBorder(),
        shadows: const [
          BoxShadow(
            color: Color(0x331B3A4B),
            blurRadius: 16,
            offset: Offset(0, 6),
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 10,
        children: [
          const SfSymbol(
            'checkmark.circle.fill',
            size: 18,
            color: AppPalette.newIndicator,
          ),
          Flexible(
            child: Text(
              message,
              style: AppText.subheadline.semibold.copyWith(
                color: AppPalette.onAccent,
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

/// 各方法の中の白いカード（見出しと注記つき）。`OsmSettingsSection` と同じ形で、中身を自由に置く。
class AddShowCard extends StatelessWidget {
  const AddShowCard({
    super.key,
    required this.child,
    this.header,
    this.headerSymbol,
    this.footer,
    this.padding = const EdgeInsets.all(16),
  });

  final String? header;
  final String? headerSymbol;
  final String? footer;
  final Widget child;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 0, 16, 22),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (header != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(6, 0, 6, 10),
            child: Row(
              spacing: 6,
              children: [
                if (headerSymbol case final symbol?)
                  SfSymbol(
                    symbol,
                    size: 15,
                    weight: SfWeight.semibold,
                    color: AppPalette.accent,
                  ),
                Expanded(
                  child: BalancedText(
                    header!,
                    style: AppText.headline.copyWith(
                      color: AppPalette.primaryText,
                    ),
                  ),
                ),
              ],
            ),
          ),
        OsmSurface(
          child: Padding(padding: padding, child: child),
        ),
        if (footer != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(6, 9, 6, 0),
            child: noteText(
              footer!,
              style: AppText.footnote.copyWith(color: AppPalette.secondaryText),
            ),
          ),
      ],
    ),
  );
}

/// 動いていることを示す小さな輪。
class Spinner extends StatelessWidget {
  const Spinner({super.key, this.radius = 10});

  final double radius;

  @override
  Widget build(BuildContext context) =>
      CupertinoActivityIndicator(radius: radius);
}
