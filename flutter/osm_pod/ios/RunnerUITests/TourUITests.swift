import XCTest

/// ステップ15の見比べ用。Swift 版（com.osamushikubo.osmPod）と Flutter 版の同じ画面を撮る。
final class TourUITests: XCTestCase {
  let dir = "/private/tmp/claude-501/s/725536733695/scratchpad/s15"

  private func dump(_ app: XCUIApplication, _ name: String) {
    try? FileManager.default.createDirectory(atPath: dir, withIntermediateDirectories: true)
    try? XCUIScreen.main.screenshot().pngRepresentation.write(to: URL(fileURLWithPath: "\(dir)/\(name).png"))
    try? app.debugDescription.write(toFile: "\(dir)/\(name).txt", atomically: true, encoding: .utf8)
  }

  private func el(_ app: XCUIApplication, _ label: String) -> XCUIElement {
    let exact = app.descendants(matching: .any).matching(NSPredicate(format: "label == %@ OR identifier == %@", label, label)).firstMatch
    if exact.exists { return exact }
    // Flutter は行の文言を改行でつないで1つにする。
    let head = app.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH %@", label + "\n")).firstMatch
    return head.exists ? head : exact
  }

  @discardableResult
  private func tapIf(_ app: XCUIApplication, _ label: String, wait: TimeInterval = 4) -> Bool {
    let e = el(app, label)
    guard e.waitForExistence(timeout: wait) else { return false }
    e.tap()
    sleep(1)
    return true
  }

  private func closeSheet(_ app: XCUIApplication) {
    for l in ["xmark", "Close", "閉じる", "完了", "Done"] {
      let e = el(app, l)
      if e.exists && e.isHittable { e.tap(); sleep(1); return }
    }
    app.swipeDown(velocity: .fast)
    sleep(1)
  }

  private func back(_ app: XCUIApplication) {
    for l in ["戻る", "Back", "設定"] {
      let e = app.navigationBars.buttons[l].firstMatch
      if e.exists && e.isHittable { e.tap(); sleep(1); return }
      let f = el(app, l)
      if f.exists && f.isHittable && f.elementType == .button { f.tap(); sleep(1); return }
    }
    app.coordinate(withNormalizedOffset: CGVector(dx: 0.01, dy: 0.5)).press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.8, dy: 0.5)))
    sleep(1)
  }

  /// 同じ道順で画面を撮る。prefix は swift / flutter。
  private func tour(_ app: XCUIApplication, _ p: String, iPad: Bool = false) {
    app.launch()
    sleep(4)
    dump(app, "\(p)_01_startup")
    tapIf(app, "はじめる")
    sleep(1)
    dump(app, "\(p)_02_usage")
    tapIf(app, "ホーム画面へ")
    sleep(2)
    dump(app, "\(p)_03_library")
    if !el(app, "第3回 いちばん新しい回").exists { tapIf(app, "見比べの番組") }
    sleep(1)
    dump(app, "\(p)_04_show_open")
    tapIf(app, "第3回 いちばん新しい回")
    sleep(3)
    dump(app, "\(p)_05_after_tap_episode")
    if !iPad {
      if el(app, "第3回 いちばん新しい回").exists && !el(app, "メニュー").isHittable { closeSheet(app) }
      sleep(1)
      dump(app, "\(p)_06_library_mini")
      app.coordinate(withNormalizedOffset: CGVector(dx: 0.4, dy: 0.935)).tap()
      sleep(2)
      dump(app, "\(p)_06b_player")
      closeSheet(app)
      sleep(1)
    }
    let search = app.searchFields.firstMatch.exists ? app.searchFields.firstMatch : app.textFields.firstMatch
    if search.exists { search.tap(); search.typeText("第2\n"); sleep(2) }
    dump(app, "\(p)_07_search")
    if search.exists {
      for l in ["Close", "xmark", "キャンセル", "Cancel", "検索をやめる", "検索をクリア", "Clear text"] {
        let e = el(app, l)
        if e.exists && e.isHittable { e.tap(); break }
      }
      sleep(1)
    }
    tapIf(app, "メニュー")
    dump(app, "\(p)_08_menu")
    tapIf(app, "番組を追加")
    sleep(2)
    dump(app, "\(p)_09_addshow")
    closeSheet(app)
    tapIf(app, "メニュー")
    tapIf(app, "設定")
    sleep(1)
    dump(app, "\(p)_10_settings")
    tapIf(app, "表示と操作")
    sleep(1)
    dump(app, "\(p)_11_display")
    back(app)
    tapIf(app, "再生とデータ")
    sleep(1)
    dump(app, "\(p)_11b_playdata")
    tapIf(app, "再生オプション")
    sleep(1)
    dump(app, "\(p)_12_playback_options")
    back(app)
    back(app)
    closeSheet(app)
    tapIf(app, "メニュー")
    tapIf(app, "ヘルプ")
    sleep(1)
    dump(app, "\(p)_13_help")
    closeSheet(app)
    tapIf(app, "メニュー")
    tapIf(app, "プラン管理")
    sleep(1)
    dump(app, "\(p)_14_plan")
    closeSheet(app)
    tapIf(app, "第2回 まんなかの回")
    sleep(1)
    dump(app, "\(p)_15_end")
  }

  func test2_swiftTour() {
    tour(XCUIApplication(bundleIdentifier: "com.osamushikubo.osmPod"), "swift")
  }

  /// Flutter 版に同じ番組を入れる（入れ直した直後に1回）。
  func test3a_flutterSetup() {
    let app = XCUIApplication()
    app.launch()
    sleep(3)
    tapIf(app, "はじめる")
    tapIf(app, "ホーム画面へ")
    sleep(1)
    tapIf(app, "このフォルダに番組を追加: あとで聴く")
    tapIf(app, "RSSを直接入力")
    let url = app.textFields.firstMatch
    XCTAssertTrue(url.waitForExistence(timeout: 5), app.debugDescription)
    url.tap(); sleep(1); url.typeText("http://127.0.0.1:8766/tour.xml")
    let addButtons = app.descendants(matching: .any).matching(NSPredicate(format: "label == '番組を追加' AND elementType == %d", XCUIElement.ElementType.button.rawValue))
    addButtons.element(boundBy: addButtons.count - 1).tap()
    XCTAssertTrue(app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS '見比べの番組'")).firstMatch.waitForExistence(timeout: 20), app.debugDescription)
    sleep(2)
    closeSheet(app)
    app.terminate()
  }

  func test3b_flutterTour() {
    tour(XCUIApplication(), "flutter")
  }

  func test4_swiftTourPad() {
    XCUIDevice.shared.orientation = .landscapeLeft
    tour(XCUIApplication(bundleIdentifier: "com.osamushikubo.osmPod"), "swiftpad", iPad: true)
  }

  func test5_flutterTourPad() {
    XCUIDevice.shared.orientation = .landscapeLeft
    tour(XCUIApplication(), "flutterpad", iPad: true)
  }

  func test1_exploreSwiftMenu() {
    let app = XCUIApplication(bundleIdentifier: "com.osamushikubo.osmPod")
    app.launch()
    sleep(3)
    dump(app, "swift_startup")
    tapIf(app, "はじめる")
    sleep(1)
    dump(app, "swift_usage")
    for l in ["ホーム画面へ"] { if tapIf(app, l, wait: 1) { break } }
    sleep(1)
    dump(app, "swift_library0")
    tapIf(app, "メニュー")
    dump(app, "swift_menu")
    tapIf(app, "番組を追加")
    sleep(1)
    dump(app, "swift_addshow")
    tapIf(app, "RSSを直接入力")
    sleep(1)
    dump(app, "swift_rss")
    let f = app.textFields["https://example.com/feed.xml"]
    f.tap()
    f.typeText("http://127.0.0.1:8766/tour.xml")
    app.swipeUp()
    sleep(1)
    dump(app, "swift_rss2")
    app.buttons["plus"].firstMatch.tap()
    sleep(3)
    dump(app, "swift_afteradd")
  }

  func test9_langMenu() {
    let app = XCUIApplication()
    app.launch()
    sleep(2)
    tapIf(app, "Menu")
    tapIf(app, "Settings")
    sleep(1)
    dump(app, "lang_a")
    app.buttons["Language"].firstMatch.tap()
    sleep(1)
    dump(app, "lang_b")
    tapIf(app, "🇯🇵 日本語")
  }

  func test0_exploreSwift() {
    let app = XCUIApplication(bundleIdentifier: "com.osamushikubo.osmPod")
    app.launch()
    sleep(4)
    dump(app, "swift_launch")
  }
}
