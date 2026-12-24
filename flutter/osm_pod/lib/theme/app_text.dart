import 'package:flutter/painting.dart';

import 'system_font.dart';

/// iOS の標準文字サイズ（Dynamic Type の既定）。字間は SF Pro の標準値。
/// 英数字は SF、日本語は端末の UI 用ヒラギノ（アプリに同梱しない）。
/// 太さは `copyWith(fontWeight:)` ではなく [AppTextWeight] で変える。
abstract final class AppText {
  static const body = TextStyle(
    fontSize: 17,
    height: 22 / 17,
    letterSpacing: -0.43,
    fontWeight: FontWeight.w400,
    leadingDistribution: TextLeadingDistribution.even,
    fontFamily: '.AppleSystemUIFont',
    fontFamilyFallback: [SystemJapaneseFont.regular],
  );
  static final headline = body.semibold;
  static final title2 = body.copyWith(
    fontSize: 22,
    height: 28 / 22,
    letterSpacing: -0.26,
  );
  static final title3 = body.copyWith(
    fontSize: 20,
    height: 25 / 20,
    letterSpacing: -0.45,
  );
  static final subheadline = body.copyWith(
    fontSize: 15,
    height: 20 / 15,
    letterSpacing: -0.23,
  );
  static final footnote = body.copyWith(
    fontSize: 13,
    height: 18 / 13,
    letterSpacing: -0.08,
  );
  static final caption = body.copyWith(
    fontSize: 12,
    height: 16 / 12,
    letterSpacing: 0,
  );
  static final caption2 = body.copyWith(
    fontSize: 11,
    height: 13 / 11,
    letterSpacing: 0.06,
  );
}

extension AppTextWeight on TextStyle {
  TextStyle get medium => copyWith(
    fontWeight: FontWeight.w500,
    fontFamilyFallback: const [SystemJapaneseFont.medium],
  );
  TextStyle get semibold => copyWith(
    fontWeight: FontWeight.w600,
    fontFamilyFallback: const [SystemJapaneseFont.semibold],
  );
}
