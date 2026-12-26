import 'package:flutter/widgets.dart';

import '../../data/library_store.dart';
import '../../data/models.dart';
import '../../data/show_merge.dart';
import '../../settings/app_settings.dart';
import '../../settings/language_settings.dart';
import '../../state/notifier_scope.dart';
import '../../state/show_services.dart';
import '../../theme/app_palette.dart';
import '../../theme/app_text.dart';
import '../../widgets/artwork.dart';
import '../../widgets/sf_symbol.dart';
import '../../widgets/sheet.dart';
import '../../widgets/subpage.dart';
import '../../widgets/settings_parts.dart';
import '../../widgets/tap_area.dart';

/// 番組管理（Swift `ShowManagementView`）。重複した番組をまとめる・番組を消す。
class ShowManagementPage extends StatelessWidget {
  const ShowManagementPage({super.key});

  ShowMerge _merge(BuildContext context) => ShowMerge(
    NotifierScope.read<LibraryStore>(context),
    NotifierScope.read<AppSettings>(context),
    deleteBookmark: NotifierScope.read<ShowServices>(context)
        .files
        .deleteBookmark,
  );

  Future<void> _mergeGroup(BuildContext context, DuplicateShowGroup g) async {
    final s = NotifierScope.read<LanguageSettings>(context).strings;
    final ok = await confirmAction(
      context,
      title: s.showManagementMergeButton,
      message: s.showManagementMergeGroupConfirm(g.title),
      actionLabel: s.showManagementMergeButton,
    );
    if (!ok || !context.mounted) return;
    String message;
    try {
      final r = await _merge(context).mergeShows(g.shows);
      if (r == null) return;
      message = s.showManagementMergeResult(
        r.keptShowTitle,
        removedShows: r.removedShowCount,
        moved: r.movedEpisodeCount,
        removedEpisodes: r.removedDuplicateEpisodeCount,
      );
    } on Object catch (e) {
      message = s.showManagementMergeFailed('$e');
    }
    if (!context.mounted) return;
    await showMessage(
      context,
      title: s.showManagementMergeResultTitle,
      message: message,
    );
  }

  Future<void> _mergeAll(BuildContext context) async {
    final s = NotifierScope.read<LanguageSettings>(context).strings;
    final ok = await confirmAction(
      context,
      title: s.showManagementMergeAllButton,
      message: s.showManagementMergeAllConfirm,
      actionLabel: s.showManagementMergeAllButton,
    );
    if (!ok || !context.mounted) return;
    String message;
    try {
      final results = await _merge(context).mergeAll();
      message = s.showManagementMergeAllResult(results.length);
    } on Object catch (e) {
      message = s.showManagementMergeFailed('$e');
    }
    if (!context.mounted) return;
    await showMessage(
      context,
      title: s.showManagementMergeResultTitle,
      message: message,
    );
  }

  Future<void> _delete(BuildContext context, Show show) async {
    final s = NotifierScope.read<LanguageSettings>(context).strings;
    final settings = NotifierScope.read<AppSettings>(context);
    final ok = await confirmAction(
      context,
      title: s.confirmDelete,
      message: [
        s.showManagementDeleteConfirm(show.title),
        if (settings.cloudSyncEnabled) s.iCloudSyncDeletionRiskNote,
      ].join('\n'),
      actionLabel: s.delete,
      isDestructive: true,
    );
    if (!ok || !context.mounted) return;
    await NotifierScope.read<LibraryStore>(context).deleteShow(show.id);
  }

  @override
  Widget build(BuildContext context) {
    final store = NotifierScope.of<LibraryStore>(context);
    final s = NotifierScope.of<LanguageSettings>(context).strings;
    final shows = store.shows.toList()
      ..sort((a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()));
    final groups = ShowMerge.duplicateGroups(shows);
    final dupes = {for (final g in groups) g.title};
    return SheetPage(
      title: s.showManagementTitle,
      children: [
        if (groups.isNotEmpty)
          OsmSettingsSection(
            header: s.showManagementDuplicateGroupsSection,
            footer: s.showManagementDuplicateCount(
              shows.where((x) => dupes.contains(x.title)).length,
            ),
            rows: [
              for (final g in groups)
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 14, 20, 6),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 10,
                    children: [
                      Text(
                        g.title,
                        style: AppText.headline.copyWith(
                          color: AppPalette.primaryText,
                        ),
                      ),
                      for (final show in g.shows)
                        _CandidateRow(
                          show: show,
                          episodeCount: store.episodesOfShow(show.id).length,
                        ),
                      _LinkButton(
                        title: s.showManagementMergeButton,
                        onTap: () => _mergeGroup(context, g),
                      ),
                    ],
                  ),
                ),
              OsmSettingsRow(
                title: s.showManagementMergeAllButton,
                symbol: 'arrow.triangle.merge',
                symbolColor: const Color(0xFFFF9500),
                onTap: () => _mergeAll(context),
              ),
            ],
          ),
        OsmSettingsSection(
          header: s.showsSectionWithCount(shows.length),
          rows: [
            if (shows.isEmpty)
              Padding(
                padding: const EdgeInsets.all(20),
                child: Text(
                  s.showManagementNoShows,
                  style: AppText.body.copyWith(color: AppPalette.secondaryText),
                ),
              ),
            for (final show in shows)
              _ShowRow(
                show: show,
                episodeCount: store.episodesOfShow(show.id).length,
                isDuplicate: dupes.contains(show.title),
                onDelete: () => _delete(context, show),
              ),
          ],
        ),
      ],
    );
  }
}

class _CandidateRow extends StatelessWidget {
  const _CandidateRow({required this.show, required this.episodeCount});

  final Show show;
  final int episodeCount;

  @override
  Widget build(BuildContext context) {
    final s = NotifierScope.of<LanguageSettings>(context).strings;
    return Row(
      spacing: 10,
      children: [
        ArtworkImage(
          url: show.artworkURL,
          placeholderSymbol: 'dot.radiowaves.left.and.right',
          size: 36,
          cornerRadius: 8,
        ),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 2,
            children: [
              Text(
                s.showManagementEpisodeCount(episodeCount),
                style: AppText.subheadline.copyWith(
                  color: AppPalette.primaryText,
                ),
              ),
              Text(
                s.showManagementRegisteredAt(show.createdAt),
                style: AppText.caption2.copyWith(
                  color: AppPalette.secondaryText,
                ),
              ),
              Text(
                s.showManagementFeedSource(show.feedURL),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppText.caption2.copyWith(
                  color: AppPalette.tertiaryText,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _LinkButton extends StatelessWidget {
  const _LinkButton({required this.title, required this.onTap});

  final String title;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => TapArea(
    onTap: onTap,
    semanticLabel: title,
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 6,
        children: [
          const SfSymbol(
            'arrow.triangle.merge',
            size: 15,
            color: AppPalette.accent,
          ),
          Text(
            title,
            style: AppText.body.semibold.copyWith(color: AppPalette.accent),
          ),
        ],
      ),
    ),
  );
}

class _ShowRow extends StatelessWidget {
  const _ShowRow({
    required this.show,
    required this.episodeCount,
    required this.isDuplicate,
    required this.onDelete,
  });

  final Show show;
  final int episodeCount;
  final bool isDuplicate;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final s = NotifierScope.of<LanguageSettings>(context).strings;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 8, 10),
      child: Row(
        spacing: 12,
        children: [
          ArtworkImage(
            url: show.artworkURL,
            placeholderSymbol: 'dot.radiowaves.left.and.right',
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 3,
              children: [
                Text(
                  show.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.body.semibold.copyWith(
                    color: AppPalette.primaryText,
                  ),
                ),
                Text(
                  s.showManagementEpisodeCount(episodeCount),
                  style: AppText.caption.copyWith(
                    color: AppPalette.secondaryText,
                  ),
                ),
                if (isDuplicate)
                  Text(
                    s.showManagementDuplicateRowHint,
                    style: AppText.caption.copyWith(color: AppPalette.warning),
                  ),
              ],
            ),
          ),
          TapArea(
            onTap: onDelete,
            semanticLabel: '${s.delete} ${show.title}',
            child: const Padding(
              padding: EdgeInsets.all(10),
              child: SfSymbol('trash', size: 17, color: AppPalette.danger),
            ),
          ),
        ],
      ),
    );
  }
}
