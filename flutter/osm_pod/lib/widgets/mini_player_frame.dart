import 'dart:ui' show ImageFilter;

import 'package:flutter/widgets.dart';

/// ミニプレーヤーの枠。ぼかした白い板に、柔らかい影。中身はステップ10で入れる。
class MiniPlayerFrame extends StatelessWidget {
  const MiniPlayerFrame({super.key, required this.child});

  final Widget child;

  static const cornerRadius = 20.0;

  @override
  Widget build(BuildContext context) {
    const radius = BorderRadius.all(Radius.circular(cornerRadius));
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: DecoratedBox(
        decoration: const ShapeDecoration(
          shape: RoundedSuperellipseBorder(borderRadius: radius),
          shadows: [
            BoxShadow(
              color: Color(0x2E1B3A4B),
              blurRadius: 24,
              offset: Offset(0, 8),
            ),
          ],
        ),
        child: ClipRSuperellipse(
          borderRadius: radius,
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
            child: DecoratedBox(
              decoration: const ShapeDecoration(
                color: Color(0xD9FFFFFF),
                shape: RoundedSuperellipseBorder(
                  borderRadius: radius,
                  side: BorderSide(color: Color(0xFFE3E8EE)),
                ),
              ),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                child: child,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
