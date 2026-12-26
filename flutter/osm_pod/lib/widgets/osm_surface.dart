import 'package:flutter/widgets.dart';

import '../theme/app_palette.dart';
import 'sf_symbol.dart';

/// 白い角丸の面。細い縁と淡い影を付ける（osmStroll と同じ）。選んでいるときは縁と地を青くする。
class OsmSurface extends StatelessWidget {
  const OsmSurface({
    super.key,
    required this.child,
    this.radius = cornerRadius,
    this.isSelected = false,
  });

  static const cornerRadius = 20.0;

  final double radius;
  final bool isSelected;
  final Widget child;

  static ShapeDecoration decoration({
    double radius = cornerRadius,
    bool isSelected = false,
  }) => ShapeDecoration(
    color: isSelected ? AppPalette.selectedSurface : AppPalette.surface,
    shape: RoundedSuperellipseBorder(
      borderRadius: BorderRadius.circular(radius),
      side: BorderSide(
        color: isSelected ? AppPalette.accent : AppPalette.line,
        width: isSelected ? 2 : 1,
      ),
    ),
    shadows: [
      BoxShadow(
        color: isSelected ? const Color(0x1F1B3A4B) : const Color(0x0F1B3A4B),
        blurRadius: isSelected ? 14 : 10,
        offset: const Offset(0, 3),
      ),
    ],
  );

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: decoration(radius: radius, isSelected: isSelected),
    child: ClipRSuperellipse(
      borderRadius: BorderRadius.circular(radius),
      child: child,
    ),
  );
}

/// [color] から、少し暗い色への濃淡。
LinearGradient shadedGradient(Color color, {double darkness = 0.25}) =>
    LinearGradient(
      colors: [color, Color.lerp(color, const Color(0xFF000000), darkness)!],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    );

/// 色の濃淡で塗った角丸（または丸）に、白い記号。フォルダ・メニュー・設定の行の頭に置く。
class GradientBadge extends StatelessWidget {
  const GradientBadge({
    super.key,
    required this.symbol,
    required this.color,
    this.gradient,
    this.size = 36,
    this.isCircle = false,
  });

  final String symbol;
  final Color color;
  final Gradient? gradient;
  final double size;
  final bool isCircle;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    alignment: Alignment.center,
    decoration: isCircle
        ? BoxDecoration(
            shape: BoxShape.circle,
            gradient: gradient ?? shadedGradient(color),
          )
        : ShapeDecoration(
            gradient: gradient ?? shadedGradient(color),
            shape: RoundedSuperellipseBorder(
              borderRadius: BorderRadius.circular(size * 0.3),
            ),
            shadows: [
              BoxShadow(
                color: color.withValues(alpha: 0.35),
                blurRadius: 8,
                offset: const Offset(0, 3),
              ),
            ],
          ),
    child: SfSymbol(
      symbol,
      size: size * 0.45,
      weight: SfWeight.semibold,
      color: AppPalette.onAccent,
    ),
  );
}

/// 小さな丸い印（新着・途中）。
class StatusDot extends StatelessWidget {
  const StatusDot(this.color, {super.key, this.size = 8});

  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: color,
      shape: BoxShape.circle,
      boxShadow: [
        BoxShadow(color: color.withValues(alpha: 0.5), blurRadius: 4),
      ],
    ),
    child: SizedBox.square(dimension: size),
  );
}
