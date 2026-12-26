import 'package:cupertino_ui/cupertino_ui.dart'
    show
        CupertinoActionSheet,
        CupertinoActionSheetAction,
        showCupertinoModalPopup;
import 'package:flutter/widgets.dart';

import '../../data/library_actions.dart';
import '../../data/library_store.dart';
import '../../data/models.dart';
import '../../l10n/date_display.dart';
import '../../playback/now_playing.dart';
import '../../settings/app_settings.dart';
import '../../settings/language_settings.dart';
import '../../settings/plan_store.dart';
import '../../state/notifier_scope.dart';
import '../../theme/app_palette.dart';
import '../../theme/app_text.dart';
import '../../widgets/download_button.dart';
import '../../widgets/feedback.dart';
import '../../widgets/osm_surface.dart';
import '../../widgets/sf_symbol.dart';
import '../../widgets/tap_area.dart';

/// 題の頭に話数を付ける（Swift の `episodeTitle`）。
String episodeDisplayTitle(Episode e) =>
    e.number == null ? e.title : '#${e.number} ${e.title}';

/// 「12:34 / 1:02:03」。どちらも 0 なら null（Swift `playbackLabel`）。
String? playbackLabel(double position, double total) {
  if (position <= 0 && total <= 0) return null;
  return total > 0
      ? '${formatPlaybackTime(position)} / ${formatPlaybackTime(total)}'
      : formatPlaybackTime(position);
}

String formatPlaybackTime(double seconds) {
  if (!seconds.isFinite || seconds < 0) return '0:00';
  final t = seconds.floor();
  final h = t ~/ 3600, m = (t % 3600) ~/ 60, s = t % 60;
  String two(int n) => n.toString().padLeft(2, '0');
  return h > 0 ? '$h:${two(m)}:${two(s)}' : '$m:${two(s)}';
}

/// 長押しの「再生済み／未再生」（Swift `EpisodePlayedStateLongPressModifier`）。
Future<void> showPlayedStateSheet(BuildContext context, Episode episode) {
  final s = NotifierScope.read<LanguageSettings>(context).strings;
  final store = NotifierScope.read<LibraryStore>(context);
  return showCupertinoModalPopup<void>(
    context: context,
    builder: (sheet) => CupertinoActionSheet(
      title: Text(s.playbackState),
      actions: [
        CupertinoActionSheetAction(
          onPressed: () {
            Navigator.of(sheet).pop();
            store.markPlayed(episode);
          },
          child: Text(s.markAsPlayed),
        ),
        CupertinoActionSheetAction(
          onPressed: () {
            Navigator.of(sheet).pop();
            // 今のエピソードなら頭へ戻すのは、ステップ9の再生エンジンでつなぐ。
            store.markUnplayed(episode);
          },
          child: Text(s.markAsUnplayed),
        ),
      ],
      cancelButton: CupertinoActionSheetAction(
        isDefaultAction: true,
        onPressed: () => Navigator.of(sheet).pop(),
        child: Text(s.cancel),
      ),
    ),
  );
}

/// ライブラリのエピソード行（Swift `EpisodeRowView`）。押すと今のエピソードになる。
/// 右に⭐️と、再生済み（青）・途中（黄）の点。今のエピソードは、題がアクセント色で、行が淡く色づく。
class EpisodeRow extends StatelessWidget {
  const EpisodeRow({
    super.key,
    required this.episode,
    this.onTap,
    this.indent = 16,
  });

  final Episode episode;
  final VoidCallback? onTap;
  final double indent;

  @override
  Widget build(BuildContext context) {
    final s = NotifierScope.of<LanguageSettings>(context).strings;
    final settings = NotifierScope.of<AppSettings>(context);
    final current = NotifierScope.of<NowPlaying>(context).episode;
    final isCurrent = current?.id == episode.id;
    final position = isCurrent
        ? current!.playbackPosition
        : episode.playbackPosition;
    final label = playbackLabel(position, episode.totalDuration);
    final date = episode.publishedAt;
    return Container(
      color: isCurrent ? AppPalette.selectedSurface : null,
      padding: EdgeInsets.fromLTRB(indent, 10, 14, 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: TapArea(
              onTap: () {
                provideFeedback(context);
                NotifierScope.read<LibraryStore>(context).clearNew(episode);
                onTap?.call();
              },
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 4,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (episode.isNew)
                        const Padding(
                          padding: EdgeInsets.only(top: 6, right: 6),
                          child: StatusDot(AppPalette.newIndicator),
                        ),
                      Expanded(
                        child: Text(
                          episodeDisplayTitle(episode),
                          style: AppText.subheadline.medium.copyWith(
                            color: isCurrent
                                ? AppPalette.accent
                                : AppPalette.primaryText,
                          ),
                        ),
                      ),
                    ],
                  ),
                  // 狭い画面で日付と再生位置が並びきらないときは折り返す。
                  Wrap(
                    spacing: 8,
                    children: [
                      Text(
                        date == null
                            ? s.noPublishDate
                            : compactDisplayString(date, settings.dateFormat),
                        style: AppText.caption.copyWith(
                          color: AppPalette.secondaryText,
                        ),
                      ),
                      if (label != null)
                        Text(
                          label,
                          style: AppText.caption.copyWith(
                            color: AppPalette.secondaryText,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 10),
          TapArea(
            semanticLabel: s.favorite,
            onTap: () {
              provideFeedback(context);
              NotifierScope.read<LibraryStore>(context).toggleEpisodeFavorite(
                episode,
                isPaid: NotifierScope.read<PlanStore>(context).isPaid,
                strings: s,
              );
            },
            child: Padding(
              padding: const EdgeInsets.all(4),
              child: SfSymbol(
                episode.isFavorite ? 'star.fill' : 'star',
                size: 16,
                color: episode.isFavorite
                    ? AppPalette.star
                    : AppPalette.tertiaryText,
              ),
            ),
          ),
          // ダウンロードの上に、再生済み・途中の印（Swift と同じ並び）。
          Column(
            spacing: 4,
            children: [
              EpisodeDownloadButton(episode: episode),
              SizedBox(
                width: 14,
                height: 8,
                child: Center(
                  child: episode.isPlayed
                      ? const StatusDot(AppPalette.played)
                      : position > 0
                      ? const StatusDot(AppPalette.inProgress)
                      : null,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// エピソードが入っているフォルダの名札（Swift `folderBadges` / `groupBadges`）。
class EpisodeFolderBadges extends StatelessWidget {
  const EpisodeFolderBadges({super.key, required this.episode});

  final Episode episode;

  @override
  Widget build(BuildContext context) {
    final folders = NotifierScope.of<LibraryStore>(context)
        .foldersOfEpisode(episode.id);
    if (folders.isEmpty) return const SizedBox.shrink();
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        spacing: 4,
        children: [
          for (final f in folders)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
              decoration: ShapeDecoration(
                color: AppPalette.folderTint(f.iconName)
                    .withValues(alpha: 0.12),
                shape: const StadiumBorder(),
              ),
              child: Text(
                f.name,
                style: AppText.caption2.copyWith(
                  color: AppPalette.folderTint(f.iconName),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
