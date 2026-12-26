import 'package:flutter/painting.dart';

/// 配色。osmStroll の Flutter 版と同じ作り（白い面に紺の文字、地は淡い灰青）に、
/// osmPod のブランド青 `#3D5993` を軸にした濃淡の帯を足す。ライトモードのみ。
/// 2026-12-23 の利用者の指示で、Swift 版の配色（青い地にクリーム色のカード）から切り替えた。
abstract final class AppPalette {
  /// ブランド青。アプリアイコンと同じ。
  static const brandBlue = Color(0xFF3D5993);

  /// ボタン・リンク・選択の色。
  static const accent = brandBlue;

  /// 塗った色の上の文字と記号。
  static const onAccent = Color(0xFFFFFFFF);

  /// 画面とシートの地。
  static const background = Color(0xFFF5F7FA);

  /// カードの面と縁。
  static const surface = Color(0xFFFFFFFF);
  static const line = Color(0xFFE3E8EE);
  static const selectedSurface = Color(0xFFEFF3FA);

  /// 見出しと本文の紺。
  static const primaryText = Color(0xFF1B3A4B);

  /// 説明の文字。
  static const secondaryText = Color(0xFF5F6B73);

  /// 効かないものと、右端の印。
  static const tertiaryText = Color(0xFFA9B4BD);

  /// 入力欄などの、薄い塗り。
  static const fill = Color(0x121B3A4B);
  static const separator = Color(0xFFEBEFF3);

  /// 青い帯の上の文字。
  static const onHero = Color(0xFFFFFFFF);
  static const onHeroSecondary = Color(0xBFFFFFFF);

  static const danger = Color(0xFFD63C4A);
  static const success = Color(0xFF3E8E64);

  /// 新着の点。
  static const newIndicator = Color(0xFF34C759);

  /// 途中まで聴いたエピソードの点。
  static const inProgress = Color(0xFFFFB300);

  /// 注意の文字（接続待ち・止めた理由）。白の上で読める濃さのオレンジ。
  static const warning = Color(0xFFB85C00);

  /// 再生済み（🔵）。
  static const played = Color(0xFF3B82F6);

  /// ⭐️ が付いている。
  static const star = Color(0xFFFFB300);

  /// プレミアムの濃淡（osmStroll と同じ）。
  static const premium = LinearGradient(
    colors: [Color(0xFFFF9500), Color(0xFFFF2D55)],
  );

  /// 「…」メニューとシートの後ろの暗幕。
  static const scrim = Color(0x591B3A4B);

  /// ライブラリ上部の帯の右下の色（濃い青）。
  static const heroEnd = Color(0xFF2B3F73);

  /// ライブラリ上部とスタートアップの帯。ブランド青から、少し紫寄りの濃い青へ。
  static const hero = LinearGradient(
    colors: [Color(0xFF4A6BB0), brandBlue, heroEnd],
    stops: [0, 0.45, 1],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  /// フォルダの記号ごとの色。自分で選んだ記号は青。
  static Color folderTint(String iconName) => switch (iconName) {
    'star' || 'star.fill' => const Color(0xFFFF9F0A),
    'clock' || 'clock.fill' => const Color(0xFF5E5CE6),
    'book.closed' || 'book' || 'graduationcap' => const Color(0xFF30B0A0),
    'heart' || 'heart.fill' => const Color(0xFFFF375F),
    'music.note' || 'headphones' => const Color(0xFFBF5AF2),
    'tray.and.arrow.down' => const Color(0xFF64A0DC),
    _ => brandBlue,
  };
}
