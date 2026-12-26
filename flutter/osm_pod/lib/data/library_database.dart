import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';

/// ライブラリのデータベースを開けなかった。
///
/// Swift 版はこのときストアを消して作り直すが、ライブラリが全部消えるので Flutter 版では消さない。
/// ファイルはそのまま残し、画面で知らせる（ステップ5の決定。進捗ファイル参照）。
class LibraryOpenException implements Exception {
  LibraryOpenException(this.path, this.cause);

  final String path;
  final Object cause;

  @override
  String toString() => 'LibraryOpenException($path): $cause';
}

/// テーブルの定義。削除の連鎖は Swift 版の関係に合わせる:
/// 番組を消すとエピソードも消える／フォルダを消すと子フォルダとピンも消える／
/// 番組・エピソードとフォルダのつながりは、どちらを消してもつながりだけが消える。
abstract final class LibraryDatabase {
  static const fileName = 'osm_pod_library.sqlite';
  static const version = 1;

  static Future<String> defaultPath() async =>
      p.join((await getApplicationSupportDirectory()).path, fileName);

  /// 開く。失敗しても、ファイルを消したり作り直したりしない。
  static Future<Database> open({String? path, DatabaseFactory? factory}) async {
    final resolved = path ?? await defaultPath();
    try {
      return await (factory ?? databaseFactory).openDatabase(
        resolved,
        options: OpenDatabaseOptions(
          version: version,
          onConfigure: (db) => db.execute('PRAGMA foreign_keys = ON'),
          onCreate: _create,
        ),
      );
    } catch (error) {
      throw LibraryOpenException(resolved, error);
    }
  }

  static Future<void> _create(Database db, int version) async {
    final batch = db.batch()
      ..execute('''
        CREATE TABLE shows (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          title TEXT NOT NULL,
          feed_url TEXT NOT NULL UNIQUE,
          artwork_url TEXT,
          created_at INTEGER NOT NULL,
          is_new INTEGER NOT NULL DEFAULT 0
        )''')
      ..execute('''
        CREATE TABLE episodes (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          show_id INTEGER NOT NULL REFERENCES shows(id) ON DELETE CASCADE,
          number INTEGER,
          title TEXT NOT NULL,
          audio_url TEXT NOT NULL UNIQUE,
          artwork_url TEXT,
          published_at INTEGER,
          summary TEXT NOT NULL DEFAULT '',
          playback_position REAL NOT NULL DEFAULT 0,
          total_duration REAL NOT NULL DEFAULT 0,
          sort_order INTEGER NOT NULL DEFAULT 0,
          is_played INTEGER NOT NULL DEFAULT 0,
          is_favorite INTEGER NOT NULL DEFAULT 0,
          is_new INTEGER NOT NULL DEFAULT 0,
          downloaded_audio_path TEXT
        )''')
      ..execute('CREATE INDEX episodes_show ON episodes(show_id)')
      ..execute('''
        CREATE TABLE folders (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          name TEXT NOT NULL,
          icon_name TEXT NOT NULL DEFAULT 'folder',
          sort_order INTEGER NOT NULL DEFAULT 0,
          created_at INTEGER NOT NULL,
          is_favorite INTEGER NOT NULL DEFAULT 0,
          is_new INTEGER NOT NULL DEFAULT 0,
          is_favorite_root INTEGER NOT NULL DEFAULT 0,
          parent_id INTEGER REFERENCES folders(id) ON DELETE CASCADE
        )''')
      ..execute('''
        CREATE TABLE folder_shows (
          folder_id INTEGER NOT NULL REFERENCES folders(id) ON DELETE CASCADE,
          show_id INTEGER NOT NULL REFERENCES shows(id) ON DELETE CASCADE,
          position INTEGER NOT NULL,
          PRIMARY KEY (folder_id, show_id)
        )''')
      ..execute('''
        CREATE TABLE folder_episodes (
          folder_id INTEGER NOT NULL REFERENCES folders(id) ON DELETE CASCADE,
          episode_id INTEGER NOT NULL REFERENCES episodes(id) ON DELETE CASCADE,
          position INTEGER NOT NULL,
          PRIMARY KEY (folder_id, episode_id)
        )''')
      ..execute('''
        CREATE TABLE favorite_folder_pins (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          sort_order INTEGER NOT NULL,
          host_id INTEGER NOT NULL REFERENCES folders(id) ON DELETE CASCADE,
          target_id INTEGER NOT NULL REFERENCES folders(id) ON DELETE CASCADE
        )''');
    await batch.commit(noResult: true);
  }
}
