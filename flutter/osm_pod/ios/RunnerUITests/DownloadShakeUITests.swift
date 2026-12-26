import XCTest

/// ステップ13の確認（シミュレータで実際に押す）。手元のサーバー（127.0.0.1:8766）に feed13.xml を置き、
/// `scratchpad/s13/orchestrate.sh` を走らせておく。シミュレータの外の操作（シェイク・フィードの更新・
/// サーバーを止める）は、合図のファイルを置いてそのスクリプトにさせる。開発者モードはオンで始める
/// （シェイクで戻った量を、再生の記録で外から確かめる）。
final class DownloadShakeUITests: XCTestCase {
  let app = XCUIApplication()
  let sig = "/private/tmp/claude-501/s/725536733695/scratchpad/s13/sig"

  override func setUp() {
    continueAfterFailure = false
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

  /// 外のスクリプトに頼み、済むまで待つ。
  private func signal(_ name: String, file: StaticString = #filePath, line: UInt = #line) {
    FileManager.default.createFile(atPath: "\(sig)/\(name)", contents: nil)
    let done = "\(sig)/\(name).done"
    for _ in 0..<60 {
      if FileManager.default.fileExists(atPath: done) { return }
      sleep(1)
    }
    XCTFail("合図が済まない: \(name)", file: file, line: line)
  }

  private func snap(_ name: String) {
    let dir = "/private/tmp/claude-501/s/725536733695/scratchpad"
    try? XCUIScreen.main.screenshot().pngRepresentation.write(to: URL(fileURLWithPath: "\(dir)/\(name).png"))
  }

  /// 部品の真ん中を画面の位置で押す（重なっていて「押せない」と言われる部品用）。
  private func tapAt(_ e: XCUIElement?, file: StaticString = #filePath, line: UInt = #line) {
    guard let e else { return XCTFail("押す部品が無い", file: file, line: line) }
    let f = e.frame
    app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: f.midX, dy: f.midY)).tap()
  }

  /// 再生画面の今の時刻（秒）。「再生位置」の横の最初の時刻の文字を読む。
  private func shownSeconds() -> Int? {
    let texts = app.staticTexts.allElementsBoundByIndex.map(\.label)
    for t in texts {
      let parts = t.split(separator: ":")
      if parts.count == 2, let m = Int(parts[0]), let s = Int(parts[1]) { return m * 60 + s }
    }
    return nil
  }

  func test1_downloadRefreshShakeOffline() {
    app.launch()
    // 番組を登録（回A〜回C）。
    tap("このフォルダに番組を追加: あとで聴く")
    tap("RSSを直接入力")
    let url = app.textFields.firstMatch
    XCTAssertTrue(url.waitForExistence(timeout: 5))
    url.tap()
    sleep(1)
    url.typeText("http://127.0.0.1:8766/feed13.xml")
    let addButtons = app.descendants(matching: .any).matching(
      NSPredicate(format: "label == '番組を追加' AND elementType == %d", XCUIElement.ElementType.button.rawValue))
    addButtons.element(boundBy: addButtons.count - 1).tap()
    XCTAssertTrue(element(containing: "「更新の確認」を").waitForExistence(timeout: 20), app.debugDescription)
    tap("閉じる")
    sleep(1)
    element(containing: "更新の確認").tap()
    XCTAssertTrue(element(containing: "回A").waitForExistence(timeout: 5))

    // 1. 回A をダウンロード（一覧のいちばん上の回のボタン）。
    let download = app.buttons.matching(NSPredicate(format: "label == 'ダウンロード'")).firstMatch
    XCTAssertTrue(download.waitForExistence(timeout: 5), app.debugDescription)
    download.tap()
    XCTAssertTrue(element("ダウンロード済み").waitForExistence(timeout: 20), app.debugDescription)
    snap("s13_downloaded")

    // 2. 更新: フィードに回D が増えた状態で、ホームへ出て 31 秒後に戻る（前面に戻ったときの自動の更新）。
    signal("feed_update")
    XCUIDevice.shared.press(.home)
    sleep(32)
    app.activate()
    XCTAssertTrue(element(containing: "回D").waitForExistence(timeout: 20), "更新で回D が増えない\n\(app.debugDescription)")
    sleep(1)
    snap("s13_refreshed")

    // 3. シェイク: 回B を 20 秒ほど再生してから振ると、15 秒戻る（記録で外から確かめる）。
    element(containing: "回B").tap()
    sleep(20)
    signal("shake1")
    sleep(2)
    XCTAssertEqual(app.keyboards.count, 0, "シェイクでキーボードが出た")

    // 4. 入力中は戻さない: 検索欄に入力している間に振る。
    let search = app.textFields.firstMatch
    XCTAssertTrue(search.waitForExistence(timeout: 5))
    search.tap()
    sleep(1)
    search.typeText("回")
    signal("shake_typing")
    sleep(2)
    snap("s13_shake_typing")
    // 入力を消し、検索キーでキーボードを閉じる。
    search.typeText(XCUIKeyboardKey.delete.rawValue)
    search.typeText("\n")
    sleep(1)
    XCTAssertEqual(app.keyboards.count, 0, "検索を終えてもキーボードが残った")

    // 5. 再生画面のスライダーを動かしても、キーボードは出ない。
    let minis = app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS '回B'"))
      .allElementsBoundByIndex.filter { $0.frame.height > 0 }
    tapAt(minis.max(by: { $0.frame.minY < $1.frame.minY }))
    sleep(2)
    let slider = app.sliders.firstMatch
    if slider.waitForExistence(timeout: 5) {
      slider.adjust(toNormalizedSliderPosition: 0.3)
    } else {
      let pos = element("再生位置")
      XCTAssertTrue(pos.waitForExistence(timeout: 5), app.debugDescription)
      pos.swipeRight()
    }
    sleep(1)
    XCTAssertEqual(app.keyboards.count, 0, "スライダーでキーボードが出た")
    snap("s13_slider")
    tap("一時停止")
    tap("閉じる")
    sleep(1)

    // 6. サーバーを止める（機内モード相当）。ダウンロードした回A は鳴り、時刻が進む。
    signal("server_off")
    element(containing: "回A").tap()
    sleep(2)
    // 鳴らしたまま、ミニプレーヤー（画面のいちばん下の「回A」）から再生画面へ。
    let matches = app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS '回A'"))
      .allElementsBoundByIndex.filter { $0.frame.height > 0 }
    tapAt(matches.max(by: { $0.frame.minY < $1.frame.minY }))
    sleep(6)
    let first = shownSeconds() ?? -1
    sleep(4)
    let second = shownSeconds() ?? -1
    print("UITEST offline: \(first) -> \(second)")
    snap("s13_offline_play")
    XCTAssertGreaterThan(second, first, "ダウンロードした回が進まない")
    XCTAssertGreaterThan(second, 3)
  }
}
