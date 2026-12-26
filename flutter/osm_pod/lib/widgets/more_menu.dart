import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../theme/app_palette.dart';
import '../theme/app_text.dart';
import 'keyboard.dart';
import 'fitted_text.dart';
import 'osm_surface.dart';
import 'tap_area.dart';

/// 「…」メニューの1項目。
class MoreMenuItem {
  const MoreMenuItem({
    required this.symbol,
    required this.title,
    required this.onSelected,
    this.color = AppPalette.brandBlue,
    this.semanticLabel,
    this.isEnabled = true,
  });

  final String symbol;

  /// 記号の丸の色。
  final Color color;
  final String title;
  final String? semanticLabel;
  final bool isEnabled;
  final VoidCallback onSelected;
}

/// 「…」のアイコン一覧メニューを開く。ボタンの下に右端を揃えて出し、外側タップで閉じる。
/// 正は Swift 版 `MainView.moreMenuOverlay` と `MoreActionsMenu`。
/// 項目を選ぶと、メニューを閉じてから [MoreMenuItem.onSelected] を呼ぶ。
Future<void> showMoreMenu(
  BuildContext context, {
  required GlobalKey anchorKey,
  required List<MoreMenuItem> items,
}) {
  dismissKeyboard();
  final box = anchorKey.currentContext?.findRenderObject() as RenderBox?;
  final anchorBottom = box == null
      ? 0.0
      : box.localToGlobal(Offset(0, box.size.height)).dy;
  return Navigator.of(context, rootNavigator: true).push(
    PageRouteBuilder<void>(
      opaque: false,
      barrierDismissible: false,
      transitionDuration: const Duration(milliseconds: 120),
      reverseTransitionDuration: const Duration(milliseconds: 120),
      pageBuilder: (context, _, _) =>
          _MoreMenuOverlay(anchorBottom: anchorBottom, items: items),
      transitionsBuilder: (context, animation, _, child) => FadeTransition(
        opacity: CurvedAnimation(parent: animation, curve: Curves.easeOut),
        child: child,
      ),
    ),
  );
}

class _MoreMenuOverlay extends StatelessWidget {
  const _MoreMenuOverlay({required this.anchorBottom, required this.items});

  final double anchorBottom;
  final List<MoreMenuItem> items;

  static const screenMargin = 12.0;

  void _close(BuildContext context) => Navigator.of(context).pop();

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    return Stack(
      children: [
        Positioned.fill(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => _close(context),
            child: const ColoredBox(color: Color(0x261B3A4B)),
          ),
        ),
        Positioned(
          top: anchorBottom + 6,
          right: screenMargin,
          child: _MoreActionsMenu(
            items: items,
            availableWidth: width - screenMargin * 2,
            onSelect: (item) {
              _close(context);
              item.onSelected();
            },
          ),
        ),
      ],
    );
  }
}

class _MoreActionsMenu extends StatelessWidget {
  const _MoreActionsMenu({
    required this.items,
    required this.availableWidth,
    required this.onSelect,
  });

  final List<MoreMenuItem> items;
  final double availableWidth;
  final ValueChanged<MoreMenuItem> onSelect;

  static const columnCount = 4;
  static const buttonSize = 44.0;
  static const iconGap = 6.0;
  static const horizontalPadding = 10.0;
  static const verticalPadding = 8.0;
  static const maxItemWidth = 76.0;
  static const labelHeight = 26.0;

  double get _itemWidth {
    const gaps = iconGap * (columnCount - 1) + horizontalPadding * 2;
    return math.min(maxItemWidth, (availableWidth - gaps) / columnCount);
  }

  @override
  Widget build(BuildContext context) {
    final itemWidth = _itemWidth;
    final rows = <List<MoreMenuItem>>[
      for (var i = 0; i < items.length; i += columnCount)
        items.sublist(i, math.min(i + columnCount, items.length)),
    ];
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: horizontalPadding,
        vertical: verticalPadding + 6,
      ),
      decoration: const ShapeDecoration(
        color: AppPalette.surface,
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.all(Radius.circular(22)),
          side: BorderSide(color: AppPalette.line),
        ),
        shadows: [
          BoxShadow(
            color: Color(0x331B3A4B),
            blurRadius: 28,
            offset: Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 10,
        children: [
          // 横に並べるのは決まった幅の升なので、行（Row）ではなく Wrap で並べる。
          for (final row in rows)
            Wrap(
              spacing: iconGap,
              children: [for (final item in row) _item(item, itemWidth)],
            ),
        ],
      ),
    );
  }

  Widget _item(MoreMenuItem item, double itemWidth) => Opacity(
    opacity: item.isEnabled ? 1 : 0.4,
    child: TapArea(
      onTap: item.isEnabled ? () => onSelect(item) : null,
      semanticLabel: item.semanticLabel ?? item.title,
      child: SizedBox(
        width: itemWidth,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          spacing: 3,
          children: [
            GradientBadge(
              symbol: item.symbol,
              color: item.color,
              size: buttonSize,
            ),
            // 文字を大きくしても欠けないよう（3行まで）、高さは文字に合わせて伸ばす。
            // 2行になるときは語の切れ目で、行の長さをそろえて折り返す（「番組情報を更／新」にしない）。
            ConstrainedBox(
              constraints: const BoxConstraints(minHeight: labelHeight),
              child: BalancedText(
                item.title,
                textAlign: TextAlign.center,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: AppText.body.medium.copyWith(
                  fontSize: 10,
                  height: 13 / 10,
                  letterSpacing: 0,
                  color: AppPalette.primaryText,
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
