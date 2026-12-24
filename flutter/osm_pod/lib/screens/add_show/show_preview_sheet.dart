import 'package:cupertino_ui/cupertino_ui.dart';

import '../../data/feed_parser.dart';
import '../../data/library_actions.dart';
import '../../data/plain_text.dart';
import '../../data/podcast_search.dart';
import '../../data/show_registration.dart';
import '../../l10n/date_display.dart';
import '../../settings/app_settings.dart';
import '../../settings/language_settings.dart';
import '../../state/notifier_scope.dart';
import '../../theme/app_palette.dart';
import '../../theme/app_text.dart';
import '../../widgets/artwork.dart';
import '../../widgets/osm_surface.dart';
import '../../widgets/sf_symbol.dart';
import '../../widgets/sheet_close_button.dart';
import '../../widgets/subpage.dart';
import 'add_show_sheet.dart';
import 'search_tab.dart';
import '../../widgets/fitted_text.dart';

/// 番組のプレビュー（Swift `PodcastShowPreviewSheet`）。最新エピソード、似た番組、追加ボタン。
/// 登録先は番組追加の画面で選んだフォルダ（下に出す）。追加したら閉じ、番組追加の画面に「追加しました」を出す。
class ShowPreviewSheet extends StatefulWidget {
  const ShowPreviewSheet({super.key, required this.result, this.controller});

  final PodcastSearchResult result;
  final ScrollController? controller;

  static Future<void> open(BuildContext context, PodcastSearchResult result) {
    final session = NotifierScope.read<AddShowSession>(context);
    return Navigator.of(context).push(_route(session, result));
  }

  static CupertinoSheetRoute<void> _route(
    AddShowSession session,
    PodcastSearchResult result,
  ) => CupertinoSheetRoute<void>(
    scrollableBuilder: (_, controller) => NotifierScope<AddShowSession>(
      notifier: session,
      child: ShowPreviewSheet(result: result, controller: controller),
    ),
  );

  @override
  State<ShowPreviewSheet> createState() => _ShowPreviewSheetState();
}

class _ShowPreviewSheetState extends State<ShowPreviewSheet> {
  ParsedFeed? _feed;
  Object? _error;
  bool _loading = true;
  List<PodcastSearchResult> _related = const [];
  bool _loadingRelated = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final session = NotifierScope.read<AddShowSession>(context);
    final country = NotifierScope.read<LanguageSettings>(context)
        .language
        .itunesCountryCode;
    final feedURL = widget.result.feedUrl;
    if (feedURL != null) {
      try {
        final feed = await session.services.fetcher.fetch(feedURL);
        if (mounted) setState(() => _feed = feed);
      } on Object catch (error) {
        if (mounted) setState(() => _error = error);
      }
    }
    if (!mounted) return;
    setState(() => _loading = false);
    final related = await session.services.directory.relatedShows(
      widget.result,
      country: country,
      excludingFeedURLs: session.knownFeedURLs,
    );
    if (mounted) {
      setState(() {
        _related = related;
        _loadingRelated = false;
      });
    }
  }

  Future<void> _add() async {
    final session = NotifierScope.read<AddShowSession>(context);
    final show = await session.register(
      context,
      busyKey: widget.result.feedUrl ?? '',
      action: (folderId, isPaid, strings) =>
          session.registration.registerSearchResult(
            widget.result,
            parsedFeed: _feed,
            folderId: folderId,
            isPaid: isPaid,
            strings: strings,
          ),
    );
    if (show != null && mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final s = NotifierScope.of<LanguageSettings>(context).strings;
    final session = NotifierScope.of<AddShowSession>(context);
    final result = widget.result;
    final registered = session.isRegistered(result.feedUrl);
    final saving = session.isBusy(result.feedUrl ?? '');
    return OsmSubpageScaffold(
      title: s.discoverPreviewTitle,
      leading: SheetCloseButton(
        semanticLabel: s.close,
        onTap: saving ? null : () => Navigator.of(context).pop(),
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: _loading
                ? Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    spacing: 14,
                    children: [
                      const Spinner(radius: 13),
                      Text(
                        s.discoverLoadingPreview,
                        style: AppText.subheadline.copyWith(
                          color: AppPalette.secondaryText,
                        ),
                      ),
                    ],
                  )
                : ListView(
                    controller: widget.controller,
                    padding: const EdgeInsets.fromLTRB(0, 8, 0, 24),
                    children: [
                      _Header(result: result, feed: _feed),
                      _LatestEpisode(feed: _feed),
                      if (_error case final error?)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(22, 0, 22, 20),
                          child: Text(
                            describeAddShowError(error, s),
                            style: AppText.subheadline.copyWith(
                              color: AppPalette.danger,
                            ),
                          ),
                        ),
                      if (_loadingRelated)
                        AddShowCard(
                          header: s.discoverRelatedShows,
                          child: const Spinner(),
                        )
                      else if (_related.isNotEmpty)
                        AddShowCard(
                          header: s.discoverRelatedShows,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 6,
                          ),
                          child: Column(
                            children: [
                              for (final related in _related)
                                Padding(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 8,
                                  ),
                                  child: PodcastResultRow(
                                    result: related,
                                    onTap: related.feedUrl == null
                                        ? null
                                        : () => Navigator.of(context)
                                              .pushReplacement(
                                                ShowPreviewSheet._route(
                                                  session,
                                                  related,
                                                ),
                                              ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                    ],
                  ),
          ),
          _ActionBar(
            isRegistered: registered,
            isSaving: saving,
            canAdd:
                !_loading &&
                !saving &&
                result.feedUrl != null &&
                session.folder != null,
            onAdd: _add,
          ),
        ],
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.result, required this.feed});

  final PodcastSearchResult result;
  final ParsedFeed? feed;

  @override
  Widget build(BuildContext context) {
    final s = NotifierScope.of<LanguageSettings>(context).strings;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 22),
      child: Row(
        spacing: 16,
        children: [
          DecoratedBox(
            decoration: const BoxDecoration(
              borderRadius: BorderRadius.all(Radius.circular(18)),
              boxShadow: [
                BoxShadow(
                  color: Color(0x261B3A4B),
                  blurRadius: 16,
                  offset: Offset(0, 6),
                ),
              ],
            ),
            child: ArtworkImage(
              url: result.artworkUrl600 ?? feed?.artworkURL,
              placeholderSymbol: 'dot.radiowaves.left.and.right',
              size: 96,
              cornerRadius: 18,
            ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 4,
              children: [
                Text(
                  result.collectionName ?? feed?.title ?? s.searchPodcast,
                  style: AppText.title3.copyWith(color: AppPalette.primaryText),
                ),
                if ((result.artistName ?? '').isNotEmpty)
                  Text(
                    result.artistName!,
                    style: AppText.subheadline.copyWith(
                      color: AppPalette.secondaryText,
                    ),
                  ),
                if ((result.primaryGenreName ?? '').isNotEmpty)
                  Container(
                    margin: const EdgeInsets.only(top: 2),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: const ShapeDecoration(
                      color: AppPalette.selectedSurface,
                      shape: StadiumBorder(),
                    ),
                    child: Text(
                      result.primaryGenreName!,
                      style: AppText.caption.semibold.copyWith(
                        color: AppPalette.accent,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _LatestEpisode extends StatelessWidget {
  const _LatestEpisode({required this.feed});

  final ParsedFeed? feed;

  @override
  Widget build(BuildContext context) {
    final s = NotifierScope.of<LanguageSettings>(context).strings;
    final settings = NotifierScope.of<AppSettings>(context);
    final episode = feed == null ? null : latestEpisode(feed!);
    return AddShowCard(
      header: s.discoverLatestEpisode,
      child: episode == null
          ? noteText(
              s.discoverNoEpisodePreview,
              style: AppText.subheadline.copyWith(
                color: AppPalette.secondaryText,
              ),
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 6,
              children: [
                Text(
                  s.resolvedEpisodeTitle(episode.title),
                  style: AppText.subheadline.semibold.copyWith(
                    color: AppPalette.primaryText,
                  ),
                ),
                if (episode.publishedAt case final date?)
                  Text(
                    compactDisplayString(date, settings.dateFormat),
                    style: AppText.caption.copyWith(
                      color: AppPalette.secondaryText,
                    ),
                  ),
                if (episode.summary.isNotEmpty)
                  Text(
                    plainTextFromHtml(episode.summary),
                    maxLines: 5,
                    overflow: TextOverflow.ellipsis,
                    style: AppText.caption.copyWith(
                      color: AppPalette.secondaryText,
                    ),
                  ),
              ],
            ),
    );
  }
}

/// 下の帯: 登録先と「この番組を追加」。登録済みならその旨だけ。
class _ActionBar extends StatelessWidget {
  const _ActionBar({
    required this.isRegistered,
    required this.isSaving,
    required this.canAdd,
    required this.onAdd,
  });

  final bool isRegistered;
  final bool isSaving;
  final bool canAdd;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final s = NotifierScope.of<LanguageSettings>(context).strings;
    final session = NotifierScope.of<AddShowSession>(context);
    final folder = session.folder;
    return Container(
      padding: EdgeInsets.fromLTRB(
        16,
        12,
        16,
        12 + MediaQuery.paddingOf(context).bottom,
      ),
      decoration: const BoxDecoration(
        color: AppPalette.surface,
        boxShadow: [
          BoxShadow(
            color: Color(0x141B3A4B),
            blurRadius: 12,
            offset: Offset(0, -4),
          ),
        ],
      ),
      child: isRegistered
          ? Row(
              mainAxisAlignment: MainAxisAlignment.center,
              spacing: 8,
              children: [
                const SfSymbol(
                  'checkmark.circle.fill',
                  size: 18,
                  color: AppPalette.success,
                ),
                Text(
                  s.discoverAlreadyRegistered,
                  style: AppText.subheadline.semibold.copyWith(
                    color: AppPalette.secondaryText,
                  ),
                ),
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 10,
              children: [
                Row(
                  spacing: 8,
                  children: [
                    Text(
                      s.saveToFolder,
                      style: AppText.subheadline.copyWith(
                        color: AppPalette.secondaryText,
                      ),
                    ),
                    const Spacer(),
                    if (folder != null)
                      GradientBadge(
                        symbol: folder.iconName,
                        color: AppPalette.folderTint(folder.iconName),
                        size: 22,
                      ),
                    Flexible(
                      child: Text(
                        folder == null
                            ? s.noFolderSelected
                            : session.store.displayPath(folder),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppText.subheadline.semibold.copyWith(
                          color: AppPalette.primaryText,
                        ),
                      ),
                    ),
                  ],
                ),
                OsmPrimaryButton(
                  title: isSaving ? s.discoverAddingShow : s.discoverAddShow,
                  symbol: isSaving ? null : 'plus',
                  onTap: canAdd ? onAdd : null,
                ),
              ],
            ),
    );
  }
}
