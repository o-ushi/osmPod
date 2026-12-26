import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/plan_limits.dart';

/// プラン。保存値は Swift 版 `AppPlan` の rawValue（`free` / `paid`）、キーは `osmPod_plan`。
enum AppPlan { free, paid }

/// 今のプラン（保存値）。App Store の権利との突き合わせは [Purchases]。
class PlanStore extends ChangeNotifier {
  PlanStore._(this._prefs, this._plan, this.isDeveloperBuild);

  static const storageKey = 'osmPod_plan';

  final SharedPreferencesAsync _prefs;
  AppPlan _plan;

  /// 開発用の署名で入れたアプリか（osmStroll と同じ）。true なら、プランの画面に切り替えを出し、
  /// App Store に権利が無くても FREE に戻さない（切り替えた PREMIUM を残すため）。
  final bool isDeveloperBuild;

  static Future<PlanStore> load(
    SharedPreferencesAsync prefs, {
    bool isDeveloperBuild = false,
  }) async {
    final raw = await prefs.getString(storageKey);
    final plan =
        AppPlan.values.where((p) => p.name == raw).firstOrNull ?? AppPlan.free;
    return PlanStore._(prefs, plan, isDeveloperBuild);
  }

  AppPlan get plan => _plan;
  bool get isPaid => _plan == AppPlan.paid;
  bool get isFree => _plan == AppPlan.free;

  void setPlan(AppPlan value) {
    if (value == _plan) return;
    _plan = value;
    notifyListeners();
    _prefs.setString(storageKey, value.name);
  }

  bool canRegisterAnotherShow(int showCount) =>
      PlanLimits.canRegisterAnotherShow(isPaid: isPaid, showCount: showCount);

  bool canCreateAnotherFolder(int folderCount) =>
      PlanLimits.canCreateAnotherFolder(
        isPaid: isPaid,
        folderCount: folderCount,
      );
}
