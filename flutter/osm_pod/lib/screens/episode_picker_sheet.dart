import 'package:cupertino_ui/cupertino_ui.dart'
    show CupertinoTextField, OverlayVisibilityMode;
import 'package:flutter/services.dart' show TextInputAction;
import 'package:flutter/widgets.dart';

import '../data/library_actions.dart';
import '../data/library_sorting.dart';
import '../data/library_store.dart';
import '../data/models.dart';
import '../l10n/date_display.dart';
import '../playback/now_playing.dart';
import '../settings/app_settings.dart';
import '../settings/language_settings.dart';
import '../state/notifier_scope.dart';
import '../theme/app_palette.dart';
import '../theme/app_text.dart';
import '../widgets/feedback.dart';
import '../widgets/osm_surface.dart';
import '../widgets/sheet.dart';
import '../widgets/sheet_close_button.dart';
import '../widgets/sf_symbol.dart';
import '../widgets/subpage.dart';
import '../widgets/tap_area.dart';
import 'add_to_folder_sheet.dart';
import 'library/episode_row.dart';
import '../widgets/fitted_text.dart';

/// エピソードを選んでフォルダへ入れる。ライブラリ全体から探す（Swift `EpisodeSearchView`、
/// 「…」の「フォルダに追加」）と、番組の回から選ぶ（Swift `ShowEpisodePickerView`）を、この1つで行う。
class EpisodePickerSheet extends StatefulWidget {
  const EpisodePickerSheet({super.key, this.show, this.controller});

  /// null ならライブラリ全体。
  final Show? show;
  final ScrollController? controller;

  static Future<void> openAll(BuildContext context) => pushSheet<void>(
    context,
    (_, controller) => EpisodePickerSheet(controller: controller),
  );

  static Future<void> openForShow(BuildContext context, Show show) =>
      pushSheet<void>(
        context,
        (_, controller) =>
            EpisodePickerSheet(show: show, controller: controller),
      );

  @override
  State<EpisodePickerSheet> createState() => _EpisodePickerSheetState();
}

class _EpisodePickerSheetState extends State<EpisodePickerSheet> {
  final _query = TextEditingController();
  final _selected = <int>{};

  @override
  void initState() {
    super.initState();
    _query.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  List<Episode> _episodes(LibraryStore store, AppSettings settings) {
    final q = _query.text.trim().toLowerCase();
    if (widget.show case final show?) {
      final all = store.sortedEpisodesOfShow(show.id, settings);
      if (q.isEmpty) return all;
      return all
          .where(
            (e) =>
                e.title.toLowerCase().contains(q) ||
                e.summary.toLowerCase().contains(q),
          )
          .toList();
    }
    if (q.isEmpty) {
      return LibraryActions.sortNewestFirst(store.episodes.toList());
    }
    return store.searchEpisodes(q);
  }

  Future<void> _addSelected(LibraryStore store) async {
    final picked = [for (final id in _selected) ?store.episode(id)];
    if (picked.isEmpty) return;
    await AddToFolderSheet.open(context, picked);
    if (mounted) setState(_selected.clear);
  }

  @override
  Widget build(BuildContext context) {
    final s = NotifierScope.of<LanguageSettings>(context).strings;
    final store = NotifierScope.of<LibraryStore>(context);
    final settings = NotifierScope.of<AppSettings>(context);
    final list = _episodes(store, settings);
    final searching = _query.text.trim().isNotEmpty;
    return OsmSubpageScaffold(
      title: widget.show?.title ?? s.searchEpisodes,
      leading: SheetCloseButton(
        semanticLabel: s.close,
        onTap: () => Navigator.of(context).pop(),
      ),
      trailing: SheetActionButton(
        symbol: 'folder.badge.plus',
        semanticLabel: _selected.isEmpty
            ? s.addToFolder
            : s.addCountToFolder(_selected.length),
        onTap: _selected.isEmpty ? null : () => _addSelected(store),
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
            child: OsmSurface(
              radius: 14,
              child: Row(
                children: [
                  const Padding(
                    padding: EdgeInsets.only(left: 12, right: 6),
                    child: SfSymbol(
                      'magnifyingglass',
                      size: 15,
                      color: AppPalette.secondaryText,
                    ),
                  ),
                  Expanded(
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        // 案内文が1行に入らなければ「検索」にする。
                        final hint = fitPlaceholder(
                          context,
                          candidates: [
                            widget.show == null
                                ? s.searchPrompt
                                : s.searchEpisodes,
                            s.search,
                          ],
                          style: AppText.body.copyWith(
                            color: AppPalette.tertiaryText,
                          ),
                          maxWidth: constraints.maxWidth - 32,
                        );
                        return CupertinoTextField(
                          controller: _query,
                          placeholder: hint.text,
                          placeholderStyle: hint.style,
                          decoration: null,
                          autocorrect: false,
                          padding: const EdgeInsets.symmetric(vertical: 11),
                          style: AppText.body.copyWith(
                            color: AppPalette.primaryText,
                          ),
                          textInputAction: TextInputAction.search,
                          clearButtonMode: OverlayVisibilityMode.editing,
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (_selected.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: Text(
                s.addCountToFolder(_selected.length),
                style: AppText.footnote.semibold.copyWith(
                  color: AppPalette.accent,
                ),
              ),
            ),
          Expanded(
            child: list.isEmpty
                ? _Empty(
                    title: searching ? s.noSearchResults : s.noEpisodes,
                    description: searching ? null : s.noEpisodesDescription,
                  )
                : ListView.builder(
                    controller: widget.controller,
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
                    itemCount: list.length,
                    itemBuilder: (context, i) {
                      final e = list[i];
                      return _SelectableEpisodeRow(
                        key: ValueKey(e.id),
                        episode: e,
                        isFirst: i == 0,
                        isLast: i == list.length - 1,
                        isSelected: _selected.contains(e.id),
                        onTap: () {
                          provideFeedback(context);
                          setState(() {
                            if (!_selected.remove(e.id)) _selected.add(e.id);
                          });
                        },
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

/// 選べるエピソード行（Swift `EpisodeSearchRowView`）。長押しで「再生済み／未再生」。
class _SelectableEpisodeRow extends StatelessWidget {
  const _SelectableEpisodeRow({
    super.key,
    required this.episode,
    required this.isFirst,
    required this.isLast,
    required this.isSelected,
    required this.onTap,
  });

  final Episode episode;
  final bool isFirst;
  final bool isLast;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final store = NotifierScope.of<LibraryStore>(context);
    final settings = NotifierScope.of<AppSettings>(context);
    final isCurrent =
        NotifierScope.of<NowPlaying>(context).episode?.id == episode.id;
    final date = episode.publishedAt;
    final radius = Radius.circular(OsmSurface.cornerRadius);
    return Container(
      decoration: ShapeDecoration(
        color: isSelected ? AppPalette.selectedSurface : AppPalette.surface,
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.vertical(
            top: isFirst ? radius : Radius.zero,
            bottom: isLast ? radius : Radius.zero,
          ),
        ),
      ),
      child: Column(
        children: [
          if (!isFirst)
            Container(
              height: 1,
              margin: const EdgeInsets.only(left: 52),
              color: AppPalette.separator,
            ),
          TapArea(
            onTap: onTap,
            child: GestureDetector(
              onLongPress: () => showPlayedStateSheet(context, episode),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SfSymbol(
                      isSelected ? 'checkmark.circle.fill' : 'circle',
                      size: 22,
                      color: isSelected
                          ? AppPalette.accent
                          : AppPalette.tertiaryText,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        spacing: 3,
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if (episode.isPlayed)
                                const Padding(
                                  padding: EdgeInsets.only(top: 3, right: 5),
                                  child: SfSymbol(
                                    'checkmark.circle.fill',
                                    size: 12,
                                    color: AppPalette.success,
                                  ),
                                ),
                              if (episode.isNew)
                                const Padding(
                                  padding: EdgeInsets.only(top: 6, right: 5),
                                  child: StatusDot(AppPalette.newIndicator),
                                ),
                              if (episode.isFavorite)
                                const Padding(
                                  padding: EdgeInsets.only(top: 3, right: 5),
                                  child: SfSymbol(
                                    'star.fill',
                                    size: 12,
                                    color: AppPalette.star,
                                  ),
                                ),
                              Expanded(
                                child: Text(
                                  episodeDisplayTitle(episode),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppText.subheadline.medium.copyWith(
                                    color: isCurrent
                                        ? AppPalette.accent
                                        : AppPalette.primaryText,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          Text(
                            store.show(episode.showId)?.title ?? '',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppText.caption.copyWith(
                              color: AppPalette.secondaryText,
                            ),
                          ),
                          if (date != null)
                            Text(
                              compactDisplayString(date, settings.dateFormat),
                              style: AppText.caption2.copyWith(
                                color: AppPalette.tertiaryText,
                              ),
                            ),
                          EpisodeFolderBadges(episode: episode),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty({required this.title, this.description});

  final String title;
  final String? description;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        spacing: 10,
        children: [
          const GradientBadge(
            symbol: 'waveform',
            color: AppPalette.brandBlue,
            size: 60,
          ),
          Text(
            title,
            textAlign: TextAlign.center,
            style: AppText.headline.copyWith(color: AppPalette.primaryText),
          ),
          if (description case final d?)
            Text(
              d,
              textAlign: TextAlign.center,
              style: AppText.subheadline.copyWith(
                color: AppPalette.secondaryText,
              ),
            ),
        ],
      ),
    ),
  );
}
