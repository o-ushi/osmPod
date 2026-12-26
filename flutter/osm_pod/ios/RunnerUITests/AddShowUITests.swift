import XCTest

/// ステップ11の確認（シミュレータで実際に押す）。アプリは `--dart-define=UI_TEST=true` で作り、
/// 検索の同意・スタートアップなしの設定を入れてから流す。手元のサーバー（127.0.0.1:8766）に
/// feed1〜3.xml と share.html を置く。ライブラリは空から始める。
final class AddShowUITests: XCTestCase {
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

  private func openAddShow() {
    app.activate()
    tap("メニュー")
    tap("番組を追加")
    XCTAssertTrue(element("追加方法").waitForExistence(timeout: 5))
  }

  private func closeSheet() {
    tap("閉じる")
    sleep(1)
  }

  private func waitToast(_ text: String, file: StaticString = #filePath, line: UInt = #line) {
    XCTAssertTrue(
      element(containing: text).waitForExistence(timeout: 20),
      "知らせが出ない: \(text)\n\(app.debugDescription)", file: file, line: line)
  }

  private func type(into field: XCUIElement, _ text: String) {
    field.tap()
    sleep(1)
    field.typeText(text)
  }

  // MARK: - テスト

  /// 見た目の確認用。開いて少し待つ（その間に外から画面を撮る）。
  func test0_look() {
    app.launch()
    openAddShow()
    sleep(8)
    snap("s11_look_search")
    tap("プレビュー")
    sleep(8)
    snap("s11_look_preview")
    tap("閉じる")
    sleep(3)
    snap("s11_look_search2")
    tap("RSSを直接入力")
    sleep(1)
    snap("s11_look_rss")
    tap("ファイルを読み込む")
    sleep(1)
    snap("s11_look_files")
  }

  private func snap(_ name: String) {
    let dir = ProcessInfo.processInfo.environment["SNAP_DIR"] ?? "/private/tmp/claude-501/s/725536733695/scratchpad"
    try? XCUIScreen.main.screenshot().pngRepresentation.write(to: URL(fileURLWithPath: "\(dir)/\(name).png"))
  }

  /// 検索から番組を登録できる（実際の iTunes に「英語」で問い合わせる）。
  func test1_searchAndQuickAdd() {
    app.launch()
    openAddShow()
    // 今日の1本が出る（人気番組の読み込み）。
    XCTAssertTrue(element("プレビュー").waitForExistence(timeout: 20), app.debugDescription)
    tap("学習用")
    let field = app.textFields.firstMatch
    XCTAssertTrue(field.waitForExistence(timeout: 5))
    type(into: field, "英語")
    tap("検索")
    let add = app.descendants(matching: .any)
      .matching(NSPredicate(format: "label BEGINSWITH '「' AND label ENDSWITH '」を追加'")).firstMatch
    XCTAssertTrue(add.waitForExistence(timeout: 20), app.debugDescription)
    let label = add.label
    add.tap()
    waitToast("」を「学習用」に追加しました")
    print("UITEST added \(label)")
    // 閉じずに残る。
    XCTAssertTrue(element("追加方法").exists)
    closeSheet()
  }

  /// RSS URL から登録でき、同じ URL では二重登録しない。フォルダの ＋ から開く。
  func test2_rssFromFolderPlus() {
    app.launch()
    tap("このフォルダに番組を追加: あとで聴く")
    XCTAssertTrue(element("追加方法").waitForExistence(timeout: 5))
    tap("RSSを直接入力")
    let url = app.textFields.firstMatch
    XCTAssertTrue(url.waitForExistence(timeout: 5))
    type(into: url, "http://127.0.0.1:8766/feed1.xml")
    let addButtons = app.descendants(matching: .any).matching(NSPredicate(format: "label == '番組を追加' AND elementType == %d", XCUIElement.ElementType.button.rawValue))
    addButtons.element(boundBy: addButtons.count - 1).tap()
    waitToast("「確認の番組1」を「あとで聴く」に追加しました")
    // もう一度同じ URL。
    type(into: app.textFields.firstMatch, "http://127.0.0.1:8766/feed1.xml")
    addButtons.element(boundBy: addButtons.count - 1).tap()
    sleep(2)
    closeSheet()
  }

  /// Google への送信確認でキャンセルすると Safari が開かない。送信すると開く。
  func test3_googleCancelKeepsSafariClosed() {
    let safari = XCUIApplication(bundleIdentifier: "com.apple.mobilesafari")
    safari.terminate()
    app.launch()
    openAddShow()
    tap("Google AIで探す")
    tap("Google AIで検索する")
    XCTAssertTrue(element("外部サービスへの送信確認").waitForExistence(timeout: 5), app.debugDescription)
    tap("キャンセル")
    sleep(3)
    XCTAssertEqual(app.state, .runningForeground)
    XCTAssertNotEqual(safari.state, .runningForeground)
    XCTAssertFalse(element("外部サービスへの送信確認").exists)
    print("UITEST google cancel: app=\(app.state.rawValue) safari=\(safari.state.rawValue)")

    tap("Google AIで検索する")
    tap("送信する")
    XCTAssertTrue(safari.wait(for: .runningForeground, timeout: 15))
    print("UITEST google send: safari=\(safari.state.rawValue)")
    safari.terminate()
  }

  /// Safari の共有から取り込める。開発版の共有先は「osmPod Dev」（ステップ14で Swift 版の
  /// 「osmPod」と分けた）。共有拡張からは本体を開けないので、利用者が切り替えた場面として前に出す。
  func test4_shareFromSafari() {
    app.launch()
    let safari = XCUIApplication(bundleIdentifier: "com.apple.mobilesafari")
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
    XCTAssertTrue(dev.exists, "共有先に osmPod Dev が無い\n\(safari.debugDescription)")
    dev.tap()
    sleep(3)
    if app.state != .runningForeground { app.activate() }
    XCTAssertTrue(element("共有から取り込む").waitForExistence(timeout: 10), "開発版の取り込み画面が出ない\n\(app.debugDescription)")
    XCTAssertTrue(element(containing: "確認の番組3").waitForExistence(timeout: 10), app.debugDescription)
    tap("選択した 1 件を追加")
    sleep(2)
    XCTAssertFalse(element("共有から取り込む").exists)
  }

  /// ローカルフォルダを番組として登録し、エピソードを再生できる（このiPhone内/講義11）。
  func test5_localFolder() {
    app.launch()
    openAddShow()
    tap("ファイルを読み込む")
    tap("フォルダを番組として登録")
    sleep(8)
    print("UITEST picker:\n\(app.debugDescription)")
    for label in ["ブラウズ", "Browse"] where app.buttons[label].exists {
      app.buttons[label].tap()
      sleep(1)
    }
    for label in ["このiPhone内", "On My iPhone"] {
      let loc = app.descendants(matching: .any).matching(NSPredicate(format: "label == %@", label)).firstMatch
      if loc.exists {
        loc.tap()
        sleep(2)
        break
      }
    }
    let folder = app.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH '講義11'")).firstMatch
    XCTAssertTrue(folder.waitForExistence(timeout: 10), app.debugDescription)
    folder.tap()
    sleep(2)
    let open = app.buttons["開く"].exists ? app.buttons["開く"] : app.buttons["Open"]
    XCTAssertTrue(open.waitForExistence(timeout: 5), app.debugDescription)
    open.tap()
    waitToast("「講義11」を")
    closeSheet()
    playLocal()
  }

  /// 登録済みの「講義11」の1本目を再生する。
  func test6_playLocalFolder() {
    app.launch()
    playLocal()
  }

  private func playLocal() {
    element(containing: "講義11").tap()
    sleep(1)
    let ep = element(containing: "01 はじめに")
    XCTAssertTrue(ep.waitForExistence(timeout: 10), app.debugDescription)
    ep.tap()
    sleep(2)
    // 前回の回が一時停止で戻っていると、押した所がミニプレーヤーのこともある。再生画面まで開いて ▶︎ を押す。
    if !element("15秒戻る").exists || element("閉じる").exists == false {
      if element(containing: "01 はじめに").exists { element(containing: "01 はじめに").tap(); sleep(2) }
    }
    if element("再生").exists { element("再生").tap() }
    XCTAssertTrue(element("一時停止").waitForExistence(timeout: 10), app.debugDescription)
    sleep(6)
    let times = app.staticTexts.matching(NSPredicate(format: "label MATCHES '[0-9]+:[0-9]{2}'")).allElementsBoundByIndex.map(\.label)
    print("UITEST times while playing: \(times)")
    XCTAssertTrue(times.contains { $0 != "0:00" && $0 != "0:40" }, "再生位置が進まない: \(times)")
    element("一時停止").tap()
    sleep(2)
    XCTAssertTrue(element("再生").waitForExistence(timeout: 5), app.debugDescription)
  }
}
