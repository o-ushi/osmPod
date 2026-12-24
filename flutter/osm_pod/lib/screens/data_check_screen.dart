import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:path_provider/path_provider.dart';

import '../data/feed_parser.dart';
import '../data/library_export.dart';
import '../data/library_sorting.dart';
import '../data/library_store.dart';
import '../data/library_transfer.dart';
import '../data/models.dart';
import '../data/plan_limits.dart';
import '../l10n/app_strings.dart';
import '../settings/app_settings.dart';
import '../settings/language_settings.dart';
import '../state/notifier_scope.dart';
import '../theme/app_palette.dart';
import '../theme/app_text.dart';
import '../widgets/subpage.dart';

/// ステップ5の確認画面。保存したフォルダ名・番組名・エピソード題を出すだけ。ステップ7で骨格に置き換える。
class DataCheckScreen extends StatelessWidget {
  const DataCheckScreen({super.key});

  /// 確認用の見本番組。何度入れても1件のまま（feedURL の重複判定を通る）。
  static Future<String> addSample(LibraryStore store) async {
    try {
      final folder = store.rootFolders.firstOrNull;
      final result = await store.addShow(
        title: 'Sample Show',
        feedURL: '  https://example.com/osmpod-sample.xml ',
        folderId: folder?.id,
        isPaid: false,
      );
      await store.insertEpisodes(result.show.id, [
        for (var i = 1; i <= 2; i++)
          EpisodeDraft(
            title: 'Sample Episode $i',
            audioURL: 'https://example.com/osmpod-sample-$i.mp3',
            number: i,
            sortOrder: i,
            publishedAt: DateTime.utc(2026, 12, i),
          ),
      ]);
      return result.created ? 'created' : 'already registered';
    } on PlanLimitExceeded catch (e) {
      return e.toString();
    }
  }

  /// ステップ6の確認用。アプリの Documents の `import.json` を取り込む。
  static Future<String> importFromDocuments({
    required LibraryStore store,
    required AppSettings settings,
    required LanguageSettings language,
    required bool isPaid,
  }) async {
    final file = File(
      '${(await getApplicationDocumentsDirectory()).path}/import.json',
    );
    try {
      final result = await LibraryTransfer.importLibrary(
        payload: LibraryExport.decode(await file.readAsString()),
        store: store,
        settings: settings,
        languageSettings: language,
        fetcher: HttpFeedFetcher(),
        isPaid: isPaid,
      );
      return 'imported: folders +${result.createdFolders}, shows +${result.createdShows}, '
          'states ${result.restoredEpisodeStates}, local ${result.localShowsWithoutFiles}';
    } on LibraryImportFeedException catch (e) {
      return 'import failed: ${e.message(AppStrings(language.language))}';
    } catch (e) {
      return 'import failed: $e';
    }
  }

  /// ステップ6の確認用。全部を選んだ書き出しを Documents へ書く（ファイル名は Swift と同じ形）。
  static Future<String> exportToDocuments({
    required LibraryStore store,
    required AppSettings settings,
    required LanguageSettings language,
  }) async {
    final now = DateTime.now();
    final export = LibraryTransfer.buildExport(
      store: store,
      settings: settings,
      language: language.language,
      selectedFolderIds: {for (final f in store.folders) f.id},
      selectedShowIds: {for (final s in store.shows) s.id},
      now: now,
    );
    final name = ExportDate.fileName(now);
    await File('${(await getApplicationDocumentsDirectory()).path}/$name')
        .writeAsString(export.encode());
    return 'exported: $name';
  }

  static String status = '';

  @override
  Widget build(BuildContext context) {
    final store = NotifierScope.of<LibraryStore>(context);
    final settings = NotifierScope.of<AppSettings>(context);
    final caption = AppText.footnote.copyWith(color: AppPalette.secondaryText);
    return OsmSubpageScaffold(
      title: 'Library data',
      includesTopSafeArea: true,
      body: ListView(
        padding: const EdgeInsets.only(bottom: 40),
        children: [
          if (status.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
              child: Text(status, style: caption),
            ),
          OsmSettingsSection(
            header: 'Folders (${store.folderCount})',
            rows: [
              for (final (f, depth) in _flatten(store, settings)) ...[
                OsmSettingsRow(
                  title: '${'　' * depth}${f.name}  [${f.iconName}]',
                  trailing: Text(
                    [
                      'order ${f.sortOrder}',
                      if (f.isFavoriteRoot) 'favoriteRoot',
                      '${store.showsIn(f.id).length} shows',
                      if (store.episodesIn(f.id).isNotEmpty)
                        '${store.episodesIn(f.id).length} eps',
                    ].join(' · '),
                    style: caption,
                  ),
                ),
              ],
            ],
          ),
          OsmSettingsSection(
            header: 'Shows (${store.showCount})',
            rows: [
              for (final s in store.shows)
                OsmSettingsRow(
                  title: s.title,
                  trailing: Text(
                    '${store.foldersOfShow(s.id).map((f) => f.name).join(', ')} · '
                    '${store.episodesOfShow(s.id).length} eps',
                    style: caption,
                  ),
                ),
            ],
          ),
          OsmSettingsSection(
            header: 'Episodes (${store.episodes.length})',
            rows: [
              for (final e in store.episodes)
                OsmSettingsRow(
                  title: e.title,
                  trailing: Text('#${e.number ?? '-'}', style: caption),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

List<(Folder, int)> _flatten(LibraryStore store, AppSettings settings) {
  final out = <(Folder, int)>[];
  void walk(Iterable<Folder> folders, int depth) {
    for (final f in folders) {
      out.add((f, depth));
      walk(store.sortedChildren(f.id, settings), depth + 1);
    }
  }

  walk(store.rootFolders, 0);
  return out;
}
