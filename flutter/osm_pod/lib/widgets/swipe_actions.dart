import 'package:flutter/widgets.dart';

import '../theme/app_palette.dart';
import 'sf_symbol.dart';
import 'tap_area.dart';

/// 行を左へスワイプすると、右に「削除」と「編集」が出る（Swift `TrailingSwipeActionsModifier`）。
/// 横に大きく動かしたときだけ反応し、縦のスクロールは邪魔しない。開いているときは行を押せない。
class SwipeActions extends StatefulWidget {
  const SwipeActions({
    super.key,
    required this.child,
    this.onEdit,
    this.onDelete,
    required this.editLabel,
    required this.deleteLabel,
  });

  final Widget child;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;
  final String editLabel;
  final String deleteLabel;

  static const buttonWidth = 72.0;

  @override
  State<SwipeActions> createState() => _SwipeActionsState();
}

class _SwipeActionsState extends State<SwipeActions>
    with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 220),
  );
  double _dragStart = 0;

  int get _buttonCount =>
      (widget.onEdit == null ? 0 : 1) + (widget.onDelete == null ? 0 : 1);
  double get _total => SwipeActions.buttonWidth * _buttonCount;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _close() => _controller.animateTo(0, curve: Curves.easeOut);

  void _run(VoidCallback action) {
    _close();
    action();
  }

  @override
  Widget build(BuildContext context) {
    if (_buttonCount == 0) return widget.child;
    return GestureDetector(
      onHorizontalDragStart: (_) => _dragStart = _controller.value,
      onHorizontalDragUpdate: (d) {
        _controller.value = (_controller.value - d.primaryDelta! / _total)
            .clamp(0, 1);
      },
      onHorizontalDragEnd: (d) {
        final v = d.primaryVelocity ?? 0;
        final open = v < -300 || (v <= 300 && _controller.value > 0.5);
        // 少し開いて戻したときも、指を離した位置で決める。
        if (_dragStart > 0 && v > 300) {
          _close();
        } else {
          _controller.animateTo(open ? 1 : 0, curve: Curves.easeOut);
        }
      },
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, child) {
          final offset = -_total * _controller.value;
          return ClipRect(
            child: Stack(
              children: [
                Positioned.fill(
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      if (widget.onDelete case final onDelete?)
                        _ActionButton(
                          symbol: 'trash.fill',
                          color: AppPalette.danger,
                          label: widget.deleteLabel,
                          onTap: () => _run(onDelete),
                        ),
                      if (widget.onEdit case final onEdit?)
                        _ActionButton(
                          symbol: 'pencil',
                          color: AppPalette.secondaryText,
                          label: widget.editLabel,
                          onTap: () => _run(onEdit),
                        ),
                    ],
                  ),
                ),
                Transform.translate(
                  offset: Offset(offset, 0),
                  child: ColoredBox(
                    color: AppPalette.surface,
                    child: IgnorePointer(
                      ignoring: _controller.value > 0,
                      child: child,
                    ),
                  ),
                ),
                if (_controller.value > 0)
                  Positioned(
                    left: 0,
                    top: 0,
                    bottom: 0,
                    right: _total,
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: _close,
                    ),
                  ),
              ],
            ),
          );
        },
        child: widget.child,
      ),
    );
  }
}

class _ActionButton extends StatelessWidget {
  const _ActionButton({
    required this.symbol,
    required this.color,
    required this.label,
    required this.onTap,
  });

  final String symbol;
  final Color color;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => TapArea(
    onTap: onTap,
    semanticLabel: label,
    child: Container(
      width: SwipeActions.buttonWidth,
      color: color,
      alignment: Alignment.center,
      child: SfSymbol(
        symbol,
        size: 17,
        weight: SfWeight.semibold,
        color: AppPalette.onHero,
      ),
    ),
  );
}
