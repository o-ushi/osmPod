import 'package:flutter/widgets.dart';

import '../theme/app_palette.dart';
import '../theme/app_text.dart';
import 'osm_surface.dart';
import 'sf_symbol.dart';
import 'tap_area.dart';

/// ライブラリのフォルダカード。白い面に、記号の色の濃淡バッジ。
class OsmFolderCard extends StatelessWidget {
  const OsmFolderCard({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 16),
    child: OsmSurface(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: children,
      ),
    ),
  );
}

/// カードの中の区切り線。
class OsmCardDivider extends StatelessWidget {
  const OsmCardDivider({super.key, this.leading = 16});

  final double leading;

  @override
  Widget build(BuildContext context) => Container(
    height: 1,
    margin: EdgeInsets.only(left: leading, right: 16),
    color: AppPalette.separator,
  );
}

/// フォルダカードの見出し行。
class OsmFolderHeaderRow extends StatelessWidget {
  const OsmFolderHeaderRow({
    super.key,
    required this.name,
    required this.iconName,
    this.subtitle,
    this.isExpanded = true,
    this.hasChildren = false,
    this.hasNewEpisode = false,
    this.hasInProgressEpisode = false,
    this.onTap,
    this.trailing,
    this.badgeSize = 40,
    this.leadingInset = 14,
  });

  final String name;
  final String iconName;

  /// 子フォルダは小さめ。
  final double badgeSize;

  /// 子フォルダは深さに応じて字下げする。
  final double leadingInset;

  /// 名前の下の小さな説明（番組の数など）。
  final String? subtitle;
  final bool isExpanded;
  final bool hasChildren;
  final bool hasNewEpisode;
  final bool hasInProgressEpisode;
  final VoidCallback? onTap;

  /// 開閉の印の左に置く部品（「＋」など）。
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return TapArea(
      onTap: onTap,
      child: Padding(
        padding: EdgeInsets.fromLTRB(leadingInset, 12, 14, 12),
        child: Row(
          children: [
            GradientBadge(
              symbol: iconName,
              color: AppPalette.folderTint(iconName),
              size: badgeSize,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          name,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: AppText.headline.copyWith(
                            color: AppPalette.primaryText,
                          ),
                        ),
                      ),
                      if (hasNewEpisode) ...[
                        const SizedBox(width: 8),
                        const StatusDot(AppPalette.newIndicator),
                      ],
                      if (hasInProgressEpisode) ...[
                        const SizedBox(width: 6),
                        const StatusDot(AppPalette.inProgress),
                      ],
                    ],
                  ),
                  if (subtitle case final subtitle?)
                    Text(
                      subtitle,
                      style: AppText.footnote.copyWith(
                        color: AppPalette.secondaryText,
                      ),
                    ),
                ],
              ),
            ),
            ?trailing,
            if (hasChildren) ...[
              const SizedBox(width: 6),
              AnimatedRotation(
                turns: isExpanded ? 0.25 : 0,
                duration: const Duration(milliseconds: 200),
                child: const SfSymbol(
                  'chevron.right',
                  size: 13,
                  weight: SfWeight.semibold,
                  color: AppPalette.tertiaryText,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
