/// ローカル音声の識別子。正は Swift 版 `LocalFileImportService` と
/// `AudioPlayerService.resolveLocalFolderURL`。判定は、すべてここを通す。
///
/// | 種類 | 番組の feedURL | エピソードの audioURL |
/// |---|---|---|
/// | コピーして取り込み（`importFiles`） | `local://imported-files` | `local://<uuid>`（`downloadedAudioPath` にコピー先） |
/// | フォルダのブックマーク | `localfolder://<key>` | `localfolder://<key>/<ファイル名>` |
/// | ファイルごとのブックマーク | `localfile://show/<uuid>` | `localfile://<key>` |
library;

sealed class LocalAudioRef {
  const LocalAudioRef();

  /// エピソードの audioURL を読む。ローカルでなければ null。
  static LocalAudioRef? parse(String audioURL) {
    if (audioURL.startsWith(LocalAudioURL.copiedPrefix)) {
      final id = audioURL.substring(LocalAudioURL.copiedPrefix.length);
      return id.isEmpty ? null : CopiedLocalAudio(id);
    }
    if (audioURL.startsWith(LocalAudioURL.filePrefix)) {
      final key = audioURL.substring(LocalAudioURL.filePrefix.length);
      // `localfile://show/...` は番組の識別子で、ファイルではない。
      if (key.isEmpty || key.startsWith('show/')) return null;
      return BookmarkedLocalFile(key);
    }
    if (audioURL.startsWith(LocalAudioURL.folderPrefix)) {
      final rest = audioURL.substring(LocalAudioURL.folderPrefix.length);
      final slash = rest.indexOf('/');
      if (slash <= 0 || slash == rest.length - 1) return null;
      return BookmarkedFolderFile(
        rest.substring(0, slash),
        rest.substring(slash + 1),
      );
    }
    return null;
  }

  /// File Provider 上の実体を準備してから再生する種類か（ブックマーク経由）。
  bool get isBookmarked => this is! CopiedLocalAudio;
}

/// アプリ内へコピーしたファイル。再生は `downloadedAudioPath` から。
class CopiedLocalAudio extends LocalAudioRef {
  const CopiedLocalAudio(this.id);

  final String id;
}

/// ファイルごとのブックマーク。
class BookmarkedLocalFile extends LocalAudioRef {
  const BookmarkedLocalFile(this.bookmarkKey);

  final String bookmarkKey;
}

/// フォルダのブックマークと、その中のファイル名。
class BookmarkedFolderFile extends LocalAudioRef {
  const BookmarkedFolderFile(this.bookmarkKey, this.fileName);

  final String bookmarkKey;
  final String fileName;
}

abstract final class LocalAudioURL {
  static const copiedPrefix = 'local://';
  static const filePrefix = 'localfile://';
  static const folderPrefix = 'localfolder://';

  /// コピー取り込みの番組（1件に集約）。
  static const importedFilesShowFeedURL = 'local://imported-files';

  /// 番組の feedURL がローカル番組か。RSS として取得し直さない（更新・取り込みで使う）。
  static bool isLocalShowFeedURL(String feedURL) =>
      feedURL.startsWith(copiedPrefix) ||
      feedURL.startsWith(filePrefix) ||
      feedURL.startsWith(folderPrefix);

  /// エピソードの audioURL がローカルの音声か。
  static bool isLocalAudioURL(String audioURL) =>
      LocalAudioRef.parse(audioURL) != null;
}
