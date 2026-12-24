import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoActivityIndicator;
import 'package:flutter/widgets.dart';

import '../data/episode_downloads.dart';
import '../data/models.dart';
import '../settings/language_settings.dart';
import '../state/notifier_scope.dart';
import '../theme/app_palette.dart';
import 'feedback.dart';
import 'sf_symbol.dart';
import 'sheet.dart';
import 'tap_area.dart';

/// ダウンロードする／消す（行のボタンと再生画面で同じものを使う）。失敗したら知らせる。
Future<void> toggleEpisodeDownload(
  BuildContext context,
  Episode episode,
) async {
  provideFeedback(context);
  final downloads = NotifierScope.read<EpisodeDownloads>(context);
  final s = NotifierScope.read<LanguageSettings>(context).strings;
  try {
    await downloads.toggle(episode);
  } on DownloadException catch (e) {
    if (!context.mounted) return;
    await showMessage(
      context,
      title: s.error,
      message: e.statusCode == null
          ? s.downloadInvalidSourceURL
          : s.downloadFailed,
    );
  } on Object {
    if (!context.mounted) return;
    await showMessage(context, title: s.error, message: s.downloadFailed);
  }
}

/// エピソードの行の小さなダウンロードボタン（Swift `EpisodeRowView`）。
/// 済みは緑の ✓、落としている間はくるくる。ネットの音声でなければ出さない。
class EpisodeDownloadButton extends StatelessWidget {
  const EpisodeDownloadButton({super.key, required this.episode});

  final Episode episode;

  @override
  Widget build(BuildContext context) {
    if (!EpisodeDownloads.canDownload(episode)) {
      return const SizedBox(width: 24, height: 24);
    }
    final downloads = NotifierScope.of<EpisodeDownloads>(context);
    final s = NotifierScope.of<LanguageSettings>(context).strings;
    final isDownloading = downloads.isDownloading(episode);
    final isDownloaded = !isDownloading && downloads.isDownloaded(episode);
    return TapArea(
      onTap: isDownloading
          ? null
          : () => toggleEpisodeDownload(context, episode),
      semanticLabel: isDownloaded ? s.downloaded : s.download,
      isSelected: isDownloaded,
      child: SizedBox(
        width: 24,
        height: 24,
        child: Center(
          child: isDownloading
              ? const CupertinoActivityIndicator(radius: 7)
              : SfSymbol(
                  isDownloaded ? 'checkmark.circle.fill' : 'arrow.down.circle',
                  size: 16,
                  color: isDownloaded
                      ? AppPalette.success
                      : AppPalette.tertiaryText,
                ),
        ),
      ),
    );
  }
}
