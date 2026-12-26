import 'dart:math' as math;

import 'package:cupertino_ui/cupertino_ui.dart'
    show CupertinoActivityIndicator, CupertinoSheetRoute, CupertinoSlider;
import 'package:flutter/widgets.dart';

import '../data/library_actions.dart';
import '../data/library_store.dart';
import '../data/models.dart';
import '../data/plain_text.dart';
import '../l10n/app_strings.dart';
import '../playback/now_playing.dart';
import '../playback/player_engine.dart';
import '../settings/language_settings.dart';
import '../settings/plan_store.dart';
import '../state/notifier_scope.dart';
import '../theme/app_palette.dart';
import '../theme/app_text.dart';
import '../widgets/artwork.dart';
import '../data/episode_downloads.dart';
import '../widgets/download_button.dart';
import '../widgets/feedback.dart';
import '../widgets/mini_player_frame.dart';
import '../widgets/osm_surface.dart';
import '../widgets/sf_symbol.dart';
import '../widgets/sheet_close_button.dart';
import '../widgets/status_bar.dart';
import '../widgets/tap_area.dart';
import 'library/episode_row.dart' show formatPlaybackTime;

/// 再生画面（Swift `PlayerView`）。iPad 横の右ペインに常時出すときは [isEmbedded]、
/// それ以外はミニプレーヤーから開くシート。何も再生していなければ案内。
class PlayerPane extends StatelessWidget {
  const PlayerPane({super.key, required this.isEmbedded});

  final bool isEmbedded;

  @override
  Widget build(BuildContext context) {
    final s = NotifierScope.of<LanguageSettings>(context).strings;
    final episode = NotifierScope.of<NowPlaying>(context).episode;
    return SubpageStatusBar(
      child: ColoredBox(
        color: AppPalette.background,
        child: SafeArea(
          bottom: false,
          child: Stack(
            children: [
              if (episode == null)
                _Empty(strings: s)
              else
                LayoutBuilder(
                  builder: (context, box) => SingleChildScrollView(
                    padding: EdgeInsets.fromLTRB(
                      24,
                      isEmbedded ? 24 : 52,
                      24,
                      32 + MediaQuery.paddingOf(context).bottom,
                    ),
                    child: _PlayerContent(
                      episode: episode,
                      artworkSize: math.min(320, box.maxWidth - 48),
                    ),
                  ),
                ),
              if (!isEmbedded)
                Positioned(
                  top: 8,
                  right: 12,
                  child: SheetCloseButton(
                    semanticLabel: s.close,
                    onTap: () => Navigator.of(context).maybePop(),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty({required this.strings});

  final AppStrings strings;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        spacing: 12,
        children: [
          const GradientBadge(
            symbol: 'waveform',
            color: AppPalette.brandBlue,
            size: 84,
          ),
          const SizedBox(height: 4),
          Text(
            strings.playerPaneEmptyTitle,
            textAlign: TextAlign.center,
            style: AppText.title3.semibold.copyWith(
              color: AppPalette.primaryText,
            ),
          ),
          Text(
            strings.playerPaneEmptyDescription,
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

class _PlayerContent extends StatelessWidget {
  const _PlayerContent({required this.episode, required this.artworkSize});

  final Episode episode;
  final double artworkSize;

  @override
  Widget build(BuildContext context) {
    final s = NotifierScope.of<LanguageSettings>(context).strings;
    final nowPlaying = NotifierScope.of<NowPlaying>(context);
    final store = NotifierScope.of<LibraryStore>(context);
    final showTitle = store.show(episode.showId)?.title ?? '';
    final summary = plainTextFromHtml(episode.summary);
    final status = playbackStatus(nowPlaying, s, short: false);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: DecoratedBox(
            decoration: const BoxDecoration(
              borderRadius: BorderRadius.all(Radius.circular(28)),
              boxShadow: [
                BoxShadow(
                  color: Color(0x331B3A4B),
                  blurRadius: 30,
                  offset: Offset(0, 14),
                ),
              ],
            ),
            child: ArtworkImage(
              url: episodeArtwork(store, episode),
              placeholderSymbol: 'waveform',
              size: artworkSize,
              cornerRadius: 28,
            ),
          ),
        ),
        const SizedBox(height: 24),
        Text(
          episode.title,
          textAlign: TextAlign.center,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: AppText.title3.semibold.copyWith(
            color: AppPalette.primaryText,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          showTitle,
          textAlign: TextAlign.center,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppText.subheadline.copyWith(color: AppPalette.secondaryText),
        ),
        const SizedBox(height: 18),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          spacing: 16,
          children: [
            _ToggleChip(
              symbol: nowPlaying.isRepeatEnabled ? 'repeat.1' : 'repeat',
              label: s.repeatPlayback,
              isOn: nowPlaying.isRepeatEnabled,
              onColor: AppPalette.accent,
              onTap: () {
                provideFeedback(context);
                nowPlaying.toggleRepeat();
              },
            ),
            _ToggleChip(
              symbol: episode.isFavorite ? 'star.fill' : 'star',
              label: episode.isFavorite ? s.favorited : s.favorite,
              isOn: episode.isFavorite,
              onColor: AppPalette.star,
              onTap: () {
                provideFeedback(context);
                store.toggleEpisodeFavorite(
                  episode,
                  isPaid: NotifierScope.read<PlanStore>(context).isPaid,
                  strings: s,
                );
              },
            ),
            // Swift と同じ並び: リピート、お気に入り、ダウンロード。
            if (EpisodeDownloads.canDownload(episode))
              _DownloadChip(episode: episode),
          ],
        ),
        const SizedBox(height: 20),
        const _PositionSlider(),
        if (status != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: _StatusLabel(status: status, style: AppText.footnote),
          ),
        if (nowPlaying.failure != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              // ファイルの取り寄せに失敗したときは、その理由を出す。
              nowPlaying.preparationFailure?.message(s) ?? s.playerCannotPlay,
              textAlign: TextAlign.center,
              style: AppText.footnote.semibold.copyWith(
                color: AppPalette.warning,
              ),
            ),
          ),
        const SizedBox(height: 20),
        const _MainControls(),
        if (summary.isNotEmpty) ...[
          const SizedBox(height: 28),
          OsmSurface(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 8,
                children: [
                  Text(
                    s.playerSummary,
                    style: AppText.headline.copyWith(
                      color: AppPalette.primaryText,
                    ),
                  ),
                  Text(
                    summary,
                    style: AppText.subheadline.copyWith(
                      color: AppPalette.secondaryText,
                      height: 1.5,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }
}

/// 15秒戻る・再生／一時停止・15秒進む・次へ。
class _MainControls extends StatelessWidget {
  const _MainControls();

  @override
  Widget build(BuildContext context) {
    final s = NotifierScope.of<LanguageSettings>(context).strings;
    final nowPlaying = NotifierScope.of<NowPlaying>(context);
    void tap(VoidCallback action) {
      provideFeedback(context);
      action();
    }

    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      spacing: 22,
      children: [
        _RoundButton(
          symbol: 'gobackward.15',
          label: s.playerSkipBack15,
          size: 56,
          onTap: () => tap(() => nowPlaying.skip(-15)),
        ),
        _RoundButton(
          symbol: nowPlaying.isPlaying ? 'pause.fill' : 'play.fill',
          label: nowPlaying.isPlaying ? s.playerPause : s.playerPlay,
          size: 78,
          isPrimary: true,
          onTap: () => tap(nowPlaying.togglePlayPause),
        ),
        _RoundButton(
          symbol: 'goforward.15',
          label: s.playerSkipForward15,
          size: 56,
          onTap: () => tap(() => nowPlaying.skip(15)),
        ),
        _RoundButton(
          symbol: 'forward.end.fill',
          label: s.skipToNextEpisode,
          size: 44,
          onTap: () => tap(nowPlaying.skipToNext),
        ),
      ],
    );
  }
}

/// 再生位置。つまんでいるあいだは毎秒の知らせで動かさず、離したところへ seek する。
class _PositionSlider extends StatefulWidget {
  const _PositionSlider();

  @override
  State<_PositionSlider> createState() => _PositionSliderState();
}

class _PositionSliderState extends State<_PositionSlider> {
  double? _dragging;

  @override
  Widget build(BuildContext context) {
    final s = NotifierScope.of<LanguageSettings>(context).strings;
    final nowPlaying = NotifierScope.read<NowPlaying>(context);
    final digits = AppText.caption.copyWith(
      color: AppPalette.secondaryText,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    return ValueListenableBuilder<PlaybackTime>(
      valueListenable: nowPlaying.time,
      builder: (context, time, _) {
        final max = time.duration > 0 ? time.duration : 1.0;
        final shown = (_dragging ?? time.position).clamp(0.0, max);
        final canSeek = time.duration > 0;
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Semantics(
              label: s.playerPosition,
              child: SizedBox(
                width: double.infinity,
                child: CupertinoSlider(
                  value: shown,
                  max: max,
                  activeColor: AppPalette.accent,
                  onChangeStart: canSeek
                      ? (v) => setState(() => _dragging = v)
                      : null,
                  onChanged: canSeek
                      ? (v) => setState(() => _dragging = v)
                      : null,
                  onChangeEnd: (v) {
                    setState(() => _dragging = null);
                    nowPlaying.seek(v);
                  },
                ),
              ),
            ),
            Row(
              children: [
                Text(
                  formatPlaybackTime(shown),
                  key: const ValueKey('playerElapsed'),
                  style: digits,
                ),
                const Spacer(),
                Text(
                  formatPlaybackTime(time.duration),
                  key: const ValueKey('playerDuration'),
                  style: digits,
                ),
              ],
            ),
          ],
        );
      },
    );
  }
}

class _ToggleChip extends StatelessWidget {
  const _ToggleChip({
    required this.symbol,
    required this.label,
    required this.isOn,
    required this.onColor,
    required this.onTap,
    this.busy = false,
  });

  final String symbol;
  final String label;
  final bool isOn;
  final Color onColor;
  final VoidCallback? onTap;

  /// 処理中（ダウンロード中など）。記号の代わりにくるくるを出す。
  final bool busy;

  @override
  Widget build(BuildContext context) => Semantics(
    selected: isOn,
    child: TapArea(
      onTap: onTap,
      semanticLabel: label,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        width: 48,
        height: 48,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: isOn ? onColor.withValues(alpha: 0.16) : AppPalette.surface,
          border: Border.all(
            color: isOn ? onColor.withValues(alpha: 0.5) : AppPalette.line,
          ),
        ),
        child: busy
            ? const CupertinoActivityIndicator()
            : SfSymbol(
                symbol,
                size: 20,
                color: isOn ? onColor : AppPalette.secondaryText,
              ),
      ),
    ),
  );
}

class _RoundButton extends StatelessWidget {
  const _RoundButton({
    required this.symbol,
    required this.label,
    required this.size,
    required this.onTap,
    this.isPrimary = false,
  });

  final String symbol;
  final String label;
  final double size;
  final VoidCallback onTap;
  final bool isPrimary;

  @override
  Widget build(BuildContext context) => TapArea(
    onTap: onTap,
    semanticLabel: label,
    child: Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: isPrimary ? shadedGradient(AppPalette.accent) : null,
        color: isPrimary ? null : AppPalette.surface,
        boxShadow: const [
          BoxShadow(
            color: Color(0x1A1B3A4B),
            blurRadius: 12,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: SfSymbol(
        symbol,
        size: size * 0.38,
        color: isPrimary ? AppPalette.onAccent : AppPalette.primaryText,
      ),
    ),
  );
}

/// ミニプレーヤー（Swift `MiniPlayerView`）。押すと再生シート。
class MiniPlayer extends StatelessWidget {
  const MiniPlayer({super.key});

  @override
  Widget build(BuildContext context) {
    final s = NotifierScope.of<LanguageSettings>(context).strings;
    final nowPlaying = NotifierScope.of<NowPlaying>(context);
    final store = NotifierScope.of<LibraryStore>(context);
    final episode = nowPlaying.episode!;
    final status = playbackStatus(nowPlaying, s, short: true);
    void tap(VoidCallback action) {
      provideFeedback(context);
      action();
    }

    return TapArea(
      onTap: () => tap(
        () => Navigator.of(context).push(
          CupertinoSheetRoute<void>(
            scrollableBuilder: (_, _) => const PlayerPane(isEmbedded: false),
          ),
        ),
      ),
      child: MiniPlayerFrame(
        child: Row(
          children: [
            ArtworkImage(
              url: episodeArtwork(store, episode),
              placeholderSymbol: 'waveform',
              size: 46,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                spacing: 2,
                children: [
                  Text(
                    episode.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppText.subheadline.semibold.copyWith(
                      color: AppPalette.primaryText,
                    ),
                  ),
                  if (status != null)
                    _StatusLabel(status: status, style: AppText.caption)
                  else
                    Text(
                      store.show(episode.showId)?.title ?? '',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppText.caption.copyWith(
                        color: AppPalette.secondaryText,
                      ),
                    ),
                ],
              ),
            ),
            _MiniButton(
              symbol: 'gobackward.15',
              label: s.playerSkipBack15,
              onTap: () => tap(() => nowPlaying.skip(-15)),
            ),
            TapArea(
              onTap: () => tap(nowPlaying.togglePlayPause),
              semanticLabel: nowPlaying.isPlaying
                  ? s.playerPause
                  : s.playerPlay,
              child: Container(
                width: 44,
                height: 44,
                margin: const EdgeInsets.symmetric(horizontal: 2),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: shadedGradient(AppPalette.accent),
                ),
                child: SfSymbol(
                  nowPlaying.isPlaying ? 'pause.fill' : 'play.fill',
                  size: 18,
                  color: AppPalette.onAccent,
                ),
              ),
            ),
            _MiniButton(
              symbol: 'goforward.15',
              label: s.playerSkipForward15,
              onTap: () => tap(() => nowPlaying.skip(15)),
            ),
          ],
        ),
      ),
    );
  }
}

/// 再生画面のダウンロード（Swift `PlayerView` のダウンロードボタン）。
class _DownloadChip extends StatelessWidget {
  const _DownloadChip({required this.episode});

  final Episode episode;

  @override
  Widget build(BuildContext context) {
    final downloads = NotifierScope.of<EpisodeDownloads>(context);
    final s = NotifierScope.of<LanguageSettings>(context).strings;
    final isDownloading = downloads.isDownloading(episode);
    final isDownloaded = !isDownloading && downloads.isDownloaded(episode);
    final progress = downloads.progress(episode);
    return _ToggleChip(
      symbol: isDownloaded ? 'checkmark.circle.fill' : 'arrow.down.circle',
      label: isDownloading
          ? (progress == null
                ? s.downloading
                : '${s.downloading} ${(progress * 100).round()}%')
          : isDownloaded
          ? s.downloaded
          : s.download,
      isOn: isDownloaded,
      onColor: AppPalette.success,
      busy: isDownloading,
      onTap: isDownloading
          ? null
          : () => toggleEpisodeDownload(context, episode),
    );
  }
}

class _MiniButton extends StatelessWidget {
  const _MiniButton({
    required this.symbol,
    required this.label,
    required this.onTap,
  });

  final String symbol;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => TapArea(
    onTap: onTap,
    semanticLabel: label,
    child: SizedBox(
      width: 38,
      height: 44,
      child: Center(
        child: SfSymbol(symbol, size: 20, color: AppPalette.primaryText),
      ),
    ),
  );
}

/// 接続待ち・配信元が遅い・止めた理由（どれも無ければ null）。ミニプレーヤーは短い文。
({String symbol, String text})? playbackStatus(
  NowPlaying nowPlaying,
  AppStrings s, {
  required bool short,
}) {
  if (nowPlaying.isWaitingForConnection) {
    return nowPlaying.isSourceSlow
        ? (symbol: 'tortoise', text: short ? s.sourceSlowShort : s.sourceSlow)
        : (
            symbol: 'wifi.exclamationmark',
            text: short ? s.waitingForConnectionShort : s.waitingForConnection,
          );
  }
  if (!nowPlaying.isPlaying) {
    switch (nowPlaying.notice) {
      case PlaybackNotice.sourceTooSlow:
        return (
          symbol: 'exclamationmark.triangle',
          text: short ? s.playbackStoppedSlowShort : s.playbackStoppedSlow,
        );
      case PlaybackNotice.stalledGaveUp:
        return (
          symbol: 'exclamationmark.triangle',
          text: short
              ? s.playbackStoppedStalledShort
              : s.playbackStoppedStalled,
        );
      case null:
        break;
    }
  }
  return null;
}

class _StatusLabel extends StatelessWidget {
  const _StatusLabel({required this.status, required this.style});

  final ({String symbol, String text}) status;
  final TextStyle style;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisAlignment: MainAxisAlignment.center,
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: 6,
    children: [
      SfSymbol(status.symbol, size: 13, color: AppPalette.warning),
      Flexible(
        child: Text(
          status.text,
          style: style.semibold.copyWith(color: AppPalette.warning),
        ),
      ),
    ],
  );
}

/// エピソードの画像。無ければ番組の画像（Swift の再生画面と同じ順）。
String? episodeArtwork(LibraryStore store, Episode episode) {
  final own = episode.artworkURL?.trim();
  if (own != null && own.isNotEmpty) return own;
  return store.show(episode.showId)?.artworkURL;
}
