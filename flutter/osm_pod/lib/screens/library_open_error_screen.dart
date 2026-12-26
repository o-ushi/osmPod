import 'package:flutter/widgets.dart';

import '../settings/language_settings.dart';
import '../state/notifier_scope.dart';
import '../theme/app_palette.dart';
import '../theme/app_text.dart';
import '../widgets/osm_surface.dart';
import '../widgets/status_bar.dart';

/// データベースを開けなかったときの画面。ファイルは消さずに残し、そのことを伝える（ステップ5の決定）。
class LibraryOpenErrorScreen extends StatelessWidget {
  const LibraryOpenErrorScreen({super.key, required this.error});

  final Object error;

  @override
  Widget build(BuildContext context) {
    final s = NotifierScope.of<LanguageSettings>(context).strings;
    return SubpageStatusBar(
      child: ColoredBox(
        color: AppPalette.background,
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(28),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                spacing: 14,
                children: [
                  const GradientBadge(
                    symbol: 'exclamationmark.triangle.fill',
                    color: Color(0xFFFF9F0A),
                    size: 72,
                  ),
                  Text(
                    s.libraryOpenFailedTitle,
                    textAlign: TextAlign.center,
                    style: AppText.title3.semibold.copyWith(
                      color: AppPalette.primaryText,
                    ),
                  ),
                  Text(
                    s.libraryOpenFailedBody,
                    textAlign: TextAlign.center,
                    style: AppText.body.copyWith(
                      color: AppPalette.secondaryText,
                    ),
                  ),
                  Text(
                    '$error',
                    style: AppText.caption.copyWith(
                      color: AppPalette.tertiaryText,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
