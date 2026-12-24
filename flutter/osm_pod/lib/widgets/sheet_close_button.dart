import 'package:flutter/widgets.dart';

import '../theme/app_palette.dart';
import 'sf_symbol.dart';
import 'tap_area.dart';

/// シートの閉じるボタン（`xmark`）。戻るボタンは出さない。置き場所は呼ぶ側のナビバーで決める。
class SheetCloseButton extends StatelessWidget {
  const SheetCloseButton({
    super.key,
    required this.onTap,
    required this.semanticLabel,
  });

  final VoidCallback? onTap;
  final String semanticLabel;

  @override
  Widget build(BuildContext context) => TapArea(
    onTap: onTap,
    semanticLabel: semanticLabel,
    child: Container(
      width: 36,
      height: 36,
      margin: const EdgeInsets.all(4),
      decoration: const BoxDecoration(
        color: AppPalette.fill,
        shape: BoxShape.circle,
      ),
      alignment: Alignment.center,
      child: const SfSymbol(
        'xmark',
        size: 14,
        weight: SfWeight.bold,
        color: AppPalette.secondaryText,
      ),
    ),
  );
}
