import 'package:cupertino_ui/cupertino_ui.dart';

import '../../data/feed_parser.dart';
import '../../data/models.dart';
import '../../settings/language_settings.dart';
import '../../settings/plan_store.dart';
import '../../state/notifier_scope.dart';
import '../../theme/app_palette.dart';
import '../../theme/app_text.dart';
import '../../widgets/feedback.dart';
import '../../widgets/sf_symbol.dart';
import '../../widgets/sheet.dart';
import '../../widgets/subpage.dart';
import '../../widgets/tap_area.dart';
import 'add_show_sheet.dart';

/// 複数の RSS URL を選んで登録する一覧。Google AI のクリップボード取り込みと、共有からの取り込みが使う
/// （Swift では `PodcastDiscoveryAIView` と `ShareImportSheet` に同じ処理が2つあった）。
///
/// 番組名を出すために各 URL へ接続する。[confirmBeforeFetch] なら、その前に接続先を見せて確認する
/// （Google AI。共有は利用者が自分で送ってきたので確認しない。Swift と同じ）。
class FeedURLBatch extends StatefulWidget {
  const FeedURLBatch({
    super.key,
    required this.urls,
    required this.confirmBeforeFetch,
    this.onImported,
  });

  final List<String> urls;
  final bool confirmBeforeFetch;

  /// 1件以上登録できたら呼ぶ（登録した番組）。
  final void Function(List<Show> shows)? onImported;

  @override
  State<FeedURLBatch> createState() => FeedURLBatchState();
}

class FeedURLBatchState extends State<FeedURLBatch> {
  final _feeds = <String, ParsedFeed>{};
  late Set<String> _selected = widget.urls.toSet();
  bool _loading = false;
  bool _importing = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _start());
  }

  @override
  void didUpdateWidget(FeedURLBatch oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_sameList(oldWidget.urls, widget.urls)) {
      _feeds.clear();
      _selected = widget.urls.toSet();
      WidgetsBinding.instance.addPostFrameCallback((_) => _start());
    }
  }

  static bool _sameList(List<String> a, List<String> b) =>
      a.length == b.length && a.indexed.every((e) => b[e.$1] == e.$2);

  Future<void> _start() async {
    if (!mounted || widget.urls.isEmpty) return;
    if (widget.confirmBeforeFetch && !await _confirmFetch()) return;
    await _loadPreviews();
  }

  Future<bool> _confirmFetch() async {
    final s = NotifierScope.read<LanguageSettings>(context).strings;
    final ok = await showCupertinoDialog<bool>(
      context: context,
      builder: (dialog) => CupertinoAlertDialog(
        title: Text(s.discoverRSSFetchConfirmTitle),
        content: Text(s.discoverRSSFetchConfirmMessage(urls: widget.urls)),
        actions: [
          CupertinoDialogAction(
            onPressed: () => Navigator.of(dialog).pop(false),
            child: Text(s.cancel),
          ),
          CupertinoDialogAction(
            isDefaultAction: true,
            onPressed: () => Navigator.of(dialog).pop(true),
            child: Text(s.discoverRSSFetchConfirmButton),
          ),
        ],
      ),
    );
    return ok ?? false;
  }

  Future<void> _loadPreviews() async {
    final fetcher = NotifierScope.read<AddShowSession>(context)
        .services
        .fetcher;
    setState(() => _loading = true);
    for (final url in widget.urls) {
      try {
        final feed = await fetcher.fetch(url);
        if (!mounted) return;
        _feeds[url] = feed;
      } on Object {
        // 読めない URL は、URL のまま出す（登録の時にもう一度試す）。
      }
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _import() async {
    final s = NotifierScope.read<LanguageSettings>(context).strings;
    final session = NotifierScope.read<AddShowSession>(context);
    final isPaid = NotifierScope.read<PlanStore>(context).isPaid;
    final targets = widget.urls.where(_selected.contains).toList();
    if (targets.isEmpty) return;
    setState(() => _importing = true);
    final shows = <Show>[];
    Object? lastError;
    for (final url in targets) {
      try {
        final feed = _feeds[url];
        final result = await session.registration.registerFeedURL(
          url,
          titleOverride: feed?.title,
          artworkOverride: feed?.artworkURL,
          parsedFeed: feed,
          folderId: session.folderId,
          isPaid: isPaid,
          strings: s,
        );
        shows.add(result.show);
      } on Object catch (error) {
        lastError = error;
      }
    }
    if (!mounted) return;
    setState(() => _importing = false);
    // 一部でも失敗したら、最後の理由を知らせる（Swift は全部失敗のときだけ）。
    if (lastError != null) {
      await showMessage(
        context,
        title: s.error,
        message: describeAddShowError(lastError, s),
      );
      if (!mounted) return;
    }
    if (shows.isNotEmpty) {
      provideFeedback(context);
      session.toast(
        shows.length == 1
            ? s.addShowAdded(shows.single.title, session.folder?.name)
            : s.addShowAddedCount(shows.length, session.folder?.name),
      );
      widget.onImported?.call(shows);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = NotifierScope.of<LanguageSettings>(context).strings;
    final session = NotifierScope.of<AddShowSession>(context);
    if (_loading) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 14),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          spacing: 10,
          children: [
            const Spinner(),
            Text(
              s.discoverLoadingFeeds,
              style: AppText.subheadline.copyWith(
                color: AppPalette.secondaryText,
              ),
            ),
          ],
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final url in widget.urls)
          _URLRow(
            url: url,
            title: _feeds[url]?.title,
            isSelected: _selected.contains(url),
            isRegistered: session.isRegistered(url),
            onTap: _importing
                ? null
                : () => setState(() {
                    if (!_selected.remove(url)) _selected.add(url);
                  }),
          ),
        const SizedBox(height: 12),
        OsmPrimaryButton(
          key: const ValueKey('importSelected'),
          title: _importing
              ? s.discoverAddingShow
              : s.discoverImportSelected(_selected.length),
          symbol: _importing ? null : 'plus.circle.fill',
          onTap: _selected.isEmpty || _importing ? null : _import,
        ),
      ],
    );
  }
}

class _URLRow extends StatelessWidget {
  const _URLRow({
    required this.url,
    required this.title,
    required this.isSelected,
    required this.isRegistered,
    required this.onTap,
  });

  final String url;
  final String? title;
  final bool isSelected;
  final bool isRegistered;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final s = NotifierScope.of<LanguageSettings>(context).strings;
    return TapArea(
      onTap: onTap,
      isSelected: isSelected,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 12,
          children: [
            SfSymbol(
              isSelected ? 'checkmark.circle.fill' : 'circle',
              size: 22,
              color: isSelected ? AppPalette.accent : AppPalette.tertiaryText,
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 2,
                children: [
                  Text(
                    title ?? url,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppText.subheadline.semibold.copyWith(
                      color: AppPalette.primaryText,
                    ),
                  ),
                  Text(
                    url,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppText.caption2.copyWith(
                      color: AppPalette.secondaryText,
                    ),
                  ),
                  if (isRegistered)
                    Text(
                      s.discoverAlreadyRegistered,
                      style: AppText.caption.semibold.copyWith(
                        color: AppPalette.success,
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
