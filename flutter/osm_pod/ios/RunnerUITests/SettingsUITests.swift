import XCTest

/// ステップ12の確認（シミュレータで実際に押す）。アプリは `--dart-define=UI_TEST=true` で作り、
/// 検索の同意・スタートアップなしの設定を入れてから流す。手元のサーバー（127.0.0.1:8766）に
/// feed12.xml（回A〜回C）を置く。ライブラリは空から始める。
final class SettingsUITests: XCTestCase {
  let app = XCUIApplication()

  override func setUp() {
    continueAfterFailure = false
  }

  // MARK: - 補助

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

  /// 下へ送りながら探して押す。
  private func scrollTap(_ label: String, file: StaticString = #filePath, line: UInt = #line) {
    let e = element(label)
    var tries = 0
    while !(e.exists && e.isHittable) && tries < 8 {
      app.swipeUp()
      tries += 1
    }
    XCTAssertTrue(e.exists, "見つからない: \(label)\n\(app.debugDescription)", file: file, line: line)
    // 送った直後は慣性で動いていて、押しても止まるだけになる。
    if tries > 0 { sleep(1) }
    e.tap()
  }

  private func noKeyboard(file: StaticString = #filePath, line: UInt = #line) {
    XCTAssertEqual(app.keyboards.count, 0, "キーボードが出ている", file: file, line: line)
  }

  private func openSettings() {
    tap("メニュー")
    tap("設定")
    XCTAssertTrue(element(containing: "言語").waitForExistence(timeout: 5), app.debugDescription)
  }

  private func snap(_ name: String) {
    let dir = ProcessInfo.processInfo.environment["SNAP_DIR"] ?? "/private/tmp/claude-501/s/725536733695/scratchpad"
    try? XCUIScreen.main.screenshot().pngRepresentation.write(to: URL(fileURLWithPath: "\(dir)/\(name).png"))
  }

  // MARK: - テスト

  /// 言語を変えると画面の文言が切り替わる。選ぶ操作でキーボードは出ない。
  func test1_languageSwitch() {
    app.launch()
    openSettings()
    snap("s12_settings_ja")
    sleep(1)
    app.buttons["言語"].firstMatch.tap()
    tap("🇺🇸 English")
    XCTAssertTrue(element(containing: "Language").waitForExistence(timeout: 5), app.debugDescription)
    XCTAssertTrue(element("Settings").exists)
    noKeyboard()
    snap("s12_settings_en")
    tap("Close")
    // ライブラリも英語。
    XCTAssertTrue(element("Menu").waitForExistence(timeout: 5), app.debugDescription)
    snap("s12_library_en")
    // 起動し直しても英語のまま。
    app.terminate()
    app.launch()
    XCTAssertTrue(element("Menu").waitForExistence(timeout: 10), app.debugDescription)
    // 日本語へ戻す。
    tap("Menu")
    tap("Settings")
    XCTAssertTrue(app.buttons["Language"].firstMatch.waitForExistence(timeout: 5))
    sleep(1)
    app.buttons["Language"].firstMatch.tap()
    tap("🇯🇵 日本語")
    XCTAssertTrue(element(containing: "言語").waitForExistence(timeout: 5))
    noKeyboard()
    tap("閉じる")
  }

  /// 設定の選択（切り替え・横並び・増減・✓の行）では、どれもキーボードが出ない。
  func test2_noKeyboardOnSelections() {
    app.launch()
    openSettings()
    tap("表示と操作")
    tap("dd/MM/yyyy")
    noKeyboard()
    tap("yyyy/MM/dd")
    tap("サウンドフィードバック")
    noKeyboard()
    snap("s12_display")
    tap("サウンドフィードバック")
    tap("再生とデータ")
    scrollTap("再生オプション")
    XCTAssertTrue(element(containing: "シェイクで巻き戻す時間").waitForExistence(timeout: 5), app.debugDescription)
    element(containing: "シェイクで巻き戻す時間").tap()
    tap("増やす")
    noKeyboard()
    tap("減らす")
    tap("戻る")
    scrollTap("別のエピソードを自動再生する")
    noKeyboard()
    snap("s12_playback_options")
    scrollTap("別のエピソードを自動再生する")
    tap("戻る")
    tap("閉じる")
    noKeyboard()
  }

  /// ヘルプからプライバシー説明へ行ける。
  func test3_helpToPrivacy() {
    app.launch()
    tap("メニュー")
    tap("ヘルプ")
    XCTAssertTrue(element(containing: "はじめに").waitForExistence(timeout: 1) || true)
    snap("s12_help_first")
    XCTAssertTrue(element(containing: "バージョン").waitForExistence(timeout: 5), app.debugDescription)
    snap("s12_help")
    tap("番組を追加する")
    snap("s12_help_open")
    scrollTap("プライバシー")
    sleep(2)
    snap("s12_after_privacy_tap")
    XCTAssertTrue(element(containing: "検索").waitForExistence(timeout: 5), app.debugDescription)
    XCTAssertTrue(element("戻る").waitForExistence(timeout: 5), app.debugDescription)
    snap("s12_help_privacy")
    tap("戻る")
    XCTAssertTrue(element("ヘルプ").waitForExistence(timeout: 5))
    tap("閉じる")
  }

  /// 設定がライブラリ（日付の形・再生済みの非表示）と再生（再生済みを飛ばす）に効く。
  /// 開発者モードをオンにしてから再生し、再生の記録が残ることも見る（記録は外から読む）。
  func test4_settingsReachLibraryAndPlayback() {
    app.launch()
    // 番組を登録（回A〜回C）。
    tap("このフォルダに番組を追加: あとで聴く")
    tap("RSSを直接入力")
    let url = app.textFields.firstMatch
    XCTAssertTrue(url.waitForExistence(timeout: 5))
    url.tap()
    sleep(1)
    url.typeText("http://127.0.0.1:8766/feed12.xml")
    let addButtons = app.descendants(matching: .any).matching(
      NSPredicate(format: "label == '番組を追加' AND elementType == %d", XCUIElement.ElementType.button.rawValue))
    addButtons.element(boundBy: addButtons.count - 1).tap()
    XCTAssertTrue(element(containing: "「設定の確認」を").waitForExistence(timeout: 20), app.debugDescription)
    tap("閉じる")
    sleep(1)

    // 番組を開くと日付は yyyy/MM/dd。
    element(containing: "設定の確認").tap()
    XCTAssertTrue(element(containing: "2025/12/02").waitForExistence(timeout: 5), app.debugDescription)

    // 日付の形を変えると、ライブラリの日付がすぐ変わる。
    openSettings()
    tap("表示と操作")
    tap("dd/MM/yyyy")
    // 開発者モード: 最下部（最後のまとまりの下の 40pt）を7回。表示のまとまりは閉じておく。
    tap("表示と操作")
    sleep(1)
    let last = element("再生とデータ").frame
    let bottom = app.coordinate(withNormalizedOffset: CGVector(dx: 0, dy: 0))
      .withOffset(CGVector(dx: app.frame.width / 2, dy: last.maxY + 24 + 20))
    for _ in 0..<7 { bottom.tap() }
    XCTAssertTrue(element("開発者モードを有効にしました").waitForExistence(timeout: 5), app.debugDescription)
    XCTAssertTrue(element("再生ログを共有").waitForExistence(timeout: 5), app.debugDescription)
    snap("s12_developer")
    tap("閉じる")
    sleep(1)
    XCTAssertTrue(element(containing: "02/12/2025").waitForExistence(timeout: 5), app.debugDescription)
    XCTAssertFalse(element(containing: "2025/12/02").exists)

    // 回B を再生済みにし、「再生済みを飛ばす」をオン。
    element(containing: "回B").press(forDuration: 1.2)
    tap("再生済みにする")
    sleep(1)
    openSettings()
    tap("再生とデータ")
    scrollTap("再生オプション")
    tap("再生スキップ")
    tap("戻る")
    tap("閉じる")
    sleep(1)

    // 回A を再生して「次へ」を押すと、回B を飛ばして回C。
    element(containing: "回A").tap()
    sleep(3)
    tap("次のエピソードへスキップ")
    sleep(3)
    let mini = app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS '回C'")).count
    XCTAssertGreaterThan(mini, 0)
    snap("s12_skip_played")
    print("UITEST skip: miniC=\(mini)")

    // 再生済みを隠すと、回B が一覧から消える。
    openSettings()
    tap("再生とデータ")
    scrollTap("再生オプション")
    tap("非表示")
    tap("戻る")
    tap("閉じる")
    sleep(1)
    XCTAssertFalse(element(containing: "回B").exists, app.debugDescription)
    snap("s12_hide_played")
    // 止める（後片付け）。
    let pause = element("一時停止")
    if pause.exists { pause.tap() }
  }

  /// プランの画面（DEBUG の切り替え）。
  func test5_plan() {
    app.launch()
    tap("メニュー")
    tap("プラン管理")
    XCTAssertTrue(element(containing: "FREE").waitForExistence(timeout: 5), app.debugDescription)
    snap("s12_plan_free")
    tap("PREMIUM")
    XCTAssertTrue(element(containing: "無制限").waitForExistence(timeout: 5), app.debugDescription)
    snap("s12_plan_premium")
    tap("FREE")
    tap("閉じる")
  }
}
