import 'package:flutter/services.dart';

import '../l10n/app_strings.dart';
import 'library_store.dart';
import 'local_audio_url.dart';
import 'models.dart';

/// 選ぶ画面から返ってきたもの（iOS 側 `LocalFilesChannel` の答え）。
sealed class PickedAudio {
  const PickedAudio();

  static PickedAudio? fromMap(Object? raw) {
    if (raw is! Map) return null;
    final kind = raw['kind'];
    final files = raw['files'];
    switch (kind) {
      case 'folder':
        return PickedFolder(
          key: raw['key'] as String,
          name: raw['name'] as String? ?? '',
          fileNames: [for (final f in files as List) f as String],
        );
      case 'files':
        return PickedFiles(
          name: raw['name'] as String?,
          files: [
            for (final f in files as List)
              (key: (f as Map)['key'] as String, title: f['title'] as String),
          ],
          failed: (raw['failed'] as num?)?.toInt() ?? 0,
        );
      case 'none':
        return const PickedNothing();
    }
    if (files is List && raw.containsKey('failed')) {
      return CopiedFiles(
        files: [
          for (final f in files)
            (
              id: (f as Map)['id'] as String,
              path: f['path'] as String,
              title: f['title'] as String,
            ),
        ],
        failed: (raw['failed'] as num?)?.toInt() ?? 0,
      );
    }
    return null;
  }
}

/// フォルダ1つをブックマークした。
class PickedFolder extends PickedAudio {
  const PickedFolder({
    required this.key,
    required this.name,
    required this.fileNames,
  });

  final String key;
  final String name;
  final List<String> fileNames;
}

/// ファイルごとにブックマークした。[name] は同じフォルダのときだけ。
class PickedFiles extends PickedAudio {
  const PickedFiles({
    required this.name,
    required this.files,
    required this.failed,
  });

  final String? name;
  final List<({String key, String title})> files;
  final int failed;
}

/// アプリ内へコピーした（「ファイルを個別に選択」）。
class CopiedFiles extends PickedAudio {
  const CopiedFiles({required this.files, required this.failed});

  final List<({String id, String path, String title})> files;
  final int failed;
}

/// 音声ファイルが無かった。
class PickedNothing extends PickedAudio {
  const PickedNothing();
}

/// ファイルを選ぶ・開く・準備する。iOS ではブックマークとファイル操作を `LocalFilesChannel` が受け持つ。
/// テストでは差し替える。
abstract interface class LocalFileAccess {
  /// [copy] が false ならフォルダか音声ファイル（ブックマーク）、true なら音声ファイルをコピー。
  /// 取り消したら null。
  Future<PickedAudio?> pick({required bool copy});

  /// エピソードを鳴らすファイルの場所。開けなければ null。
  Future<String?> resolve(Episode episode);

  /// File Provider の実体がまだ無いか。
  Future<bool> needsPreparation(String path);

  /// 実体を取り寄せる。進みは [onProgress]（0〜1、分からなければ null）。
  /// 失敗は [LocalFilePrepFailed]。
  Future<void> prepare(String path, {void Function(double?)? onProgress});

  Future<void> deleteBookmark(String key);
}

class LocalFilePrepFailed implements Exception {
  const LocalFilePrepFailed({required this.timedOut});

  final bool timedOut;

  String message(AppStrings s) => timedOut
      ? s.cloudFilePreparationTimeout
      : s.cloudFilePreparationUnreadable;
}

class ChannelLocalFileAccess implements LocalFileAccess {
  ChannelLocalFileAccess() {
    _channel.setMethodCallHandler((call) async {
      if (call.method != 'prepareProgress') return;
      final args = call.arguments as Map;
      final listener = _progress[args['path']];
      listener?.call((args['progress'] as num?)?.toDouble());
    });
  }

  static const _channel = MethodChannel('osm_pod/local_files');
  final _progress = <String, void Function(double?)>{};

  @override
  Future<PickedAudio?> pick({required bool copy}) async => PickedAudio.fromMap(
    await _channel.invokeMethod<Object?>('pick', {
      'mode': copy ? 'copy' : 'register',
    }),
  );

  /// 確認用: 選ぶ画面を出さずにフォルダを登録の処理へ通す（シミュレータで押せないため）。
  Future<PickedAudio?> debugRegisterFolder(String path) async =>
      PickedAudio.fromMap(
        await _channel.invokeMethod<Object?>('debugRegisterFolder', {
          'path': path,
        }),
      );

  @override
  Future<String?> resolve(Episode episode) => _channel.invokeMethod<String>(
    'resolve',
    {'audioURL': episode.audioURL, 'copiedPath': episode.downloadedAudioPath},
  );

  @override
  Future<bool> needsPreparation(String path) async =>
      await _channel.invokeMethod<bool>('needsPreparation', {'path': path}) ??
      false;

  @override
  Future<void> prepare(
    String path, {
    void Function(double?)? onProgress,
  }) async {
    if (onProgress != null) _progress[path] = onProgress;
    try {
      await _channel.invokeMethod<void>('prepare', {'path': path});
    } on PlatformException catch (e) {
      throw LocalFilePrepFailed(timedOut: e.code == 'timeout');
    } finally {
      _progress.remove(path);
    }
  }

  @override
  Future<void> deleteBookmark(String key) =>
      _channel.invokeMethod<void>('deleteBookmark', {'key': key});
}

/// 選んだものを番組とエピソードにする（Swift `LocalFileImportService`）。
/// 番組はフォルダごと・ファイルの組ごとに新しく作る。コピーは「ローカルファイル」番組1つにまとめる。
class LocalFileRegistration {
  LocalFileRegistration(this.store);

  final LibraryStore store;

  /// 入れたエピソード数と失敗数。0件なら番組を作らない。
  Future<({int imported, int failed, Show? show})> register(
    PickedAudio picked, {
    required int? folderId,
    required bool isPaid,
    required AppStrings strings,
    required LocalFileAccess access,
    DateTime? now,
  }) async {
    final base = now ?? DateTime.now();
    switch (picked) {
      case PickedNothing():
        return (imported: 0, failed: 0, show: null);
      case PickedFolder(:final key, :final name, :final fileNames):
        if (fileNames.isEmpty) {
          await access.deleteBookmark(key);
          return (imported: 0, failed: 0, show: null);
        }
        final Show show;
        try {
          show = await _newShow(
            title: name.isEmpty ? strings.localFilesShowTitle : name,
            feedURL: '${LocalAudioURL.folderPrefix}$key',
            folderId: folderId,
            isPaid: isPaid,
          );
        } on Object {
          await access.deleteBookmark(key);
          rethrow;
        }
        await store.insertEpisodes(show.id, [
          for (final (i, file) in fileNames.indexed)
            EpisodeDraft(
              title: _title(_stem(file), strings),
              audioURL: '${LocalAudioURL.folderPrefix}$key/$file',
              publishedAt: base.add(Duration(seconds: i)),
              sortOrder: i,
            ),
        ]);
        return (imported: fileNames.length, failed: 0, show: show);
      case PickedFiles(:final name, :final files, :final failed):
        if (files.isEmpty) return (imported: 0, failed: failed, show: null);
        final Show show;
        try {
          show = await _newShow(
            title: name ?? strings.localFilesShowTitle,
            feedURL:
                '${LocalAudioURL.filePrefix}show/${base.microsecondsSinceEpoch}',
            folderId: folderId,
            isPaid: isPaid,
          );
        } on Object {
          for (final f in files) {
            await access.deleteBookmark(f.key);
          }
          rethrow;
        }
        await store.insertEpisodes(show.id, [
          for (final (i, f) in files.indexed)
            EpisodeDraft(
              title: _title(f.title, strings),
              audioURL: '${LocalAudioURL.filePrefix}${f.key}',
              publishedAt: base.add(Duration(seconds: i)),
              sortOrder: i,
            ),
        ]);
        return (imported: files.length, failed: failed, show: show);
      case CopiedFiles(:final files, :final failed):
        if (files.isEmpty) return (imported: 0, failed: failed, show: null);
        final show =
            store.showByFeedURL(LocalAudioURL.importedFilesShowFeedURL) ??
            await _newShow(
              title: strings.localFilesShowTitle,
              feedURL: LocalAudioURL.importedFilesShowFeedURL,
              folderId: folderId,
              isPaid: isPaid,
            );
        final existing = store.episodesOfShow(show.id).length;
        final added = await store.insertEpisodes(show.id, [
          for (final (i, f) in files.indexed)
            EpisodeDraft(
              title: _title(f.title, strings),
              audioURL: '${LocalAudioURL.copiedPrefix}${f.id}',
              publishedAt: base.add(Duration(seconds: existing + i)),
              sortOrder: existing + i,
              downloadedAudioPath: f.path,
            ),
        ]);
        return (imported: added.length, failed: failed, show: show);
    }
  }

  Future<Show> _newShow({
    required String title,
    required String feedURL,
    required int? folderId,
    required bool isPaid,
  }) async {
    final added = await store.addShow(
      title: title,
      feedURL: feedURL,
      folderId: folderId,
      isPaid: isPaid,
    );
    return added.show;
  }

  static String _stem(String fileName) {
    final dot = fileName.lastIndexOf('.');
    return dot > 0 ? fileName.substring(0, dot) : fileName;
  }

  static String _title(String raw, AppStrings s) =>
      raw.isEmpty ? s.untitledEpisode : raw;
}
