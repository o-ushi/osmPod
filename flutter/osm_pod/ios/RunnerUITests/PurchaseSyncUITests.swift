import StoreKitTest
import XCTest

/// ステップ14の確認（シミュレータで実際に押す）。購入は StoreKit の試験環境
/// （`osmPodDev.storekit`、App Store に届かない）。確認のダイアログは出さずに通す。
/// 検索の同意・スタートアップなしの設定を入れ、入れ直してから流す。
final class PurchaseSyncUITests: XCTestCase {
  let app = XCUIApplication()
  var session: SKTestSession!

  override func setUpWithError() throws {
    continueAfterFailure = false
    session = try SKTestSession(configurationFileNamed: "osmPodDev")
    session.disableDialogs = true
    session.clearTransactions()
  }

  override func tearDown() {
    session?.clearTransactions()
  }

  private func element(_ label: String) -> XCUIElement {
    app.descendants(matching: .any).matching(NSPredicate(format: "label == %@", label)).firstMatch
  }

  private func element(containing text: String) -> XCUIElement {
    app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", text)).firstMatch
  }

  private func tap(_ label: String, timeout: TimeInterval = 10, file: StaticString = #filePath, line: UInt = #line) {
    let e = element(label)
    XCTAssertTrue(e.waitForExistence(timeout: timeout), "見つからない: \(label)\n\(app.debugDescription)", file: file, line: line)
    e.tap()
  }

  private func snap(_ name: String) {
    let dir = "/private/tmp/claude-501/s/725536733695/scratchpad"
    try? XCUIScreen.main.screenshot().pngRepresentation.write(to: URL(fileURLWithPath: "\(dir)/\(name).png"))
  }

  private func openPlan() {
    tap("メニュー")
    tap("プラン管理")
    XCTAssertTrue(element("プラン管理").waitForExistence(timeout: 5))
    sleep(1)
  }

  /// 同期は既定でオフ（設定 → 再生とデータ → データ管理 → iCloud 同期）。
  func test1_syncOffByDefault() {
    app.launch()
    tap("メニュー")
    tap("設定")
    let group = element(containing: "再生とデータ")
    XCTAssertTrue(group.waitForExistence(timeout: 5))
    group.tap()
    sleep(1)
    tap("データ管理")
    sleep(1)
    tap("iCloud 同期")
    sleep(1)
    let toggle = app.switches.firstMatch
    XCTAssertTrue(toggle.waitForExistence(timeout: 5), app.debugDescription)
    XCTAssertEqual(toggle.value as? String, "0", "同期が既定でオンになっている")
    XCTAssertFalse(element("今すぐ同期").exists)
    snap("s14_sync_off")
    // オンにすると、iCloud にサインインしていないシミュレータでは、その旨が出る。
    toggle.tap()
    XCTAssertTrue(element(containing: "iCloud が利用できません").waitForExistence(timeout: 5), app.debugDescription)
    snap("s14_sync_unavailable")
    toggle.tap()
    XCTAssertEqual(app.switches.firstMatch.value as? String, "0")
  }

  /// 購入前は FREE、復元は「見つからない」。買うと PREMIUM。FREE に戻しても復元で PREMIUM。
  func test2_purchaseAndRestore() {
    app.launch()
    openPlan()
    XCTAssertTrue(element("FREE").exists, "購入前が FREE でない\n\(app.debugDescription)")
    snap("s14_plan_free")

    tap("購入を復元")
    XCTAssertTrue(element("復元できる購入が見つかりませんでした。").waitForExistence(timeout: 20), app.debugDescription)
    tap("OK")
    sleep(1)
    XCTAssertTrue(element("FREE").waitForExistence(timeout: 5), app.debugDescription)

    tap("PREMIUMにアップグレード")
    XCTAssertTrue(element("PREMIUM へのアップグレードが完了しました。").waitForExistence(timeout: 30), app.debugDescription)
    tap("OK")
    sleep(1)
    XCTAssertTrue(element("PREMIUM").exists)
    XCTAssertFalse(element("PREMIUMにアップグレード").exists)
    snap("s14_plan_premium")

    // DEBUG の切り替えで FREE に戻し、復元すると PREMIUM。
    tap("FREE")
    sleep(1)
    tap("購入を復元")
    XCTAssertTrue(element("購入を復元しました。").waitForExistence(timeout: 20), app.debugDescription)
    tap("OK")
    sleep(1)
    XCTAssertFalse(element("PREMIUMにアップグレード").exists)
  }

  /// 起動時の突き合わせ: 権利があれば PREMIUM に戻り、返金されたら FREE に戻る。
  func test3_entitlementOnLaunchAndRefund() throws {
    app.launch()
    openPlan()
    tap("PREMIUMにアップグレード")
    XCTAssertTrue(element("PREMIUM へのアップグレードが完了しました。").waitForExistence(timeout: 30), app.debugDescription)
    tap("OK")
    sleep(1)
    // DEBUG の切り替えで保存したプランを FREE にしてから起動し直しても、権利があれば PREMIUM。
    tap("FREE")
    sleep(1)
    XCTAssertTrue(element("PREMIUMにアップグレード").exists)
    app.terminate()
    app.launch()
    openPlan()
    XCTAssertTrue(element("PREMIUM").waitForExistence(timeout: 10))
    XCTAssertFalse(element("PREMIUMにアップグレード").exists, "起動時の突き合わせで PREMIUM に戻らない")
    app.terminate()

    // 返金すると、次の起動で FREE。
    let transaction = try XCTUnwrap(session.allTransactions().first)
    try session.refundTransaction(identifier: UInt(transaction.identifier))
    app.launch()
    openPlan()
    XCTAssertTrue(element("PREMIUMにアップグレード").waitForExistence(timeout: 10), "返金後も PREMIUM\n\(app.debugDescription)")
  }

  /// 開発用の共有拡張（「osmPod Dev」）は、開発用の本体にだけ渡す。シミュレータに入っている
  /// Swift 版（本番、`com.osamushikubo.osmPod`）は開かない。手元のサーバーに s11/feed3.xml を置く。
  func test4_devShareExtensionOpensOnlyDevApp() {
    let swiftApp = XCUIApplication(bundleIdentifier: "com.osamushikubo.osmPod")
    let safari = XCUIApplication(bundleIdentifier: "com.apple.mobilesafari")
    swiftApp.terminate()
    app.launch()
    sleep(2)

    // 1. 開発用の URL scheme は開発用の本体を開く。
    XCUIDevice.shared.press(.home)
    XCUIDevice.shared.system.open(URL(string: "osmpod-flutter://import-shared-shows")!)
    XCTAssertTrue(app.wait(for: .runningForeground, timeout: 10), "osmpod-flutter:// で開発用が開かない")
    XCTAssertNotEqual(swiftApp.state, .runningForeground)

    // 2. Safari の共有から「osmPod Dev」を選ぶ。
    safari.terminate()
    XCUIDevice.shared.system.open(URL(string: "http://127.0.0.1:8766/feed3.xml")!)
    XCTAssertTrue(safari.wait(for: .runningForeground, timeout: 15))
    sleep(4)
    if safari.buttons["ShareButton"].exists {
      safari.buttons["ShareButton"].tap()
    } else {
      safari.buttons["MoreMenuButton"].tap()
      sleep(2)
      let share = safari.descendants(matching: .any).matching(NSPredicate(format: "label == '共有'")).firstMatch
      XCTAssertTrue(share.waitForExistence(timeout: 10), safari.debugDescription)
      share.tap()
    }
    sleep(3)
    snap("s14_share_sheet")
    let dev = safari.descendants(matching: .any).matching(NSPredicate(format: "label == 'osmPod Dev'")).firstMatch
    // アプリの列（画面の下から約4分の1）を左へ送り、後ろの共有先も出す。
    var tries = 0
    while !(dev.exists && dev.isHittable) && tries < 4 {
      let start = safari.coordinate(withNormalizedOffset: CGVector(dx: 0.9, dy: 0.745))
      let end = safari.coordinate(withNormalizedOffset: CGVector(dx: 0.1, dy: 0.745))
      start.press(forDuration: 0.05, thenDragTo: end)
      sleep(1)
      tries += 1
    }
    print("UITEST share cells: \(safari.cells.matching(identifier: "shareCell").allElementsBoundByIndex.map(\.label))")
    XCTAssertTrue(dev.exists, "共有先に osmPod Dev が無い\n\(safari.debugDescription)")
    snap("s14_share_targets")
    dev.tap()
    sleep(3)
    XCTAssertNotEqual(swiftApp.state, .runningForeground, "Swift 版（本番）が開いた")
    // 共有拡張からは本体を開けない（iOS の制約。Swift 版も同じ）ので、利用者が切り替えた場面として前に出す。
    if app.state != .runningForeground { app.activate() }
    XCTAssertTrue(element("共有から取り込む").waitForExistence(timeout: 10), app.debugDescription)
    XCTAssertTrue(element(containing: "確認の番組3").waitForExistence(timeout: 10), app.debugDescription)
    snap("s14_share_import")
    XCTAssertNotEqual(swiftApp.state, .runningForeground)
  }
}
