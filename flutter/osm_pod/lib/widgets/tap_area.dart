import 'package:flutter/widgets.dart';

/// 押したあいだ薄くなる、押せる領域（SwiftUI の plain ボタン相当）。
/// [onTap] が null なら押せない。
class TapArea extends StatefulWidget {
  const TapArea({
    super.key,
    required this.onTap,
    required this.child,
    this.semanticLabel,
    this.isSelected,
  });

  final VoidCallback? onTap;
  final Widget child;
  final String? semanticLabel;

  /// 選べる項目なら、選ばれているか（読み上げ用）。
  final bool? isSelected;

  @override
  State<TapArea> createState() => _TapAreaState();
}

class _TapAreaState extends State<TapArea> {
  bool _pressed = false;

  void _set(bool value) {
    if (_pressed != value) setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onTap != null;
    return Semantics(
      // 中に別のボタンがあっても、まとめて一つの項目にしない（ミニプレーヤーの ▶︎ など）。
      container: true,
      button: true,
      enabled: enabled,
      label: widget.semanticLabel,
      selected: widget.isSelected,
      excludeSemantics: widget.semanticLabel != null,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        onTapDown: enabled ? (_) => _set(true) : null,
        onTapUp: enabled ? (_) => _set(false) : null,
        onTapCancel: enabled ? () => _set(false) : null,
        child: AnimatedOpacity(
          opacity: _pressed ? 0.35 : 1,
          duration: Duration(milliseconds: _pressed ? 0 : 150),
          child: widget.child,
        ),
      ),
    );
  }
}
