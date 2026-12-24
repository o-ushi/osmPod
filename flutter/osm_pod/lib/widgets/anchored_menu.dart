import 'package:flutter/widgets.dart';

import '../theme/app_palette.dart';
import '../theme/app_text.dart';
import 'osm_surface.dart';
import 'sf_symbol.dart';
import 'tap_area.dart';
import 'fitted_text.dart';

class AnchoredMenuItem<T> {
  const AnchoredMenuItem(
    this.title, {
    required this.value,
    this.isChecked = false,
    this.symbol,
    this.isDestructive = false,
    this.isEnabled = true,
  });

  final String title;
  final T value;
  final bool isChecked;

  /// 左に置く記号（長押しメニューの項目など）。
  final String? symbol;
  final bool isDestructive;
  final bool isEnabled;
}

Color _color(AnchoredMenuItem<Object?> item) => !item.isEnabled
    ? AppPalette.tertiaryText
    : item.isDestructive
    ? AppPalette.danger
    : AppPalette.primaryText;

/// 押したボタンの下に、選択肢の一覧を出す。外側を押すと閉じて null。
/// 下に入りきらないときは、ボタンの上に出す。
Future<T?> showAnchoredMenu<T>(
  BuildContext anchorContext,
  List<AnchoredMenuItem<T>> items,
) {
  final box = anchorContext.findRenderObject() as RenderBox?;
  final rect = box == null
      ? Rect.zero
      : box.localToGlobal(Offset.zero) & box.size;
  return Navigator.of(anchorContext, rootNavigator: true).push(
    PageRouteBuilder<T>(
      opaque: false,
      transitionDuration: const Duration(milliseconds: 120),
      reverseTransitionDuration: const Duration(milliseconds: 120),
      pageBuilder: (context, _, _) {
        final screen = MediaQuery.sizeOf(context);
        final width = screen.width;
        final below = rect.center.dy < screen.height / 2;
        return Stack(
          children: [
            Positioned.fill(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => Navigator.of(context).pop(),
              ),
            ),
            Positioned(
              top: below ? rect.bottom + 6 : null,
              bottom: below ? null : screen.height - rect.top + 6,
              right: (width - rect.right).clamp(12, width),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minWidth: 200, maxWidth: 280),
                child: OsmSurface(
                  radius: 16,
                  child: IntrinsicWidth(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (final (i, item) in items.indexed) ...[
                          if (i > 0)
                            Container(height: 1, color: AppPalette.separator),
                          TapArea(
                            onTap: item.isEnabled
                                ? () => Navigator.of(context).pop(item.value)
                                : null,
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 13,
                              ),
                              child: Row(
                                children: [
                                  if (item.symbol case final symbol?) ...[
                                    SfSymbol(
                                      symbol,
                                      size: 16,
                                      color: _color(item),
                                    ),
                                    const SizedBox(width: 12),
                                  ],
                                  Expanded(
                                    child: BalancedText(
                                      item.title,
                                      style: AppText.body.copyWith(
                                        color: _color(item),
                                      ),
                                    ),
                                  ),
                                  if (item.isChecked)
                                    const SfSymbol(
                                      'checkmark',
                                      size: 15,
                                      weight: SfWeight.semibold,
                                      color: AppPalette.accent,
                                    ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
      transitionsBuilder: (context, animation, _, child) =>
          FadeTransition(opacity: animation, child: child),
    ),
  );
}
