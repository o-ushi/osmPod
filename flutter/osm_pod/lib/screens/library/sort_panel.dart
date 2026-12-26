import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoSwitch;
import 'package:flutter/widgets.dart';

import '../../settings/app_settings.dart';
import '../../settings/language_settings.dart';
import '../../state/notifier_scope.dart';
import '../../theme/app_palette.dart';
import '../../theme/app_text.dart';
import '../../widgets/feedback.dart';
import '../../widgets/keyboard.dart';
import '../../widgets/osm_surface.dart';
import '../../widgets/sf_symbol.dart';
import '../../widgets/tap_area.dart';
import '../../widgets/fitted_text.dart';

/// 並び替え（Swift `LibrarySortToolbarMenu`）。ボタンの下に右端を揃えて出し、外側を押すと閉じる。
/// Swift の iPhone はシートだったが、「…」メニューと同じ出し方にそろえた。
Future<void> showSortPanel(BuildContext anchorContext) {
  dismissKeyboard();
  final box = anchorContext.findRenderObject() as RenderBox?;
  final rect = box == null
      ? Rect.zero
      : box.localToGlobal(Offset.zero) & box.size;
  return Navigator.of(anchorContext, rootNavigator: true).push(
    PageRouteBuilder<void>(
      opaque: false,
      barrierColor: AppPalette.scrim,
      barrierDismissible: true,
      transitionDuration: const Duration(milliseconds: 140),
      reverseTransitionDuration: const Duration(milliseconds: 120),
      pageBuilder: (context, _, _) {
        final width = MediaQuery.sizeOf(context).width;
        return Stack(
          children: [
            Positioned.fill(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => Navigator.of(context).pop(),
              ),
            ),
            Positioned(
              top: rect.bottom + 8,
              right: (width - rect.right).clamp(12, width),
              child: const SizedBox(width: 312, child: _SortPanel()),
            ),
          ],
        );
      },
      transitionsBuilder: (context, animation, _, child) => FadeTransition(
        opacity: animation,
        child: ScaleTransition(
          alignment: Alignment.topRight,
          scale: Tween(
            begin: 0.94,
            end: 1.0,
          ).animate(CurvedAnimation(parent: animation, curve: Curves.easeOut)),
          child: child,
        ),
      ),
    ),
  );
}

class _SortPanel extends StatelessWidget {
  const _SortPanel();

  @override
  Widget build(BuildContext context) {
    final s = NotifierScope.of<LanguageSettings>(context).strings;
    final settings = NotifierScope.of<AppSettings>(context);
    void tap(VoidCallback change) {
      provideFeedback(context);
      change();
    }

    return OsmSurface(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            BalancedText(
              s.rootFolderReorderHint,
              style: AppText.caption.copyWith(color: AppPalette.secondaryText),
            ),
            const SizedBox(height: 18),
            _Group(
              title: s.subfoldersSection,
              symbol: 'folder',
              children: [
                _Choice(
                  title: s.date,
                  selected:
                      settings.folderOrderOption == FolderOrderOption.date,
                  onTap: () => tap(
                    () => settings.folderOrderOption = FolderOrderOption.date,
                  ),
                ),
                _Choice(
                  title: s.nameLabel,
                  selected:
                      settings.folderOrderOption == FolderOrderOption.name,
                  onTap: () => tap(
                    () => settings.folderOrderOption = FolderOrderOption.name,
                  ),
                ),
                _Ascending(
                  label: s.ascending,
                  value: settings.folderSortAscending,
                  onChanged: (v) => tap(() => settings.folderSortAscending = v),
                ),
              ],
            ),
            Container(
              height: 1,
              margin: const EdgeInsets.symmetric(vertical: 16),
              color: AppPalette.separator,
            ),
            _Group(
              title: s.episodes,
              symbol: 'waveform',
              children: [
                _Choice(
                  title: s.date,
                  selected:
                      settings.episodeOrderOption == EpisodeOrderOption.date,
                  onTap: () => tap(
                    () => settings.episodeOrderOption = EpisodeOrderOption.date,
                  ),
                ),
                _Choice(
                  title: s.nameLabel,
                  selected:
                      settings.episodeOrderOption == EpisodeOrderOption.name,
                  onTap: () => tap(
                    () => settings.episodeOrderOption = EpisodeOrderOption.name,
                  ),
                ),
                _Ascending(
                  label: s.ascending,
                  value: settings.episodeSortAscending,
                  onChanged: (v) =>
                      tap(() => settings.episodeSortAscending = v),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Group extends StatelessWidget {
  const _Group({
    required this.title,
    required this.symbol,
    required this.children,
  });

  final String title;
  final String symbol;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Row(
        children: [
          GradientBadge(symbol: symbol, color: AppPalette.brandBlue, size: 26),
          const SizedBox(width: 10),
          Text(
            title,
            style: AppText.subheadline.semibold.copyWith(
              color: AppPalette.primaryText,
            ),
          ),
        ],
      ),
      const SizedBox(height: 6),
      ...children,
    ],
  );
}

class _Choice extends StatelessWidget {
  const _Choice({
    required this.title,
    required this.selected,
    required this.onTap,
  });

  final String title;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => TapArea(
    onTap: onTap,
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 9),
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              style: AppText.body.medium.copyWith(
                color: AppPalette.primaryText,
              ),
            ),
          ),
          SizedBox(
            width: 18,
            child: selected
                ? const SfSymbol(
                    'checkmark',
                    size: 15,
                    weight: SfWeight.semibold,
                    color: AppPalette.accent,
                  )
                : null,
          ),
        ],
      ),
    ),
  );
}

class _Ascending extends StatelessWidget {
  const _Ascending({
    required this.label,
    required this.value,
    required this.onChanged,
  });

  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 4),
    child: Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: AppText.body.copyWith(color: AppPalette.primaryText),
          ),
        ),
        CupertinoSwitch(
          value: value,
          activeTrackColor: AppPalette.accent,
          onChanged: onChanged,
        ),
      ],
    ),
  );
}
