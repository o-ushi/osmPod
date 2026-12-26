import AVFoundation
import Foundation
import UIKit

/// 「何が再生を始めたか・止めたか・位置を動かしたか」の記録（Swift 版 `PlaybackStartLog`）。
/// OSLog はアプリの終了や量で消えるため、直近 200 件だけを端末内へ残す。開発者モードのときだけ書く。
/// キーは Swift 版と同じ `playbackStartLog`（購入時の状態へ戻すと消える）。
@MainActor
enum PlaybackRecord {
  static let key = "playbackStartLog"
  private static let maxEntries = 200

  static let dateFormatter: DateFormatter = {
    let f = DateFormatter()
    f.dateFormat = "yyyy-MM-dd HH:mm:ss.SSS"
    f.locale = Locale(identifier: "en_US_POSIX")
    return f
  }()

  /// 設定の開発者モード（Flutter 側が `developerModeEnabled` に保存する）。
  static var isEnabled: Bool { UserDefaults.standard.bool(forKey: "developerModeEnabled") }

  static var entries: [String] { UserDefaults.standard.stringArray(forKey: key) ?? [] }

  static func append(_ line: String) {
    guard isEnabled else { return }
    let stamped = "[\(dateFormatter.string(from: .now))] \(line)"
    UserDefaults.standard.set(Array((entries + [stamped]).suffix(maxEntries)), forKey: key)
  }

  /// Swift 版と同じ項目の1行を作る。機器名には個人名が入ることがあるため、出力先は種類だけ。
  static func line(
    event: String,
    trigger: String,
    wasPlaying: Bool,
    episodeID: String?,
    position: TimeInterval,
    lastInterruption: (summary: String, date: Date)?,
    extra: String
  ) -> String {
    let appState: String = switch UIApplication.shared.applicationState {
    case .active: "active"
    case .inactive: "inactive"
    case .background: "background"
    @unknown default: "unknown"
    }
    let route = AVAudioSession.sharedInstance().currentRoute.outputs
      .map(\.portType.rawValue).joined(separator: "+")
    var line = "event=\(event) trigger=\(trigger) wasPlaying=\(wasPlaying) app=\(appState)"
    line += " deviceLocked=\(!UIApplication.shared.isProtectedDataAvailable)"
    line += " route=\(route.isEmpty ? "none" : route)"
    line += " episodeID=\(episodeID.map { String($0.suffix(10)) } ?? "nil")"
    line += " position=\(Int(position.isFinite ? position : 0))"
    if let lastInterruption {
      let ago = Int(Date().timeIntervalSince(lastInterruption.date))
      line += " lastInterruption=[\(lastInterruption.summary)] \(ago)s ago"
    } else {
      line += " lastInterruption=none"
    }
    if !extra.isEmpty { line += " \(extra)" }
    return line
  }
}
