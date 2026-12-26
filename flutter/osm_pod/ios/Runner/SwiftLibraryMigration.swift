import Foundation
import SwiftData

/// Swift 版（1.86 まで）から 2.0.0 へ更新したときの引き継ぎ。
///
/// Swift 版は番組・エピソード・フォルダを SwiftData（`Application Support/default.store`）に持っていた。
/// Flutter 版は自分の SQLite に持つので、最初の起動で一度だけ、Swift 版のストアを読み取り専用で開いて
/// 中身を JSON にして Dart へ渡す（Dart が自分のデータベースへ写す）。Swift 版のストアはそのまま残し、
/// 購入時の状態へ戻すときに消す（`AppServicesChannel.resetFiles`）。
///
/// 設定（UserDefaults）はキーが同じなので、そのまま読める。ただし型が違う4つだけ、Dart が読む前に
/// Flutter 版の形へ直す（[convertUserDefaultsIfNeeded]）。
enum SwiftLibraryMigration {
  /// 設定を直し終えた印。
  private static let defaultsDoneKey = "flutterMigration.defaultsConverted"

  // MARK: - 設定

  /// Dart が設定を読む前（起動の最初）に呼ぶ。
  /// - 日時2つ（`lastCloudSyncDate`・`developerModeEnabledAt`）: Swift は Date、Flutter は 1970 年起点の秒（Double）。
  /// - フォルダの開閉2つ（`folderExpansionStates`・`folderExpandedShows`）: Swift は辞書、Flutter は同じ中身の JSON 文字列。
  ///   キーは「フォルダの道筋|作成時刻の秒」。Flutter 版は作成時刻をミリ秒で持つので、秒をミリ秒に丸めて書き直す。
  static func convertUserDefaultsIfNeeded(_ defaults: UserDefaults = .standard) {
    guard !defaults.bool(forKey: defaultsDoneKey) else { return }
    for key in ["lastCloudSyncDate", "developerModeEnabledAt"] {
      if let date = defaults.object(forKey: key) as? Date {
        defaults.set(date.timeIntervalSince1970, forKey: key)
      }
    }
    for key in ["folderExpansionStates", "folderExpandedShows"] {
      guard let dict = defaults.dictionary(forKey: key) else { continue }
      var rekeyed: [String: Any] = [:]
      for (folderKey, value) in dict {
        rekeyed[flutterFolderStateID(folderKey)] = value
      }
      if let data = try? JSONSerialization.data(withJSONObject: rekeyed),
        let json = String(data: data, encoding: .utf8)
      {
        defaults.set(json, forKey: key)
      } else {
        defaults.removeObject(forKey: key)
      }
    }
    defaults.set(true, forKey: defaultsDoneKey)
  }

  /// "道筋|1781234567.123456" → "道筋|1781234567.123"（Dart の `ms / 1000` と同じ書き方。
  /// Swift と Dart の Double の文字列化は、どちらも戻せる最短の形なので一致する）。
  static func flutterFolderStateID(_ swiftID: String) -> String {
    guard let bar = swiftID.lastIndex(of: "|"),
      let seconds = Double(swiftID[swiftID.index(after: bar)...])
    else { return swiftID }
    let ms = (seconds * 1000).rounded()
    return "\(swiftID[..<bar])|\(ms / 1000)"
  }

  // MARK: - ライブラリ

  /// Swift 版のストアがあれば、中身を JSON（文字列）で返す。無ければ nil。開けなければエラー。
  static func readLibrary() throws -> String? {
    guard
      let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)
        .first
    else { return nil }
    let storeURL = support.appendingPathComponent("default.store")
    guard FileManager.default.fileExists(atPath: storeURL.path) else { return nil }

    let schema = Schema([Show.self, Episode.self, Folder.self, FavoriteFolderPin.self])
    // 書き込まない（形が合わなくても、Swift 版のストアを作り変えない）。
    let configuration = ModelConfiguration(schema: schema, url: storeURL, allowsSave: false)
    let container = try ModelContainer(for: schema, configurations: [configuration])
    let context = ModelContext(container)

    let shows = try context.fetch(FetchDescriptor<Show>())
    let folders = try context.fetch(FetchDescriptor<Folder>())
    let pins = try context.fetch(FetchDescriptor<FavoriteFolderPin>())

    func ms(_ date: Date) -> Int64 { Int64((date.timeIntervalSince1970 * 1000).rounded()) }

    var folderIndex: [PersistentIdentifier: Int] = [:]
    for (i, f) in folders.enumerated() { folderIndex[f.persistentModelID] = i }

    let showsJSON: [[String: Any]] = shows.map { show in
      [
        "title": show.title,
        "feedURL": show.feedURL,
        "artworkURL": show.artworkURL as Any,
        "createdAt": ms(show.createdAt),
        "isNew": show.isNewRaw ?? false,
        "episodes": show.episodes.map { e -> [String: Any] in
          [
            "number": e.number as Any,
            "title": e.title,
            "audioURL": e.audioURL,
            "artworkURL": e.artworkURL as Any,
            "publishedAt": e.publishedAt.map(ms) as Any,
            "summary": e.summary,
            "playbackPosition": e.playbackPosition.isFinite ? e.playbackPosition : 0,
            "totalDuration": e.totalDuration.isFinite ? e.totalDuration : 0,
            "sortOrder": e.sortOrder,
            "isPlayed": e.isPlayedRaw ?? false,
            "isFavorite": e.isFavoriteRaw ?? false,
            "isNew": e.isNewRaw ?? false,
            "downloadedAudioPath": e.downloadedAudioPath as Any,
          ]
        },
      ]
    }
    let foldersJSON: [[String: Any]] = folders.enumerated().map { i, f in
      [
        "key": i,
        "parentKey": f.parent.flatMap { folderIndex[$0.persistentModelID] } as Any,
        "name": f.name,
        "iconName": f.iconName,
        "sortOrder": f.sortOrder,
        "createdAt": ms(f.createdAt),
        "isFavorite": f.isFavoriteRaw ?? false,
        "isNew": f.isNewRaw ?? false,
        "isFavoriteRoot": f.isFavoriteRootRaw ?? false,
        "showFeedURLs": f.shows.map(\.feedURL),
        "episodeAudioURLs": f.episodes.map(\.audioURL),
      ]
    }
    let pinsJSON: [[String: Any]] = pins.compactMap { pin in
      guard let host = folderIndex[pin.host.persistentModelID],
        let target = folderIndex[pin.target.persistentModelID]
      else { return nil }
      return ["hostKey": host, "targetKey": target, "sortOrder": pin.sortOrder]
    }
    let payload: [String: Any] = ["shows": showsJSON, "folders": foldersJSON, "pins": pinsJSON]
    let data = try JSONSerialization.data(withJSONObject: payload)
    return String(data: data, encoding: .utf8)
  }
}

// MARK: - Swift 版のモデル（読むためだけ）
//
// SwiftData は、クラス名と項目・関係の形でストアと照らし合わせる。Swift 版 `Models/Show.swift`・
// `Models/Episode.swift`・`Models/Group.swift` の永続化される部分を、そのまま写す（名前も型も変えない）。

@Model
final class Show {
  var title: String
  @Attribute(.unique) var feedURL: String
  var artworkURL: String?
  var createdAt: Date
  var isNewRaw: Bool?

  @Relationship(deleteRule: .cascade, inverse: \Episode.show)
  var episodes: [Episode]

  @Relationship(inverse: \Folder.shows)
  var groups: [Folder]

  init(title: String, feedURL: String) {
    self.title = title
    self.feedURL = feedURL
    self.artworkURL = nil
    self.createdAt = .now
    self.isNewRaw = false
    self.episodes = []
    self.groups = []
  }
}

@Model
final class Episode {
  var number: Int?
  var title: String
  @Attribute(.unique) var audioURL: String
  var artworkURL: String?
  var publishedAt: Date?
  var summary: String
  var playbackPosition: TimeInterval
  var totalDuration: TimeInterval
  var sortOrder: Int
  var isPlayedRaw: Bool?
  var isFavoriteRaw: Bool?
  var isNewRaw: Bool?
  var downloadedAudioPath: String?

  var show: Show

  @Relationship(inverse: \Folder.episodes)
  var groups: [Folder]

  init(title: String, audioURL: String, show: Show) {
    self.number = nil
    self.title = title
    self.audioURL = audioURL
    self.artworkURL = nil
    self.publishedAt = nil
    self.summary = ""
    self.playbackPosition = 0
    self.totalDuration = 0
    self.sortOrder = 0
    self.isPlayedRaw = false
    self.isFavoriteRaw = false
    self.isNewRaw = false
    self.downloadedAudioPath = nil
    self.show = show
    self.groups = []
  }
}

@Model
final class Folder {
  var name: String
  var iconName: String
  var sortOrder: Int
  var createdAt: Date
  var isFavoriteRaw: Bool?
  var isNewRaw: Bool?
  var isFavoriteRootRaw: Bool?

  var shows: [Show]
  var episodes: [Episode]

  var parent: Folder?

  @Relationship(deleteRule: .cascade, inverse: \Folder.parent)
  var children: [Folder]

  @Relationship(deleteRule: .cascade, inverse: \FavoriteFolderPin.host, hashModifier: "pinHost")
  var pinsWhereHost: [FavoriteFolderPin]

  @Relationship(deleteRule: .cascade, inverse: \FavoriteFolderPin.target, hashModifier: "pinTarget")
  var pinsWhereTarget: [FavoriteFolderPin]

  init(name: String) {
    self.name = name
    self.iconName = "folder"
    self.sortOrder = 0
    self.createdAt = .now
    self.isFavoriteRaw = nil
    self.isNewRaw = nil
    self.isFavoriteRootRaw = nil
    self.shows = []
    self.episodes = []
    self.parent = nil
    self.children = []
    self.pinsWhereHost = []
    self.pinsWhereTarget = []
  }
}

@Model
final class FavoriteFolderPin {
  var sortOrder: Int
  var host: Folder
  var target: Folder

  init(sortOrder: Int, host: Folder, target: Folder) {
    self.sortOrder = sortOrder
    self.host = host
    self.target = target
  }
}
