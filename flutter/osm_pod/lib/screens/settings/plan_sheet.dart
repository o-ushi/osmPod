import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoActivityIndicator;
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../../data/plan_limits.dart';
import '../../settings/language_settings.dart';
import '../../settings/plan_store.dart';
import '../../state/notifier_scope.dart';
import '../../state/purchases.dart';
import '../../theme/app_palette.dart';
import '../../theme/app_text.dart';
import '../../widgets/osm_surface.dart';
import '../../widgets/settings_parts.dart';
import '../../widgets/sf_symbol.dart';
import '../../widgets/sheet.dart';
import '../../widgets/subpage.dart';
import '../../widgets/tap_area.dart';

/// プラン（Swift `PlanManagementView`）。今のプラン・件数の上限・アップグレードと復元。
/// 開発用のプラン切り替えは、開発用の署名で入れたアプリ（Xcode から入れた版・シミュレータ）にだけ出す
/// （osmStroll と同じ）。App Store と TestFlight の版には出ない。設定の開発者モード（最下部を7回）とは別物。
class PlanSheet {
  static Future<void> open(BuildContext context) => pushSheet<void>(
    context,
    (_, controller) => SheetPages(root: PlanPage(controller: controller)),
  );
}

class PlanPage extends StatefulWidget {
  const PlanPage({super.key, this.controller});

  final ScrollController? controller;

  /// テストから切り替えを出し分けるため。ふだんは [PlanStore.isDeveloperBuild] で決まる。
  @visibleForTesting
  static bool showsDeveloperSection = kDebugMode;

  @override
  State<PlanPage> createState() => _PlanPageState();
}

class _PlanPageState extends State<PlanPage> {
  var _isPurchasing = false;
  var _isRestoring = false;

  bool get _busy => _isPurchasing || _isRestoring;

  Future<void> _notice(String message) {
    final s = NotifierScope.read<LanguageSettings>(context).strings;
    return showMessage(context, title: s.planNoticeTitle, message: message);
  }

  /// 購入（Swift `performPurchase`）。取り消し・承認待ちは何も出さない。
  Future<void> _purchase() async {
    final purchases = NotifierScope.read<Purchases>(context);
    final s = NotifierScope.read<LanguageSettings>(context).strings;
    setState(() => _isPurchasing = true);
    String? message;
    try {
      final result = await purchases.purchase();
      message = switch (result.outcome) {
        PurchaseOutcome.purchased => s.planPurchaseSuccess,
        PurchaseOutcome.cancelled || PurchaseOutcome.pending => null,
        PurchaseOutcome.productNotFound => s.purchaseProductNotFound,
        PurchaseOutcome.unverified => s.purchaseVerificationFailed(
          result.detail,
        ),
        PurchaseOutcome.network => s.planPurchaseErrorNetwork,
        PurchaseOutcome.unavailable => s.planPurchaseErrorUnavailable,
        PurchaseOutcome.failed => s.planPurchaseErrorGeneric,
      };
    } on Object {
      message = s.planPurchaseErrorGeneric;
    }
    if (!mounted) return;
    setState(() => _isPurchasing = false);
    if (message != null) await _notice(message);
  }

  /// 復元（Swift `performRestore`）。
  Future<void> _restore() async {
    final purchases = NotifierScope.read<Purchases>(context);
    final s = NotifierScope.read<LanguageSettings>(context).strings;
    setState(() => _isRestoring = true);
    var restored = false;
    try {
      restored = await purchases.restore();
    } on Object {
      restored = false;
    }
    if (!mounted) return;
    setState(() => _isRestoring = false);
    await _notice(restored ? s.planRestoreSuccess : s.planRestoreNothingFound);
  }

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    final plan = NotifierScope.of<PlanStore>(context);
    final s = NotifierScope.of<LanguageSettings>(context).strings;
    final isFree = plan.isFree;
    Widget limit(String title, String symbol, int count) => OsmSettingsRow(
      title: title,
      symbol: symbol,
      symbolColor: isFree ? const Color(0xFFFF9500) : AppPalette.success,
      trailing: Text(
        isFree ? s.planLimitCountUnit(count) : s.planUnlimited,
        style: (isFree ? AppText.body.semibold : AppText.body).copyWith(
          color: isFree ? const Color(0xFFFF9500) : AppPalette.secondaryText,
        ),
      ),
    );
    return SheetPage(
      closeOnTrailing: true,
      title: s.planManagementTitle,
      controller: controller,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
          child: OsmSurface(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Row(
                spacing: 16,
                children: [
                  ClipRSuperellipse(
                    borderRadius: BorderRadius.circular(13),
                    child: Image.asset(
                      'assets/images/app_icon.png',
                      width: 60,
                      height: 60,
                    ),
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: 4,
                      children: [
                        Text(
                          s.planCurrentPlanLabel,
                          style: AppText.caption.copyWith(
                            color: AppPalette.secondaryText,
                          ),
                        ),
                        Text(
                          isFree ? s.planNameFree : s.planNamePremium,
                          style: AppText.title2.semibold.copyWith(
                            color: isFree
                                ? AppPalette.primaryText
                                : const Color(0xFFFF9500),
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (!isFree)
                    const SfSymbol(
                      'crown.fill',
                      size: 26,
                      color: Color(0xFFFF9500),
                    ),
                ],
              ),
            ),
          ),
        ),
        OsmSettingsSection(
          footer: isFree
              ? '${s.planFreeShowLimitFooterFormat.replaceFirst('%d', '${PlanLimits.freeShowLimit}')}\n'
                    '${s.planFreeFolderLimitFooterFormat.replaceFirst('%d', '${PlanLimits.freeFolderLimit}')}'
              : null,
          rows: [
            limit(
              s.planShowLimitLabel,
              'dot.radiowaves.left.and.right',
              PlanLimits.freeShowLimit,
            ),
            limit(s.planFolderLimitLabel, 'folder', PlanLimits.freeFolderLimit),
          ],
        ),
        if (isFree)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
            child: Column(
              spacing: 6,
              children: [
                _UpgradeButton(
                  title: _isPurchasing ? s.planProcessing : s.planUpgradeButton,
                  busy: _isPurchasing,
                  onTap: _busy ? null : _purchase,
                ),
                TapArea(
                  onTap: _busy ? null : _restore,
                  semanticLabel: _isRestoring
                      ? s.planRestoring
                      : s.planRestorePurchases,
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      spacing: 8,
                      children: [
                        if (_isRestoring)
                          const CupertinoActivityIndicator(radius: 8),
                        Text(
                          _isRestoring
                              ? s.planRestoring
                              : s.planRestorePurchases,
                          style: AppText.body.copyWith(
                            color: AppPalette.secondaryText,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        if (PlanPage.showsDeveloperSection || plan.isDeveloperBuild)
          OsmSettingsSection(
            header: s.planDeveloperSectionTitle,
            footer: s.planDeveloperFooter,
            rows: [
              SegmentRow<AppPlan>(
                title: s.planDeveloperTestPlan,
                values: AppPlan.values,
                labelOf: (p) =>
                    p == AppPlan.free ? s.planNameFree : s.planNamePremium,
                selected: plan.plan,
                onChanged: plan.setPlan,
              ),
            ],
          ),
      ],
    );
  }
}

/// アップグレードのボタン（osmStroll のプレミアムと同じ、オレンジ → ピンク）。
class _UpgradeButton extends StatelessWidget {
  const _UpgradeButton({
    required this.title,
    required this.onTap,
    this.busy = false,
  });

  final String title;
  final VoidCallback? onTap;
  final bool busy;

  @override
  Widget build(BuildContext context) => TapArea(
    onTap: onTap,
    semanticLabel: title,
    child: Container(
      height: 54,
      decoration: ShapeDecoration(
        gradient: AppPalette.premium,
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(16),
        ),
        shadows: const [
          BoxShadow(
            color: Color(0x40FF6B3D),
            blurRadius: 14,
            offset: Offset(0, 6),
          ),
        ],
      ),
      alignment: Alignment.center,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 8,
        children: [
          if (busy)
            const CupertinoActivityIndicator(color: Color(0xFFFFFFFF))
          else
            const SfSymbol('crown.fill', size: 17, color: Color(0xFFFFFFFF)),
          Text(
            title,
            style: AppText.headline.copyWith(color: const Color(0xFFFFFFFF)),
          ),
        ],
      ),
    ),
  );
}
