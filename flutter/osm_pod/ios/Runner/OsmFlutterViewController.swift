import Flutter
import UIKit

/// アプリの画面の入れ物。シェイクを受けるためだけに Flutter の画面を継ぐ。
/// シェイクの知らせは Flutter の画面で止まり、AppDelegate までは届かない（シミュレータの記録で確かめた）。
/// 見えない部品を first responder にしない（Swift 版はそうしていて、キーボードの出入りに関わる恐れがあった）。
/// 入力中かどうかは PlayerEngine で見る。
@objc(OsmFlutterViewController)
final class OsmFlutterViewController: FlutterViewController {
  override func motionEnded(_ motion: UIEvent.EventSubtype, with event: UIEvent?) {
    if motion == .motionShake {
      PlayerEngine.shared.shakeRewind()
    }
    super.motionEnded(motion, with: event)
  }
}
