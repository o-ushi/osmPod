import Foundation
import OSLog
import UIKit

/// 「何が再生を始めたか・止めたか・位置を動かしたか」の記録。OSLog はアプリの終了や量で消えるため、
/// 別に直近の分だけを端末内へ残す。開発者モード ON のときだけ書く。
@MainActor
enum PlaybackStartLog {
    private static let key = "playbackStartLog"
    private static let maxEntries = 200

    static var entries: [String] {
        UserDefaults.standard.stringArray(forKey: key) ?? []
    }

    static func append(_ line: String) {
        let stamped = "[\(DebugLogExporter.dateFormatter.string(from: .now))] \(line)"
        UserDefaults.standard.set(Array((entries + [stamped]).suffix(maxEntries)), forKey: key)
    }
}

/// 開発者向けデバッグメニューから、直近の再生関連ログ（`bgLog` / `prepLog` など）を
/// 書き出すためのユーティリティ。
///
/// `OSLogStore(scope: .currentProcessIdentifier)` は特別な entitlement なしで
/// 自プロセスが出力した過去ログを遡って取得できるため、不具合の発生に後から気づいた
/// 場合でも（Console.app でリアルタイム監視していなくても）ログを回収できる。
/// 唯一の呼び出し元（`SettingsView` のログ共有ボタン）が Main Actor 上で同期的に呼ぶため、
/// `UIDevice.current` など Main Actor 隔離の API をそのまま使えるよう型ごと隔離する。
@MainActor
enum DebugLogExporter {
    private static let subsystem = "com.osamushikubo.osmPod"
    fileprivate static let dateFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd HH:mm:ss.SSS"
        f.locale = Locale(identifier: "en_US_POSIX")
        return f
    }()

    /// 直近 `hoursBack` 時間分のログをテキストファイルへ書き出し、共有用の URL を返す。
    static func exportRecentLogs(hoursBack: Double = 6) throws -> URL {
        let store = try OSLogStore(scope: .currentProcessIdentifier)
        let position = store.position(date: Date().addingTimeInterval(-hoursBack * 3600))
        let entries = try store.getEntries(at: position)

        var lines: [String] = []
        for entry in entries {
            guard let logEntry = entry as? OSLogEntryLog,
                  logEntry.subsystem == subsystem
            else { continue }
            let time = dateFormatter.string(from: logEntry.date)
            lines.append("[\(time)] [\(logEntry.category)] \(logEntry.composedMessage)")
        }

        let body: String
        if lines.isEmpty {
            body = "直近\(Int(hoursBack))時間以内のログが見つかりませんでした。"
                + "（アプリが再起動されているとログストアが切り替わっている場合があります）"
        } else {
            body = lines.joined(separator: "\n")
        }

        let triggers = PlaybackStartLog.entries
        let text = [
            headerText(hoursBack: hoursBack),
            "=== 再生の開始・停止・位置の移動のきっかけ（直近\(triggers.count)件、アプリ再起動後も残る）===\n"
                + (triggers.isEmpty ? "記録なし" : triggers.joined(separator: "\n")),
            "=== 詳細ログ ===\n" + body,
        ].joined(separator: "\n\n")

        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("osmPod-debug-log-\(Int(Date().timeIntervalSince1970)).txt")
        try text.write(to: url, atomically: true, encoding: .utf8)
        return url
    }

    /// 共有テキスト先頭に付けるヘッダ（アプリバージョン・OS・開発者モード ON 時刻・収集範囲）。
    /// CS/LS ズレの再現ログを見返すとき、いつ・どのビルドの挙動かをすぐ確認できるようにする。
    private static func headerText(hoursBack: Double) -> String {
        let appVersion = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "?"
        let buildNumber = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "?"
        let osVersion = UIDevice.current.systemVersion
        let devModeOnAt = AppSettings.developerModeEnabledAt.map { dateFormatter.string(from: $0) } ?? "unknown"
        return [
            "osmPod debug log export",
            "appVersion=\(appVersion) (\(buildNumber))",
            "os=iOS \(osVersion)",
            "developerModeEnabledAt=\(devModeOnAt)",
            "rangeHoursBack=\(Int(hoursBack))",
            "exportedAt=\(dateFormatter.string(from: .now))",
        ].joined(separator: "\n")
    }
}
