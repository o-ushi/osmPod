import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqflite.dart';

/// Swift 版（1.86 まで）から 2.0.0 へ更新したときの、ライブラリの引き継ぎ。
///
/// Swift 版は SwiftData に持っていたので、ネイティブ側（`SwiftLibraryMigration.swift`）が読み取り専用で開いて
/// JSON にし、ここで自分のデータベースへそのまま写す（番組・エピソード・フォルダ・お気に入りのショートカット。
/// 再生位置・再生済み・ダウンロードしたファイルの場所も）。フィードを読み直さないので、通信が無くても全部移る。
///
/// 一度だけ行う。写し終えたら [doneKey] を立てる。読めなかったときは立てず、次の起動でもう一度試す。
/// 設定は、キーが Swift 版と同じなのでそのまま読める（型の違う分はネイティブ側が起動時に直す）。
abstract final class SwiftLibraryMigration {
  static const doneKey = 'flutterMigration.swiftLibrary';

  /// 写した番組の数。何もしなかったら null。
  static Future<int?> runIfNeeded(
    Database db,
    SharedPreferencesAsync prefs,
    Future<String?> Function() readSwiftLibrary,
  ) async {
    if (await prefs.getBool(doneKey) ?? false) return null;
    // すでに番組があるなら、Flutter 版を使い始めている。上書きしない。
    final showCount =
        Sqflite.firstIntValue(
          await db.rawQuery('SELECT COUNT(*) FROM shows'),
        ) ??
        0;
    if (showCount > 0) {
      await prefs.setBool(doneKey, true);
      return null;
    }
    final String? json;
    try {
      json = await readSwiftLibrary();
    } on Exception catch (e) {
      // 次の起動でもう一度試す（Swift 版のストアには触れていない）。
      debugPrint('Swift 版のライブラリを読めませんでした: $e');
      return null;
    }
    if (json == null) {
      await prefs.setBool(doneKey, true);
      return null;
    }
    final count = await write(db, jsonDecode(json) as Map<String, Object?>);
    await prefs.setBool(doneKey, true);
    return count;
  }

  /// [payload] を1つの書き込みで写す。途中で失敗したら何も残らない。
  /// 前の起動で読めずに既定のフォルダだけ作っていたら、それは消して置き換える（番組が無いときだけ来る）。
  @visibleForTesting
  static Future<int> write(Database db, Map<String, Object?> payload) =>
      db.transaction((txn) async {
        for (final table in [
          'favorite_folder_pins',
          'folder_shows',
          'folder_episodes',
          'folders',
        ]) {
          await txn.delete(table);
        }

        final showIds = <String, int>{};
        final episodeIds = <String, int>{};
        for (final show in _list(payload['shows'])) {
          final feedURL = show['feedURL'] as String;
          if (showIds.containsKey(feedURL)) continue;
          final showId = await txn.insert('shows', {
            'title': show['title'] as String,
            'feed_url': feedURL,
            'artwork_url': show['artworkURL'] as String?,
            'created_at': show['createdAt'] as int,
            'is_new': _bit(show['isNew']),
          });
          showIds[feedURL] = showId;
          for (final e in _list(show['episodes'])) {
            final audioURL = e['audioURL'] as String;
            if (episodeIds.containsKey(audioURL)) continue;
            episodeIds[audioURL] = await txn.insert('episodes', {
              'show_id': showId,
              'number': e['number'] as int?,
              'title': e['title'] as String,
              'audio_url': audioURL,
              'artwork_url': e['artworkURL'] as String?,
              'published_at': e['publishedAt'] as int?,
              'summary': e['summary'] as String? ?? '',
              'playback_position':
                  (e['playbackPosition'] as num?)?.toDouble() ?? 0,
              'total_duration': (e['totalDuration'] as num?)?.toDouble() ?? 0,
              'sort_order': e['sortOrder'] as int? ?? 0,
              'is_played': _bit(e['isPlayed']),
              'is_favorite': _bit(e['isFavorite']),
              'is_new': _bit(e['isNew']),
              'downloaded_audio_path': e['downloadedAudioPath'] as String?,
            });
          }
        }

        // 親を先に入れる（親が見つからないフォルダは一番上に置く）。
        final folders = _list(payload['folders']);
        final keys = {for (final f in folders) f['key'] as int};
        final folderIds = <int, int>{};
        var pending = [...folders];
        while (pending.isNotEmpty) {
          final next = <Map<String, Object?>>[];
          for (final f in pending) {
            final parentKey = f['parentKey'] as int?;
            final hasParent = parentKey != null && keys.contains(parentKey);
            if (hasParent && !folderIds.containsKey(parentKey)) {
              next.add(f);
              continue;
            }
            folderIds[f['key'] as int] = await txn.insert('folders', {
              'name': f['name'] as String,
              'icon_name': f['iconName'] as String? ?? 'folder',
              'sort_order': f['sortOrder'] as int? ?? 0,
              'created_at': f['createdAt'] as int,
              'is_favorite': _bit(f['isFavorite']),
              'is_new': _bit(f['isNew']),
              'is_favorite_root': _bit(f['isFavoriteRoot']),
              'parent_id': hasParent ? folderIds[parentKey] : null,
            });
          }
          // 親子が輪になっている（壊れたデータ）なら、残りは一番上に置く。
          if (next.length == pending.length) {
            for (final f in next) {
              f['parentKey'] = null;
            }
          }
          pending = next;
        }

        for (final f in folders) {
          final folderId = folderIds[f['key'] as int]!;
          var position = 0;
          for (final feedURL in _strings(f['showFeedURLs'])) {
            final showId = showIds[feedURL];
            if (showId == null) continue;
            await txn.insert('folder_shows', {
              'folder_id': folderId,
              'show_id': showId,
              'position': position++,
            }, conflictAlgorithm: ConflictAlgorithm.ignore);
          }
          position = 0;
          for (final audioURL in _strings(f['episodeAudioURLs'])) {
            final episodeId = episodeIds[audioURL];
            if (episodeId == null) continue;
            await txn.insert('folder_episodes', {
              'folder_id': folderId,
              'episode_id': episodeId,
              'position': position++,
            }, conflictAlgorithm: ConflictAlgorithm.ignore);
          }
        }

        for (final pin in _list(payload['pins'])) {
          final host = folderIds[pin['hostKey'] as int];
          final target = folderIds[pin['targetKey'] as int];
          if (host == null || target == null) continue;
          await txn.insert('favorite_folder_pins', {
            'sort_order': pin['sortOrder'] as int? ?? 0,
            'host_id': host,
            'target_id': target,
          });
        }
        return showIds.length;
      });

  static List<Map<String, Object?>> _list(Object? v) => [
    for (final e in (v as List?) ?? const [])
      (e as Map).cast<String, Object?>(),
  ];

  static Iterable<String> _strings(Object? v) =>
      ((v as List?) ?? const []).cast<String>();

  static int _bit(Object? v) => v == true ? 1 : 0;
}
