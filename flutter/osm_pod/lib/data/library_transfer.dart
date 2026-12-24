import '../l10n/app_language.dart';
import '../l10n/app_strings.dart';
import '../settings/app_settings.dart';
import '../settings/language_settings.dart';
import 'feed_parser.dart';
import 'feed_url.dart';
import 'library_export.dart';
import 'library_sorting.dart';
import 'library_store.dart';
import 'local_audio_url.dart';
import 'models.dart';

/// 取り込みで、フィードを取れなかった番組がある。何も書き込まずに止める。
class LibraryImportFeedException implements Exception {
  const LibraryImportFeedException(this.feedURL, this.cause);

  final String feedURL;
  final Object cause;

  String message(AppStrings s) {
    final c = cause;
    return '$feedURL\n${c is FeedParseException ? c.message(s) : '$c'}';
  }

  @override
  String toString() => 'LibraryImportFeedException($feedURL): $cause';
}

class LibraryImportResult {
  const LibraryImportResult({
    required this.createdFolders,
    required this.createdShows,
    required this.restoredEpisodeStates,
    required this.localShowsWithoutFiles,
  });

  final int createdFolders;
  final int createdShows;
  final int restoredEpisodeStates;

  /// 取り込んだローカル番組（相手端末のファイルは無いので、識別子だけ残してエピソードは作らない）。
  final int localShowsWithoutFiles;
}

/// 書き出しと取り込み。正は Swift 版 `LibraryImportExportService`（`buildExportPayload` / `importLibrary`）。
/// iCloud 同期も同じ書き出しを使う（[buildSyncPayload] / [syncImport]）。
abstract final class LibraryTransfer {
  // ================================================================ 書き出し

  /// 選んだフォルダと番組から書き出しを作る。
  ///
  /// - 選んだフォルダのうち、選んだ別フォルダの中にあるものは、親の枝に含まれるので重ねない。
  /// - 選んだ番組のうち、書き出すフォルダの中にあるものは枝に含まれる。どのフォルダにも無い番組は
  ///   `orphanShowFeedURLs`、それ以外は所属フォルダごとに `showAssignments`。
  /// - `episodeStates` は、書き出す番組の、再生済み・途中・新着・お気に入りのどれかが付いたエピソード。
  static LibraryExport buildExport({
    required LibraryStore store,
    required AppSettings settings,
    required AppLanguage language,
    required Set<int> selectedFolderIds,
    required Set<int> selectedShowIds,
    bool includeSettings = true,
    DateTime? now,
  }) {
    bool isDescendant(Folder folder, int ancestorId) {
      var parentId = folder.parentId;
      while (parentId != null) {
        if (parentId == ancestorId) return true;
        parentId = store.folder(parentId)?.parentId;
      }
      return false;
    }

    // ライブラリの表示順（ルートは sortOrder、子は設定の並び）で並べる。Swift は取得順（順不同）。
    final ordered = <Folder>[];
    void flatten(Iterable<Folder> folders) {
      for (final f in folders) {
        ordered.add(f);
        flatten(store.sortedChildren(f.id, settings));
      }
    }

    flatten(store.rootFolders);
    final selected = [
      for (final f in ordered)
        if (selectedFolderIds.contains(f.id)) f,
    ];
    final topLevel = [
      for (final f in selected)
        if (!selected.any(
          (other) => other.id != f.id && isDescendant(f, other.id),
        ))
          f,
    ];

    ExportedFolderBranch branch(Folder folder) => ExportedFolderBranch(
      name: folder.name,
      iconName: folder.iconName,
      sortOrder: folder.sortOrder,
      children: [
        for (final c in store.sortedChildren(folder.id, settings)) branch(c),
      ],
      assignedShowFeedURLs: [
        for (final s in store.sortedShowsIn(folder.id, settings)) s.feedURL,
      ],
      folderEpisodeRefs: [
        for (final e in store.sortedEpisodesIn(folder.id, settings))
          ExportedFolderEpisodeRef(
            showFeedURL: store.show(e.showId)!.feedURL,
            audioURL: e.audioURL,
          ),
      ],
    );

    bool coveredByFolderExport(Show show) => store
        .foldersOfShow(show.id)
        .any((g) => topLevel.any((t) => g.id == t.id || isDescendant(g, t.id)));

    final orphans = <String>[];
    final assignments = <ExportedShowAssignment>[];
    final selectedShows = [
      for (final s in store.shows)
        if (selectedShowIds.contains(s.id)) s,
    ];
    for (final show in selectedShows) {
      if (coveredByFolderExport(show)) continue;
      final groups = store.foldersOfShow(show.id);
      if (groups.isEmpty) {
        if (!orphans.contains(show.feedURL)) orphans.add(show.feedURL);
        continue;
      }
      for (final g in groups) {
        assignments.add(
          ExportedShowAssignment(
            feedURL: show.feedURL,
            pathFromRoot: pathFromRoot(store, g),
          ),
        );
      }
    }

    final exportedFeeds = <String>{};
    void collect(Folder folder) {
      exportedFeeds.addAll(store.showsIn(folder.id).map((s) => s.feedURL));
      store.children(folder.id).forEach(collect);
    }

    topLevel.forEach(collect);
    exportedFeeds.addAll(selectedShows.map((s) => s.feedURL));

    final states = <ExportedEpisodeState>[
      for (final show in store.shows)
        if (exportedFeeds.contains(show.feedURL))
          for (final e in store.sortedEpisodesOfShow(show.id, settings))
            if (e.isPlayed || e.playbackPosition > 0 || e.isNew || e.isFavorite)
              ExportedEpisodeState(
                showFeedURL: show.feedURL,
                audioURL: e.audioURL,
                isPlayed: e.isPlayed,
                playbackPosition: e.playbackPosition,
                totalDuration: e.totalDuration,
                isNew: e.isNew,
                isFavorite: e.isFavorite,
              ),
    ];

    return LibraryExport(
      exportedAt: now ?? DateTime.now(),
      rootFolders: [for (final f in topLevel) branch(f)],
      orphanShowFeedURLs: orphans,
      showAssignments: assignments,
      episodeStates: states,
      settings: includeSettings ? settingsSnapshot(settings, language) : null,
    );
  }

  /// ルートからそのフォルダまでの名前（ルートも含む）。
  ///
  /// Swift 版の書き出しはルートの名前を落としている（`dropFirst`）が、取り込みはルートから辿るので、
  /// Swift 版どうしでも別の場所へ入る。Flutter 版はルートを含めて書く（Swift 版も同じ規則で読める）。
  static List<String> pathFromRoot(LibraryStore store, Folder folder) {
    final chain = <String>[];
    Folder? f = folder;
    while (f != null) {
      chain.add(f.name);
      f = f.parentId == null ? null : store.folder(f.parentId!);
    }
    return chain.reversed.toList();
  }

  static ExportedSettings settingsSnapshot(
    AppSettings s,
    AppLanguage language,
  ) => ExportedSettings(
    language: language.code,
    shakeRewindSeconds: s.shakeRewindSeconds,
    folderOrderOption: s.folderOrderOption.name,
    episodeOrderOption: s.episodeOrderOption.name,
    folderSortAscending: s.folderSortAscending,
    episodeSortAscending: s.episodeSortAscending,
    enableHapticFeedback: s.enableHapticFeedback,
    hapticIntensity: s.hapticIntensity.name,
    enableSoundFeedback: s.enableSoundFeedback,
    soundVolume: s.soundVolume,
    skipPlayedEpisodes: s.skipPlayedEpisodes,
    hidePlayedEpisodes: s.hidePlayedEpisodes,
  );

  // ================================================================ 取り込み

  /// 取り込む。順番と規則は Swift 版 `importLibrary` と同じ:
  /// フォルダの枝（同じ階層に同名があれば「名前 (2)」の別フォルダ）→ 所属なし番組 → 所属の割り当て
  /// → エピソードの状態 → 設定。番組は feedURL、エピソードは audioURL で二重にしない。
  ///
  /// Swift 版との違い（ステップ6で決定）:
  /// - 未登録の RSS 番組のフィードは、書き込む前に全部取る。1件でも取れなければ、何も書かずに
  ///   [LibraryImportFeedException]。Swift 版は途中まで書いたまま止まる。
  /// - ローカル番組（`local://` など）はフィードを取らず、識別子だけの番組を作る（エピソードは作らない）。
  ///   Swift 版は RSS として取ろうとして取り込み全体が止まる。
  /// - FREE の上限に当たったら、Swift 版と同じく、そこまでを残して [PlanLimitExceeded]。
  static Future<LibraryImportResult> importLibrary({
    required LibraryExport payload,
    required LibraryStore store,
    required AppSettings settings,
    required LanguageSettings languageSettings,
    required FeedFetcher fetcher,
    required bool isPaid,
  }) async {
    final w = _LibraryWriter(
      store: store,
      settings: settings,
      strings: AppStrings(languageSettings.language),
      isPaid: isPaid,
    );
    await w.fetchMissingFeeds(payload, fetcher);
    for (final root in payload.rootFolders) {
      await w.insertBranch(root, null);
    }
    final restored = await w.writeShowsAndStates(payload);
    if (payload.settings case final s?) {
      applySettings(s, settings, languageSettings);
    }
    return w.result(restored);
  }

  /// iCloud から受けた分を合わせる（Swift `syncImport`）。[importLibrary] との違いは2つだけ:
  /// - 同じ階層に同じ名前のフォルダがあれば、それを使う（アイコンと順番は受けた側に合わせる）。
  ///   「名前 (2)」を作らないので、同期のたびにフォルダが増えない。
  /// - 設定は当てない（端末ごとのもの。Swift と同じ）。
  /// 消すことはしない（Swift と同じく、足して合わせるだけ）。
  static Future<LibraryImportResult> syncImport({
    required LibraryExport payload,
    required LibraryStore store,
    required AppSettings settings,
    required AppStrings strings,
    required FeedFetcher fetcher,
    required bool isPaid,
  }) async {
    final w = _LibraryWriter(
      store: store,
      settings: settings,
      strings: strings,
      isPaid: isPaid,
    );
    await w.fetchMissingFeeds(payload, fetcher);
    for (final root in payload.rootFolders) {
      await w.upsertBranch(root, null);
    }
    return w.result(await w.writeShowsAndStates(payload));
  }

  /// iCloud へ送る分（Swift `buildFullExportPayload`）。全部のフォルダと番組。設定は入れない。
  /// 入るのは名前・URL・再生の状態だけで、ダウンロードした音声や画像は入らない。
  static LibraryExport buildSyncPayload({
    required LibraryStore store,
    required AppSettings settings,
    required AppLanguage language,
    DateTime? now,
  }) => buildExport(
    store: store,
    settings: settings,
    language: language,
    selectedFolderIds: {for (final f in store.folders) f.id},
    selectedShowIds: {for (final s in store.shows) s.id},
    includeSettings: false,
    now: now,
  );

  /// 取り込んだ設定を当てる（Swift `applySettings`）。知らない値は既定に戻す。
  static void applySettings(
    ExportedSettings s,
    AppSettings settings,
    LanguageSettings languageSettings,
  ) {
    final language = AppLanguage.fromCode(s.language);
    if (language != null) languageSettings.language = language;
    T pick<T extends Enum>(List<T> values, String raw, T fallback) =>
        values.where((v) => v.name == raw).firstOrNull ?? fallback;
    settings
      ..shakeRewindSeconds = s.shakeRewindSeconds
      ..folderOrderOption = pick(
        FolderOrderOption.values,
        s.folderOrderOption,
        FolderOrderOption.name,
      )
      ..episodeOrderOption = pick(
        EpisodeOrderOption.values,
        s.episodeOrderOption,
        EpisodeOrderOption.date,
      )
      ..folderSortAscending = s.folderSortAscending
      ..episodeSortAscending = s.episodeSortAscending
      ..enableHapticFeedback = s.enableHapticFeedback
      ..hapticIntensity = pick(
        HapticIntensity.values,
        s.hapticIntensity,
        HapticIntensity.medium,
      )
      ..enableSoundFeedback = s.enableSoundFeedback
      ..soundVolume = s.soundVolume
      ..skipPlayedEpisodes = s.skipPlayedEpisodes
      ..hidePlayedEpisodes = s.hidePlayedEpisodes ?? false;
  }
}

/// 取り込みと同期で同じ書き込み（Swift `importLibrary` / `syncImport` の共通部分）。
class _LibraryWriter {
  _LibraryWriter({
    required this.store,
    required this.settings,
    required this.strings,
    required this.isPaid,
  });

  final LibraryStore store;
  final AppSettings settings;
  final AppStrings strings;
  final bool isPaid;

  final _feeds = <String, ParsedFeed>{};
  var createdFolders = 0;
  var createdShows = 0;
  var localShows = 0;

  LibraryImportResult result(int restored) => LibraryImportResult(
    createdFolders: createdFolders,
    createdShows: createdShows,
    restoredEpisodeStates: restored,
    localShowsWithoutFiles: localShows,
  );

  /// 書き込む前に、未登録の RSS 番組のフィードを全部取る。1件でも取れなければ何も書かない。
  Future<void> fetchMissingFeeds(
    LibraryExport payload,
    FeedFetcher fetcher,
  ) async {
    final needed = <String>{};
    void need(String feedURL) {
      if (store.showByFeedURL(feedURL) == null &&
          !LocalAudioURL.isLocalShowFeedURL(feedURL)) {
        needed.add(FeedURL.normalize(feedURL));
      }
    }

    void needBranch(ExportedFolderBranch b) {
      b.assignedShowFeedURLs.forEach(need);
      for (final r in b.folderEpisodeRefs) {
        need(r.showFeedURL);
      }
      b.children.forEach(needBranch);
    }

    payload.rootFolders.forEach(needBranch);
    payload.orphanShowFeedURLs.forEach(need);
    for (final a in payload.showAssignments) {
      need(a.feedURL);
    }
    for (final url in needed) {
      try {
        _feeds[url] = await fetcher.fetch(url);
      } catch (error) {
        throw LibraryImportFeedException(url, error);
      }
    }
  }

  Future<Show?> ensureShow(String feedURL) async {
    final existing = store.showByFeedURL(feedURL);
    if (existing != null) return existing;
    if (LocalAudioURL.isLocalShowFeedURL(feedURL)) {
      final title = feedURL == LocalAudioURL.importedFilesShowFeedURL
          ? strings.localFilesShowTitle
          : strings.untitledShow;
      final created = await store.addShow(
        title: title,
        feedURL: feedURL,
        isPaid: isPaid,
      );
      createdShows++;
      localShows++;
      return created.show;
    }
    final feed = _feeds[FeedURL.normalize(feedURL)];
    if (feed == null) return null;
    final created = await store.addShow(
      title: feed.title,
      feedURL: feedURL,
      artworkURL: feed.artworkURL,
      isPaid: isPaid,
    );
    createdShows++;
    await store.insertEpisodes(created.show.id, [
      for (final (i, item) in feed.episodes.indexed)
        EpisodeDraft(
          title: strings.resolvedEpisodeTitle(item.title),
          audioURL: item.audioURL,
          number: item.number,
          artworkURL: item.artworkURL,
          publishedAt: item.publishedAt,
          summary: item.summary,
          sortOrder: i,
        ),
    ]);
    return created.show;
  }

  Episode? episodeOf(Show show, String audioURL) => store
      .episodesOfShow(show.id)
      .where((e) => e.audioURL == audioURL)
      .firstOrNull;

  List<Folder> siblings(int? parentId) => parentId == null
      ? store.rootFolders
      : store.sortedChildren(parentId, settings);

  String uniqueName(String name, int? parentId) {
    final names = {for (final f in siblings(parentId)) f.name};
    var candidate = name;
    for (var n = 2; names.contains(candidate); n++) {
      candidate = '$name ($n)';
    }
    return candidate;
  }

  /// 取り込み: 同名があれば「名前 (2)」の別フォルダを作る。
  Future<void> insertBranch(ExportedFolderBranch b, int? parentId) async {
    final folder = await store.createFolder(
      name: uniqueName(b.name, parentId),
      iconName: b.iconName,
      parentId: parentId,
      sortOrder: parentId == null ? null : store.children(parentId).length,
      isPaid: isPaid,
    );
    createdFolders++;
    await _fillBranch(b, folder);
    for (final child in b.children) {
      await insertBranch(child, folder.id);
    }
  }

  /// 同期: 同名があればそれを使う（Swift `upsertFolderBranch`）。
  Future<void> upsertBranch(ExportedFolderBranch b, int? parentId) async {
    var folder = siblings(parentId).where((f) => f.name == b.name).firstOrNull;
    if (folder != null) {
      if (folder.sortOrder != b.sortOrder || folder.iconName != b.iconName) {
        folder
          ..sortOrder = b.sortOrder
          ..iconName = b.iconName;
        await store.saveFolder(folder);
      }
    } else {
      folder = await store.createFolder(
        name: b.name,
        iconName: b.iconName,
        parentId: parentId,
        sortOrder: b.sortOrder,
        isPaid: isPaid,
      );
      createdFolders++;
    }
    await _fillBranch(b, folder);
    for (final child in b.children) {
      await upsertBranch(child, folder.id);
    }
  }

  Future<void> _fillBranch(ExportedFolderBranch b, Folder folder) async {
    for (final feed in b.assignedShowFeedURLs) {
      final show = await ensureShow(feed);
      if (show != null) await store.linkShowToFolder(show.id, folder.id);
    }
    for (final ref in b.folderEpisodeRefs) {
      final show = await ensureShow(ref.showFeedURL);
      final episode = show == null ? null : episodeOf(show, ref.audioURL);
      if (episode != null) {
        await store.linkEpisodeToFolder(episode.id, folder.id);
      }
    }
  }

  Future<Folder> resolveOrCreate(List<String> path) async {
    if (path.isEmpty) {
      final first = store.rootFolders.firstOrNull;
      if (first != null) return first;
      createdFolders++;
      return store.createFolder(
        name: strings.defaultFolderImport,
        iconName: 'tray.and.arrow.down',
        sortOrder: 0,
        isPaid: isPaid,
      );
    }
    Folder? parent;
    for (final name in path) {
      final match = siblings(parent?.id)
          .where((f) => f.name == name)
          .firstOrNull;
      if (match != null) {
        parent = match;
      } else {
        parent = await store.createFolder(
          name: name,
          parentId: parent?.id,
          sortOrder: parent == null ? null : store.children(parent.id).length,
          isPaid: isPaid,
        );
        createdFolders++;
      }
    }
    return parent!;
  }

  /// 所属なし番組 → 所属の割り当て → エピソードの状態。戻すのは状態を当てた数。
  Future<int> writeShowsAndStates(LibraryExport payload) async {
    for (final feed in payload.orphanShowFeedURLs) {
      await ensureShow(feed);
    }
    for (final a in payload.showAssignments) {
      final show = await ensureShow(a.feedURL);
      if (show == null) continue;
      final folder = await resolveOrCreate(a.pathFromRoot);
      await store.linkShowToFolder(show.id, folder.id);
    }
    final changed = <Episode>[];
    for (final state in payload.episodeStates) {
      final show = store.showByFeedURL(state.showFeedURL);
      final episode = show == null ? null : episodeOf(show, state.audioURL);
      if (episode == null) continue;
      episode
        ..isPlayed = state.isPlayed
        ..playbackPosition = state.playbackPosition
        ..isNew = state.isNew
        ..isFavorite = state.isFavorite;
      if (state.totalDuration > 0) episode.totalDuration = state.totalDuration;
      changed.add(episode);
    }
    if (changed.isNotEmpty) await store.saveEpisodes(changed);
    return changed.length;
  }
}
