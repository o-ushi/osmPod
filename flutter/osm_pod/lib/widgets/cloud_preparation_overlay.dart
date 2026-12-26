import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoActivityIndicator;
import 'package:flutter/widgets.dart';

import '../l10n/app_strings.dart';
import '../playback/now_playing.dart';
import '../settings/language_settings.dart';
import '../state/notifier_scope.dart';
import '../theme/app_palette.dart';
import '../theme/app_text.dart';
import 'osm_surface.dart';

/// Dropbox などのファイルを取り寄せている間、固まって見えないよう進み具合を出す
/// （Swift `CloudFilePreparationOverlay`）。どの画面の上にも出るよう、アプリの一番上に置く。
class CloudPreparationOverlay extends StatelessWidget {
  const CloudPreparationOverlay({super.key});

  @override
  Widget build(BuildContext context) {
    final prep = NotifierScope.of<NowPlaying>(context).preparation;
    final s = NotifierScope.of<LanguageSettings>(context).strings;
    return IgnorePointer(
      ignoring: prep == null,
      child: AnimatedOpacity(
        opacity: prep == null ? 0 : 1,
        duration: const Duration(milliseconds: 200),
        child: prep == null
            ? const SizedBox.expand()
            : ColoredBox(
                color: AppPalette.scrim,
                child: Center(
                  child: Semantics(
                    container: true,
                    label: s.cloudFilePreparingTitle,
                    value: '${prep.fileName}, ${_progressText(prep, s)}',
                    child: ExcludeSemantics(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 300),
                        child: DecoratedBox(
                          decoration: OsmSurface.decoration(),
                          child: Padding(
                            padding: const EdgeInsets.all(24),
                            child: _Content(prep: prep),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
      ),
    );
  }

  static String _progressText(CloudPreparation prep, AppStrings s) {
    if (prep.isStartingPlayback) return s.cloudFilePreparingStartingPlayback;
    if (prep.percent case final percent?) {
      return s.cloudFilePreparingPercent(percent);
    }
    return s.cloudFilePreparingIndeterminate;
  }
}

class _Content extends StatelessWidget {
  const _Content({required this.prep});

  final CloudPreparation prep;

  @override
  Widget build(BuildContext context) {
    final s = NotifierScope.of<LanguageSettings>(context).strings;
    final secondary = AppText.caption.copyWith(color: AppPalette.secondaryText);
    return Column(
      mainAxisSize: MainAxisSize.min,
      spacing: 16,
      children: [
        Text(
          s.cloudFilePreparingTitle,
          style: AppText.headline.copyWith(color: AppPalette.primaryText),
        ),
        Text(
          prep.fileName,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center,
          style: AppText.subheadline.copyWith(color: AppPalette.secondaryText),
        ),
        if (prep.isStartingPlayback || prep.progress == null)
          const CupertinoActivityIndicator()
        else
          _Bar(value: prep.progress!),
        Text(
          CloudPreparationOverlay._progressText(prep, s),
          style: secondary.copyWith(
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
        Text(
          s.cloudFilePreparingMessage,
          textAlign: TextAlign.center,
          style: AppText.caption2.copyWith(color: AppPalette.tertiaryText),
        ),
      ],
    );
  }
}

class _Bar extends StatelessWidget {
  const _Bar({required this.value});

  final double value;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(3),
    child: SizedBox(
      height: 6,
      child: Stack(
        fit: StackFit.expand,
        children: [
          const ColoredBox(color: AppPalette.fill),
          FractionallySizedBox(
            alignment: Alignment.centerLeft,
            widthFactor: value.clamp(0, 1),
            child: const DecoratedBox(
              decoration: BoxDecoration(gradient: AppPalette.hero),
            ),
          ),
        ],
      ),
    ),
  );
}
