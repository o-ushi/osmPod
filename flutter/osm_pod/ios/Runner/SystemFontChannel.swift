import CoreText
import Flutter
import UIKit

/// SwiftUI が日本語に使う UI 用ヒラギノを、端末から読み出して Dart へ渡す。
/// 非公開の書体名なので、Flutter から名前では指定できない。アプリには同梱しない。
enum SystemFontChannel {
  static func register(with messenger: FlutterBinaryMessenger) {
    FlutterMethodChannel(name: "osm_pod/system_font", binaryMessenger: messenger)
      .setMethodCallHandler { call, result in
        guard call.method == "japanese" else { return result(FlutterMethodNotImplemented) }
        let weights: [(String, UIFont.Weight)] = [
          ("regular", .regular), ("medium", .medium), ("semibold", .semibold),
        ]
        result(weights.reduce(into: [String: FlutterStandardTypedData]()) { fonts, weight in
          fonts[weight.0] = japaneseFont(weight: weight.1).map(FlutterStandardTypedData.init(bytes:))
        })
      }
  }

  private static func japaneseFont(weight: UIFont.Weight) -> Data? {
    let base = UIFont.systemFont(ofSize: 17, weight: weight) as CTFont
    let font = CTFontCreateForStringWithLanguage(
      base, "あ" as CFString, CFRange(location: 0, length: 1), "ja" as CFString
    )
    return fontFile(from: font, characterMap: characterMap(of: font, excluding: base))
  }

  /// iOS と同じ選び方になるように、この書体で出す文字だけの対応表（cmap）を作る。
  /// SF にある文字は SF、絵文字は絵文字書体に任せる。⚫⚪ は「⚫︎⚫︎さん」のように
  /// 文字として使われるので残す。
  private static func characterMap(of font: CTFont, excluding base: CTFont) -> Data {
    let characters = CTFontCopyCharacterSet(font) as CharacterSet
    var groups: [(first: UInt32, last: UInt32, glyph: UInt32)] = []
    for value in UInt32(0x20)...0x3FFFF {
      guard let scalar = Unicode.Scalar(value), characters.contains(scalar),
            !scalar.properties.isEmoji || value == 0x26AA || value == 0x26AB,
            glyph(for: scalar, in: base) == nil,
            let glyph = glyph(for: scalar, in: font) else { continue }
      if let group = groups.last, group.last + 1 == value,
         group.glyph + (value - group.first) == glyph {
        groups[groups.count - 1].last = value
      } else {
        groups.append((value, value, glyph))
      }
    }
    var table = Data()
    table.append(bigEndian: UInt16(0)) // cmap の版
    table.append(bigEndian: UInt16(1)) // 対応表は1つ
    table.append(bigEndian: UInt16(3)) // Windows
    table.append(bigEndian: UInt16(10)) // Unicode 全域
    table.append(bigEndian: UInt32(12)) // 対応表の位置
    table.append(bigEndian: UInt16(12)) // 形式 12
    table.append(bigEndian: UInt16(0))
    table.append(bigEndian: UInt32(16 + groups.count * 12))
    table.append(bigEndian: UInt32(0))
    table.append(bigEndian: UInt32(groups.count))
    for group in groups {
      table.append(bigEndian: group.first)
      table.append(bigEndian: group.last)
      table.append(bigEndian: group.glyph)
    }
    return table
  }

  private static func glyph(for scalar: Unicode.Scalar, in font: CTFont) -> UInt32? {
    let units = Array(String(scalar).utf16)
    var glyphs = [CGGlyph](repeating: 0, count: units.count)
    guard CTFontGetGlyphsForCharacters(font, units, &glyphs, units.count) else { return nil }
    return UInt32(glyphs[0])
  }

  /// 書体の各テーブルから、1書体だけの OpenType ファイルを組み立てる。
  private static func fontFile(from font: CTFont, characterMap: Data) -> Data? {
    guard let tags = CTFontCopyAvailableTables(font, []) else { return nil }
    let tables = (0..<CFArrayGetCount(tags)).compactMap { index -> (tag: UInt32, data: Data)? in
      let tag = UInt32(truncatingIfNeeded: UInt(bitPattern: CFArrayGetValueAtIndex(tags, index)))
      if tag == 0x636D_6170 { return (tag, characterMap) }
      guard let data = CTFontCopyTable(font, tag, []) as Data? else { return nil }
      return (tag, data)
    }.sorted { $0.tag < $1.tag }
    guard !tables.isEmpty else { return nil }

    var file = Data()
    let count = UInt16(tables.count)
    let exponent = UInt16(15 - count.leadingZeroBitCount)
    let searchRange = UInt16(16) << exponent
    let isCFF = tables.contains { $0.tag == 0x4346_4620 }
    file.append(bigEndian: isCFF ? UInt32(0x4F54_544F) : UInt32(0x0001_0000))
    file.append(bigEndian: count)
    file.append(bigEndian: searchRange)
    file.append(bigEndian: exponent)
    file.append(bigEndian: count * 16 - searchRange)

    var offset = 12 + 16 * tables.count
    for table in tables {
      file.append(bigEndian: table.tag)
      file.append(bigEndian: UInt32(0)) // 検査合計。読み込み側は使わない。
      file.append(bigEndian: UInt32(offset))
      file.append(bigEndian: UInt32(table.data.count))
      offset += (table.data.count + 3) & ~3
    }
    for table in tables {
      file.append(table.data)
      file.append(Data(count: (4 - table.data.count % 4) % 4))
    }
    return file
  }
}

extension Data {
  fileprivate mutating func append<T: FixedWidthInteger>(bigEndian value: T) {
    Swift.withUnsafeBytes(of: value.bigEndian) { append(contentsOf: $0) }
  }
}
