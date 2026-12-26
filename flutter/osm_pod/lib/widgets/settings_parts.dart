import 'package:cupertino_ui/cupertino_ui.dart'
    show CupertinoPageRoute, CupertinoSlidingSegmentedControl, CupertinoSwitch;
import 'package:flutter/widgets.dart';

import '../settings/language_settings.dart';
import '../state/notifier_scope.dart';
import '../theme/app_palette.dart';
import '../theme/app_text.dart';
import 'anchored_menu.dart';
import 'feedback.dart';
import 'osm_surface.dart';
import 'sf_symbol.dart';
import 'sheet_close_button.dart';
import 'subpage.dart';
import 'tap_area.dart';
import 'fitted_text.dart';

/// シートの中で、次の画面へ進めるようにする（設定 → 再生オプション など）。
/// 最初の画面には閉じるボタン、進んだ先には戻るボタンを [SheetPage] が出す。
class SheetPages extends StatelessWidget {
  const SheetPages({super.key, required this.root});

  final Widget root;

  @override
  Widget build(BuildContext context) => Navigator(
    onGenerateRoute: (_) => CupertinoPageRoute<void>(builder: (_) => root),
  );
}

/// シートの中の次の画面を開く。
Future<void> pushSheetPage(BuildContext context, Widget page) =>
    Navigator.of(context).push(CupertinoPageRoute<void>(builder: (_) => page));

/// シートの中の1画面。最初の画面なら左上に閉じる、進んだ先なら戻る。
class SheetPage extends StatelessWidget {
  const SheetPage({
    super.key,
    required this.title,
    required this.children,
    this.controller,
    this.trailing,
    this.bottom,
    this.closeOnTrailing = false,
  });

  final String title;
  final List<Widget> children;

  /// 閉じるを右上に置く（Swift のプラン管理は右上の ×）。
  final bool closeOnTrailing;

  /// シートを下へ引いて閉じるための [ScrollController]（最初の画面だけ）。
  final ScrollController? controller;
  final Widget? trailing;

  /// 一覧の下に固定で出すもの（知らせなど）。
  final Widget? bottom;

  @override
  Widget build(BuildContext context) {
    final s = NotifierScope.of<LanguageSettings>(context).strings;
    // 「進んだ先か」は、この画面が最初の画面かで決める。Navigator.canPop は上に画面が
    // 積まれている間も true になるので、そのとき作り直した最初の画面に戻るが出てしまう。
    final canPop = !(ModalRoute.of(context)?.isFirst ?? true);
    final list = ListView(
      controller: controller,
      padding: EdgeInsets.fromLTRB(
        0,
        8,
        0,
        MediaQuery.paddingOf(context).bottom + 24,
      ),
      children: children,
    );
    final close = SheetCloseButton(
      semanticLabel: s.close,
      onTap: () => Navigator.of(context, rootNavigator: true).pop(),
    );
    final closeRight = !canPop && closeOnTrailing;
    return OsmSubpageScaffold(
      title: title,
      leading: canPop
          ? SheetBackButton(
              label: s.back,
              onTap: () => Navigator.of(context).pop(),
            )
          : closeRight
          ? null
          : close,
      trailing: closeRight ? close : trailing,
      body: bottom == null
          ? list
          : Stack(
              children: [
                Positioned.fill(child: list),
                Positioned(left: 0, right: 0, bottom: 24, child: bottom!),
              ],
            ),
    );
  }
}

class SheetBackButton extends StatelessWidget {
  const SheetBackButton({super.key, required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => TapArea(
    onTap: onTap,
    semanticLabel: label,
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
        'chevron.left',
        size: 15,
        weight: SfWeight.bold,
        color: AppPalette.secondaryText,
      ),
    ),
  );
}

/// オン・オフの行。
class SwitchRow extends StatelessWidget {
  const SwitchRow({
    super.key,
    required this.title,
    required this.value,
    required this.onChanged,
    this.symbol,
    this.symbolColor = AppPalette.brandBlue,
  });

  final String title;
  final bool value;

  /// null なら押せない（薄くなる）。
  final ValueChanged<bool>? onChanged;
  final String? symbol;
  final Color symbolColor;

  @override
  Widget build(BuildContext context) => Semantics(
    // 見出しや注記と1つの項目にまとめない。
    container: true,
    toggled: value,
    enabled: onChanged != null,
    label: title,
    excludeSemantics: true,
    onTap: onChanged == null ? null : () => onChanged!(!value),
    child: Opacity(
      opacity: onChanged == null ? 0.45 : 1,
      child: OsmSettingsRow(
        title: title,
        symbol: symbol,
        symbolColor: symbolColor,
        // 行のどこを押しても切り替わる（題を押しても効く）。
        onTap: onChanged == null
            ? null
            : () {
                provideFeedback(context);
                onChanged!(!value);
              },
        trailing: CupertinoSwitch(
          value: value,
          activeTrackColor: AppPalette.accent,
          onChanged: onChanged == null
              ? null
              : (v) {
                  provideFeedback(context);
                  onChanged!(v);
                },
        ),
      ),
    ),
  );
}

/// いくつかから1つ選ぶ行（右に ✓）。キーボードは出ない。
class ChoiceRow extends StatelessWidget {
  const ChoiceRow({
    super.key,
    required this.title,
    required this.isSelected,
    required this.onTap,
    this.leading,
    this.subtitle,
  });

  final String title;
  final String? subtitle;
  final bool isSelected;
  final VoidCallback onTap;
  final Widget? leading;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    selected: isSelected,
    button: true,
    label: title,
    excludeSemantics: true,
    child: TapArea(
      onTap: () {
        provideFeedback(context);
        onTap();
      },
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 50),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
          child: Row(
            spacing: 12,
            children: [
              ?leading,
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 2,
                  children: [
                    Text(
                      title,
                      style: AppText.body.copyWith(
                        color: AppPalette.primaryText,
                        fontWeight: isSelected ? FontWeight.w600 : null,
                      ),
                    ),
                    if (subtitle case final subtitle?)
                      Text(
                        subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppText.caption2.copyWith(
                          color: AppPalette.secondaryText,
                        ),
                      ),
                  ],
                ),
              ),
              if (isSelected)
                const SfSymbol(
                  'checkmark.circle.fill',
                  size: 20,
                  color: AppPalette.accent,
                )
              else
                const SfSymbol(
                  'circle',
                  size: 20,
                  color: AppPalette.tertiaryText,
                ),
            ],
          ),
        ),
      ),
    ),
  );
}

/// 題と今の値を1行に出し、押すと選択肢の一覧を出す（Swift の Form の Picker と同じ形）。
class MenuPickerRow<T extends Object> extends StatelessWidget {
  const MenuPickerRow({
    super.key,
    required this.title,
    required this.values,
    required this.labelOf,
    required this.selected,
    required this.onChanged,
  });

  final String title;
  final List<T> values;
  final String Function(T value) labelOf;
  final T selected;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) => Builder(
    builder: (anchor) => Semantics(
      container: true,
      button: true,
      label: title,
      value: labelOf(selected),
      excludeSemantics: true,
      child: OsmSettingsRow(
        title: title,
        onTap: () async {
          provideFeedback(anchor);
          final picked = await showAnchoredMenu<T>(anchor, [
            for (final v in values)
              AnchoredMenuItem(labelOf(v), value: v, isChecked: v == selected),
          ]);
          if (picked != null && picked != selected) onChanged(picked);
        },
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 6,
          children: [
            Flexible(
              child: Text(
                labelOf(selected),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppText.body.copyWith(color: AppPalette.accent),
              ),
            ),
            const SfSymbol(
              'chevron.up.chevron.down',
              size: 13,
              color: AppPalette.accent,
              weight: SfWeight.semibold,
            ),
          ],
        ),
      ),
    ),
  );
}

/// 2〜3個から選ぶ横並び（日付の形、触覚の強さ など）。
class SegmentRow<T extends Object> extends StatelessWidget {
  const SegmentRow({
    super.key,
    this.title,
    required this.values,
    required this.labelOf,
    required this.selected,
    required this.onChanged,
  });

  /// 無いときは横並びだけ（Swift の `.segmented` は題を出さない）。
  final String? title;
  final List<T> values;
  final String Function(T value) labelOf;
  final T selected;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(20, 12, 20, 14),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 10,
      children: [
        if (title case final title?)
          Text(
            title,
            style: AppText.body.copyWith(color: AppPalette.primaryText),
          ),
        CupertinoSlidingSegmentedControl<T>(
          groupValue: selected,
          onValueChanged: (v) {
            if (v == null || v == selected) return;
            provideFeedback(context);
            onChanged(v);
          },
          children: {
            for (final v in values)
              v: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Text(
                  labelOf(v),
                  style: AppText.subheadline.copyWith(
                    color: AppPalette.primaryText,
                  ),
                ),
              ),
          },
        ),
      ],
    ),
  );
}

/// − と ＋ で数を変える行（シェイクで戻す秒数）。
class StepperRow extends StatelessWidget {
  const StepperRow({
    super.key,
    required this.title,
    required this.valueText,
    required this.onDecrement,
    required this.onIncrement,
    required this.decrementLabel,
    required this.incrementLabel,
  });

  final String title;
  final String valueText;
  final VoidCallback? onDecrement;
  final VoidCallback? onIncrement;
  final String decrementLabel;
  final String incrementLabel;

  @override
  Widget build(BuildContext context) {
    Widget button(String symbol, String label, VoidCallback? onTap) => TapArea(
      onTap: onTap == null
          ? null
          : () {
              provideFeedback(context);
              onTap();
            },
      semanticLabel: label,
      child: Container(
        width: 40,
        height: 36,
        decoration: ShapeDecoration(
          color: onTap == null ? AppPalette.fill : AppPalette.selectedSurface,
          shape: RoundedSuperellipseBorder(
            borderRadius: BorderRadius.circular(10),
          ),
        ),
        alignment: Alignment.center,
        child: SfSymbol(
          symbol,
          size: 15,
          weight: SfWeight.bold,
          color: onTap == null ? AppPalette.tertiaryText : AppPalette.accent,
        ),
      ),
    );
    return OsmSettingsRow(
      title: title,
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 8,
        children: [
          Semantics(
            liveRegion: true,
            child: Text(
              valueText,
              style: AppText.body.semibold.copyWith(
                color: AppPalette.secondaryText,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
          button('minus', decrementLabel, onDecrement),
          button('plus', incrementLabel, onIncrement),
        ],
      ),
    );
  }
}

/// 押すと中身が開く行（丸いバッジ・見出し・開閉の印）。閉じて始まる（Swift `OsmDisclosureRow`）。
class DisclosureRow extends StatefulWidget {
  const DisclosureRow({
    super.key,
    required this.title,
    required this.symbol,
    required this.color,
    required this.children,
  });

  final String title;
  final String symbol;
  final Color color;
  final List<Widget> children;

  @override
  State<DisclosureRow> createState() => _DisclosureRowState();
}

class _DisclosureRowState extends State<DisclosureRow> {
  var _isExpanded = false;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Semantics(
        expanded: _isExpanded,
        button: true,
        label: widget.title,
        excludeSemantics: true,
        child: TapArea(
          onTap: () {
            provideFeedback(context);
            setState(() => _isExpanded = !_isExpanded);
          },
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 18, 10),
            child: Row(
              spacing: 12,
              children: [
                GradientBadge(
                  symbol: widget.symbol,
                  color: widget.color,
                  size: 34,
                  isCircle: true,
                ),
                Expanded(
                  child: BalancedText(
                    widget.title,
                    style: AppText.headline.copyWith(
                      color: AppPalette.primaryText,
                    ),
                  ),
                ),
                AnimatedRotation(
                  turns: _isExpanded ? 0.25 : 0,
                  duration: const Duration(milliseconds: 180),
                  child: const SfSymbol(
                    'chevron.right',
                    size: 13,
                    weight: SfWeight.semibold,
                    color: AppPalette.tertiaryText,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      AnimatedSize(
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOut,
        alignment: Alignment.topCenter,
        child: _isExpanded
            ? Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: widget.children,
                ),
              )
            : const SizedBox(width: double.infinity),
      ),
    ],
  );
}

/// 番号付きの手順（Swift `OsmStepList`）。
class StepList extends StatelessWidget {
  const StepList({super.key, required this.steps, required this.color});

  final List<String> steps;
  final Color color;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(62, 0, 20, 8),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 8,
      children: [
        for (final (i, step) in steps.indexed)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 8,
            children: [
              SizedBox(
                width: 16,
                child: Text(
                  '${i + 1}',
                  style: AppText.subheadline.semibold.copyWith(color: color),
                ),
              ),
              Expanded(
                child: BalancedText(
                  step,
                  style: AppText.subheadline.copyWith(
                    color: AppPalette.secondaryText,
                  ),
                ),
              ),
            ],
          ),
      ],
    ),
  );
}

/// 下に短く出す知らせ（開発者モードの切り替えなど）。
class SheetToast extends StatelessWidget {
  const SheetToast({super.key, required this.message});

  final String message;

  @override
  Widget build(BuildContext context) => Center(
    child: Semantics(
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        decoration: ShapeDecoration(
          color: AppPalette.surface,
          shape: StadiumBorder(side: const BorderSide(color: AppPalette.line)),
          shadows: const [
            BoxShadow(
              color: Color(0x1F1B3A4B),
              blurRadius: 14,
              offset: Offset(0, 6),
            ),
          ],
        ),
        child: Text(
          message,
          style: AppText.subheadline.copyWith(color: AppPalette.primaryText),
        ),
      ),
    ),
  );
}
