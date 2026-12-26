import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../settings/plan_store.dart';

/// 購入の結果。
enum PurchaseOutcome {
  purchased,
  cancelled,
  pending,
  productNotFound,
  unverified,
  network,
  unavailable,
  failed,
}

/// StoreKit への窓口。テストでは差し替える。
abstract class StoreGateway {
  Future<bool> isEntitled();
  Future<({PurchaseOutcome outcome, String detail})> purchase();
  Future<bool> restore();

  /// 他の端末での購入・承認待ちの完了（true）、返金（false）。
  Stream<bool> get updates;
}

class ChannelStoreGateway implements StoreGateway {
  static const _channel = MethodChannel('osm_pod/store');
  static const _events = EventChannel('osm_pod/store/updates');

  @override
  Future<bool> isEntitled() async =>
      await _channel.invokeMethod<bool>('isEntitled') ?? false;

  @override
  Future<({PurchaseOutcome outcome, String detail})> purchase() async {
    final raw = await _channel.invokeMethod<String>('purchase') ?? 'failed';
    final i = raw.indexOf(':');
    final code = i < 0 ? raw : raw.substring(0, i);
    final detail = i < 0 ? '' : raw.substring(i + 1);
    final outcome =
        PurchaseOutcome.values.where((o) => o.name == code).firstOrNull ??
        PurchaseOutcome.failed;
    return (outcome: outcome, detail: detail);
  }

  @override
  Future<bool> restore() async =>
      await _channel.invokeMethod<bool>('restore') ?? false;

  @override
  Stream<bool> get updates =>
      _events.receiveBroadcastStream().map((e) => e == true);
}

/// 購入と復元（Swift `PlanStore` の StoreKit の部分）。プランは [PlanStore] に保存する。
/// - 起動時・前面に戻ったときに、App Store の権利とプランを合わせる。権利が無ければ FREE に戻す
///   （返金・失効のあとも PREMIUM のまま残らないように。Swift `syncPlanWithStore` と同じ）。
///   ただし開発用の署名のアプリでは戻さない（開発用に切り替えた PREMIUM を残す。osmStroll と同じ）。
/// - 購入前は FREE（[PlanStore] の既定）。
class Purchases extends ChangeNotifier {
  Purchases(this._plan, this._store);

  final PlanStore _plan;
  final StoreGateway _store;
  StreamSubscription<bool>? _sub;

  void start() {
    _sub = _store.updates.listen((entitled) {
      // 返金の知らせは、権利をもう一度見て決める（他に有効な取引が残っている場合がある）。
      if (entitled) {
        _plan.setPlan(AppPlan.paid);
      } else {
        unawaited(syncPlanWithStore());
      }
    });
  }

  Future<void> syncPlanWithStore() async {
    try {
      final entitled = await _store.isEntitled();
      if (entitled) {
        _plan.setPlan(AppPlan.paid);
      } else if (_plan.isPaid && !_plan.isDeveloperBuild) {
        _plan.setPlan(AppPlan.free);
      }
    } on PlatformException {
      // StoreKit に届かないときは今のプランのまま。
    } on MissingPluginException {
      // テストなど、窓口が無いとき。
    }
  }

  Future<({PurchaseOutcome outcome, String detail})> purchase() async {
    final result = await _store.purchase();
    if (result.outcome == PurchaseOutcome.purchased) {
      _plan.setPlan(AppPlan.paid);
    }
    return result;
  }

  /// 復元のあと PREMIUM なら true（Swift `restorePurchases` → `isPaid`）。
  Future<bool> restore() async {
    final entitled = await _store.restore();
    if (entitled) {
      _plan.setPlan(AppPlan.paid);
    } else if (_plan.isPaid && !_plan.isDeveloperBuild) {
      _plan.setPlan(AppPlan.free);
    }
    return _plan.isPaid;
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }
}
