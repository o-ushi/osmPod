import Flutter
import StoreKit

/// App 内課金（Swift `PlanStore` の StoreKit の部分）。プランを決めて保存するのは Dart（`Purchases`）。
/// 商品 ID は Swift と同じ `com.osamushikubo.osmPod.upgrade`（買い切り）。
@MainActor
final class StoreChannel: NSObject, FlutterStreamHandler {
  static let productID = "com.osamushikubo.osmPod.upgrade"

  private var sink: FlutterEventSink?
  private var updatesTask: Task<Void, Never>?
  private var finishedIDs = Set<UInt64>()
  private static var retained: [StoreChannel] = []

  static func register(with messenger: FlutterBinaryMessenger) {
    let instance = StoreChannel()
    retained.append(instance)
    let channel = FlutterMethodChannel(name: "osm_pod/store", binaryMessenger: messenger)
    channel.setMethodCallHandler { call, result in
      Task { @MainActor in await instance.handle(call, result) }
    }
    FlutterEventChannel(name: "osm_pod/store/updates", binaryMessenger: messenger)
      .setStreamHandler(instance)
    // StoreKit が求める「起動時から Transaction.updates を読み続ける」（Swift `listenForTransactionUpdatesForever`）。
    instance.startListening()
  }

  private func handle(_ call: FlutterMethodCall, _ result: @escaping FlutterResult) async {
    switch call.method {
    case "isEntitled":
      result(await isEntitled())
    case "purchase":
      result(await purchase())
    case "restore":
      // 失敗しても、手元の権利を見て返す（Swift `restorePurchases`）。
      do { try await AppStore.sync() } catch { log("AppStore.sync failed: \(error.localizedDescription)") }
      result(await isEntitled())
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  /// 今有効な権利があるか（Swift `syncPlanWithStore` の判定）。返金・失効なら false。
  private func isEntitled() async -> Bool {
    for await entitlement in Transaction.currentEntitlements {
      if case .verified(let transaction) = entitlement,
         transaction.productID == Self.productID,
         transaction.revocationDate == nil {
        return true
      }
    }
    return false
  }

  /// "purchased" / "cancelled" / "pending" / "productNotFound" / "unverified:<理由>" /
  /// "network" / "unavailable" / "failed"（Swift `purchaseErrorMessage` の分け方）
  private func purchase() async -> String {
    if await isEntitled() { return "purchased" }
    do {
      var products = try await Product.products(for: [Self.productID])
      if products.isEmpty {
        // Swift と同じく、一度だけ同期してから探し直す。
        try? await AppStore.sync()
        products = try await Product.products(for: [Self.productID])
      }
      guard let product = products.first else { return "productNotFound" }
      switch try await product.purchase() {
      case .success(let verification):
        switch verification {
        case .verified(let transaction):
          await finishOnce(transaction)
          return "purchased"
        case .unverified(_, let error):
          return "unverified:\(error.localizedDescription)"
        }
      case .userCancelled:
        return "cancelled"
      case .pending:
        return "pending"
      @unknown default:
        return "cancelled"
      }
    } catch {
      log("purchase error: \(String(reflecting: error))")
      if let sk = error as? StoreKitError {
        switch sk {
        case .networkError: return "network"
        case .notAvailableInStorefront: return "unavailable"
        default: break
        }
      }
      if (error as NSError).domain == NSURLErrorDomain { return "network" }
      return "failed"
    }
  }

  /// `purchase()` と `Transaction.updates` の両方に同じ取引が届くので、finish は一度だけ。
  private func finishOnce(_ transaction: Transaction) async {
    guard finishedIDs.insert(transaction.id).inserted else { return }
    await transaction.finish()
  }

  private func startListening() {
    updatesTask = Task { @MainActor [weak self] in
      for await update in Transaction.updates {
        guard let self else { return }
        guard case .verified(let transaction) = update,
              transaction.productID == Self.productID else { continue }
        await self.finishOnce(transaction)
        // 他の端末での購入・承認待ちの完了・返金を Dart に知らせる。
        self.sink?(transaction.revocationDate == nil)
      }
    }
  }

  private func log(_ message: String) { print("[IAP] \(message)") }

  nonisolated func onListen(withArguments arguments: Any?, eventSink events: @escaping FlutterEventSink) -> FlutterError? {
    MainActor.assumeIsolated { sink = events }
    return nil
  }

  nonisolated func onCancel(withArguments arguments: Any?) -> FlutterError? {
    MainActor.assumeIsolated { sink = nil }
    return nil
  }
}
