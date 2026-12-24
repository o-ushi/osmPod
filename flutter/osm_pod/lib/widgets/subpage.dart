import 'package:flutter/widgets.dart';

import '../theme/app_palette.dart';
import '../theme/app_text.dart';
import 'osm_surface.dart';
import 'fitted_text.dart';
import 'sf_symbol.dart';
import 'trailing_row.dart';
import 'status_bar.dart';
import 'tap_area.dart';

/// 設定・ヘルプ・番組追加などのサブ画面の土台。地は淡い灰青、題は中央。
class OsmSubpageScaffold extends StatelessWidget {
  const OsmSubpageScaffold({
    super.key,
    required this.title,
    required this.body,
    this.leading,
    this.trailing,
    this.includesTopSafeArea = false,
  });

  final String title;
  final Widget body;
  final Widget? leading;
  final Widget? trailing;

  /// 全画面で出すときは true（ステータスバーの下から始める）。シートの中では false。
  final bool includesTopSafeArea;

  @override
  Widget build(BuildContext context) {
    final top = includesTopSafeArea ? MediaQuery.paddingOf(context).top : 0.0;
    return SubpageStatusBar(
      child: ColoredBox(
        color: AppPalette.background,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(height: top),
            SizedBox(
              height: 56,
              child: NavigationToolbar(
                leading: leading == null
                    ? null
                    : Padding(
                        padding: const EdgeInsets.only(left: 8),
                        child: leading,
                      ),
                // iOS の題の帯と同じく、文字の大きさの設定では大きくしない。
                // 入りきらない題は少し縮めてから「…」で切る。
                middle: MediaQuery.withNoTextScaling(
                  child: ShrinkingText(
                    title,
                    style: AppText.headline.copyWith(
                      color: AppPalette.primaryText,
                    ),
                  ),
                ),
                trailing: trailing == null
                    ? null
                    : Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: trailing,
                      ),
              ),
            ),
            Expanded(child: body),
          ],
        ),
      ),
    );
  }
}

/// 白い角丸のグループ（osmStroll の `OsmFormSection` と同じ形）。見出しは太い紺、注記は灰色。
class OsmSettingsSection extends StatelessWidget {
  const OsmSettingsSection({
    super.key,
    required this.rows,
    this.header,
    this.footer,
  });

  final String? header;
  final String? footer;
  final List<Widget> rows;

  static const rowInset = 20.0;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (header != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(6, 0, 6, 10),
              child: Text(
                header!,
                style: AppText.headline.copyWith(color: AppPalette.primaryText),
              ),
            ),
          OsmSurface(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final (i, row) in rows.indexed) ...[
                  if (i > 0)
                    Container(
                      height: 1,
                      margin: const EdgeInsets.symmetric(horizontal: rowInset),
                      color: AppPalette.separator,
                    ),
                  row,
                ],
              ],
            ),
          ),
          if (footer != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(6, 9, 6, 0),
              child: noteText(
                footer!,
                style: AppText.footnote.copyWith(
                  color: AppPalette.secondaryText,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// グループの1行（左に題、右に任意の部品）。[symbol] を渡すと左に色の濃淡バッジを置く。
class OsmSettingsRow extends StatelessWidget {
  const OsmSettingsRow({
    super.key,
    required this.title,
    this.trailing,
    this.symbol,
    this.symbolColor = AppPalette.brandBlue,
    this.onTap,
    this.opensPage = false,
    this.titleColor,
  });

  final String title;

  /// 題の色（消す操作は赤）。
  final Color? titleColor;
  final Widget? trailing;
  final String? symbol;
  final Color symbolColor;
  final VoidCallback? onTap;

  /// 次の画面へ進む行（右に `>`）。
  final bool opensPage;

  @override
  Widget build(BuildContext context) {
    final titleText = BalancedText(
      title,
      style: AppText.body.copyWith(color: titleColor ?? AppPalette.primaryText),
    );
    final row = ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 54),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: OsmSettingsSection.rowInset - 4,
          vertical: 8,
        ),
        child: Row(
          children: [
            if (symbol case final symbol?) ...[
              GradientBadge(symbol: symbol, color: symbolColor, size: 30),
              const SizedBox(width: 12),
            ] else
              const SizedBox(width: 4),
            Expanded(
              // 題と右の部品が1行に並ばないときは、右の部品を次の行の右端へ回す
              // （題が押されて「Factory Reset時に／iCloud…」と折り返さないように）。
              child: switch (trailing) {
                final trailing? => TrailingRow(
                  lead: titleText,
                  trailing: trailing,
                ),
                null => titleText,
              },
            ),
            if (opensPage) ...[
              const SizedBox(width: 8),
              const SfSymbol(
                'chevron.right',
                size: 13,
                weight: SfWeight.semibold,
                color: AppPalette.tertiaryText,
              ),
            ],
          ],
        ),
      ),
    );
    return onTap == null ? row : TapArea(onTap: onTap, child: row);
  }
}

/// 画面でいちばん大事な操作。幅いっぱいの、色の濃淡で塗ったボタン（osmStroll と同じ）。
class OsmPrimaryButton extends StatelessWidget {
  const OsmPrimaryButton({
    super.key,
    required this.title,
    required this.onTap,
    this.symbol,
    this.isProminent = true,
  });

  final String title;
  final String? symbol;
  final VoidCallback? onTap;

  /// false なら白い面に青い文字（控えめなほう）。
  final bool isProminent;

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    final color = !enabled
        ? AppPalette.secondaryText
        : isProminent
        ? AppPalette.onAccent
        : AppPalette.accent;
    return TapArea(
      onTap: onTap,
      child: Container(
        height: 54,
        decoration: isProminent && enabled
            ? ShapeDecoration(
                gradient: shadedGradient(AppPalette.accent),
                shape: RoundedSuperellipseBorder(
                  borderRadius: BorderRadius.circular(18),
                ),
                shadows: const [
                  BoxShadow(
                    color: Color(0x403D5993),
                    blurRadius: 14,
                    offset: Offset(0, 6),
                  ),
                ],
              )
            : enabled
            ? OsmSurface.decoration(radius: 18)
            : ShapeDecoration(
                color: AppPalette.fill,
                shape: RoundedSuperellipseBorder(
                  borderRadius: BorderRadius.circular(18),
                ),
              ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          spacing: 8,
          children: [
            if (symbol case final symbol?)
              SfSymbol(
                symbol,
                size: 17,
                weight: SfWeight.semibold,
                color: color,
              ),
            Flexible(
              child: Text(
                title,
                textAlign: TextAlign.center,
                style: AppText.headline.copyWith(color: color),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
