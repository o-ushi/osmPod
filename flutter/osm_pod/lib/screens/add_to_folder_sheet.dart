import 'package:flutter/widgets.dart';

import '../data/library_actions.dart';
import '../data/library_store.dart';
import '../data/models.dart';
import '../settings/app_settings.dart';
import '../settings/language_settings.dart';
import '../state/notifier_scope.dart';
import '../theme/app_palette.dart';
import '../theme/app_text.dart';
import '../widgets/feedback.dart';
import '../widgets/osm_surface.dart';
import '../widgets/sheet.dart';
import '../widgets/sf_symbol.dart';
import '../widgets/tap_area.dart';

/// 選んだエピソードを入れるフォルダを選ぶ（Swift `AddEpisodeToGroupSheet`）。
/// 押すたびに入れる／出すが切り替わる。全部入っているフォルダに印が付く。
class AddToFolderSheet extends StatelessWidget {
  const AddToFolderSheet({super.key, required this.episodes, this.controller});

  final List<Episode> episodes;
  final ScrollController? controller;

  static Future<void> open(BuildContext context, List<Episode> episodes) =>
      pushSheet<void>(
        context,
        (_, controller) =>
            AddToFolderSheet(episodes: episodes, controller: controller),
      );

  @override
  Widget build(BuildContext context) {
    final s = NotifierScope.of<LanguageSettings>(context).strings;
    final store = NotifierScope.of<LibraryStore>(context);
    final settings = NotifierScope.of<AppSettings>(context);
    final items = store.flattenedFolders(settings);
    return OsmSubpageScaffoldWithDone(
      title: episodes.length == 1
          ? s.addToFolder
          : s.addCountToFolderTitle(episodes.length),
      doneLabel: s.ok,
      body: ListView(
        controller: controller,
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          OsmSurface(
            child: Column(
              children: [
                for (final (i, item) in items.indexed) ...[
                  if (i > 0)
                    Container(
                      height: 1,
                      margin: EdgeInsets.only(left: 62.0 + item.depth * 18),
                      color: AppPalette.separator,
                    ),
                  _FolderChoice(
                    folder: item.folder,
                    depth: item.depth,
                    isSelected: _allIn(store, item.folder),
                    onTap: () {
                      provideFeedback(context);
                      store.toggleEpisodesInFolder(episodes, item.folder);
                    },
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  bool _allIn(LibraryStore store, Folder folder) {
    if (episodes.isEmpty) return false;
    final ids = store.episodesIn(folder.id).map((e) => e.id).toSet();
    return episodes.every((e) => ids.contains(e.id));
  }
}

class _FolderChoice extends StatelessWidget {
  const _FolderChoice({
    required this.folder,
    required this.depth,
    required this.isSelected,
    required this.onTap,
  });

  final Folder folder;
  final int depth;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => TapArea(
    onTap: onTap,
    child: Padding(
      padding: EdgeInsets.fromLTRB(14.0 + depth * 18, 10, 16, 10),
      child: Row(
        children: [
          GradientBadge(
            symbol: folder.iconName,
            color: AppPalette.folderTint(folder.iconName),
            size: 34,
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Text(
              folder.name,
              style: AppText.body.copyWith(color: AppPalette.primaryText),
            ),
          ),
          SfSymbol(
            isSelected ? 'checkmark.circle.fill' : 'circle',
            size: 22,
            color: isSelected ? AppPalette.accent : AppPalette.tertiaryText,
          ),
        ],
      ),
    ),
  );
}
