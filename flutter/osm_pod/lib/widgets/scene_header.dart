import 'package:cupertino_ui/cupertino_ui.dart'
    show CupertinoTextField, OverlayVisibilityMode;
import 'package:flutter/services.dart' show TextInputAction;
import 'package:flutter/widgets.dart';

import '../theme/app_palette.dart';
import '../theme/app_text.dart';
import 'fitted_text.dart';
import 'sf_symbol.dart';
import 'tap_area.dart';

/// ライブラリ上部の青い帯に置く丸いボタン（白の半透明の丸に白い記号）。
class SceneHeaderButton extends StatelessWidget {
  const SceneHeaderButton({
    super.key,
    required this.symbol,
    required this.semanticLabel,
    required this.onTap,
    this.isOn = true,
    this.buttonKey,
  });

  final String symbol;
  final String semanticLabel;
  final VoidCallback? onTap;

  /// オフの切り替え（ランダムなど）は薄く出す。押せないとき（[onTap] が null）も薄い。
  final bool isOn;

  /// 「…」メニューの位置合わせに使う。
  final GlobalKey? buttonKey;

  @override
  Widget build(BuildContext context) {
    final active = isOn && onTap != null;
    return TapArea(
      key: buttonKey,
      onTap: onTap,
      semanticLabel: semanticLabel,
      child: Container(
        width: 38,
        height: 38,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: AppPalette.onHero.withValues(alpha: active ? 0.22 : 0.1),
          border: Border.all(
            color: AppPalette.onHero.withValues(alpha: active ? 0.35 : 0.15),
            width: 0.8,
          ),
        ),
        child: SfSymbol(
          symbol,
          size: 16,
          weight: SfWeight.semibold,
          color: AppPalette.onHero.withValues(alpha: active ? 1 : 0.5),
        ),
      ),
    );
  }
}

/// ライブラリ上部の帯。左に大きな題、右にボタン、下に検索欄。地はブランド青の濃淡で、下の角を丸める。
class SceneNavBar extends StatelessWidget {
  const SceneNavBar({
    super.key,
    required this.title,
    required this.trailing,
    required this.searchController,
    required this.searchPlaceholder,
    this.searchShortPlaceholder,
    this.searchFocusNode,
    this.onSearchSubmitted,
  });

  final String title;
  final List<Widget> trailing;
  final TextEditingController searchController;
  final FocusNode? searchFocusNode;
  final String searchPlaceholder;

  /// 案内文が入らないときの短い文。
  final String? searchShortPlaceholder;
  final ValueChanged<String>? onSearchSubmitted;

  static const bottomRadius = 28.0;

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    return DecoratedBox(
      decoration: const ShapeDecoration(
        gradient: AppPalette.hero,
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.vertical(
            bottom: Radius.circular(bottomRadius),
          ),
        ),
        shadows: [
          BoxShadow(
            color: Color(0x332B3F73),
            blurRadius: 20,
            offset: Offset(0, 6),
          ),
        ],
      ),
      child: Padding(
        padding: EdgeInsets.fromLTRB(20, top + 6, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              height: 48,
              child: Row(
                children: [
                  Expanded(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        title,
                        style: AppText.body.copyWith(
                          fontSize: 32,
                          height: 38 / 32,
                          letterSpacing: -0.8,
                          fontWeight: FontWeight.w800,
                          color: AppPalette.onHero,
                        ),
                      ),
                    ),
                  ),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    spacing: 10,
                    children: trailing,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            SceneSearchField(
              controller: searchController,
              focusNode: searchFocusNode,
              placeholder: searchPlaceholder,
              shortPlaceholder: searchShortPlaceholder,
              onSubmitted: onSearchSubmitted,
            ),
          ],
        ),
      ),
    );
  }
}

/// 青い帯の上の検索欄（白の半透明の長円）。
class SceneSearchField extends StatelessWidget {
  const SceneSearchField({
    super.key,
    required this.controller,
    required this.placeholder,
    this.shortPlaceholder,
    this.focusNode,
    this.onSubmitted,
  });

  final TextEditingController controller;
  final FocusNode? focusNode;
  final String placeholder;

  /// 案内文が1行に入らないときに出す短い文（「検索」）。
  final String? shortPlaceholder;
  final ValueChanged<String>? onSubmitted;

  /// 虫めがね（左 14 + 16 + 8）と右の余白・消すボタンの幅。
  static const _chrome = 14.0 + 16 + 8 + 12 + 24;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) => _field(context, constraints.maxWidth),
  );

  Widget _field(BuildContext context, double width) {
    final hint = fitPlaceholder(
      context,
      candidates: [placeholder, ?shortPlaceholder],
      style: AppText.body.copyWith(color: AppPalette.onHeroSecondary),
      maxWidth: width - _chrome,
    );
    return Container(
      height: 44,
      decoration: ShapeDecoration(
        color: AppPalette.onHero.withValues(alpha: 0.16),
        shape: StadiumBorder(
          side: BorderSide(
            color: AppPalette.onHero.withValues(alpha: 0.28),
            width: 0.8,
          ),
        ),
      ),
      child: CupertinoTextField(
        controller: controller,
        focusNode: focusNode,
        placeholder: hint.text,
        placeholderStyle: hint.style,
        style: AppText.body.copyWith(color: AppPalette.onHero),
        cursorColor: AppPalette.onHero,
        decoration: null,
        textInputAction: TextInputAction.search,
        clearButtonMode: OverlayVisibilityMode.editing,
        onSubmitted: onSubmitted,
        padding: const EdgeInsets.only(right: 12),
        prefix: const Padding(
          padding: EdgeInsets.only(left: 14, right: 8),
          child: SfSymbol(
            'magnifyingglass',
            size: 16,
            weight: SfWeight.semibold,
            color: AppPalette.onHero,
          ),
        ),
      ),
    );
  }
}
