import 'package:flutter/widgets.dart';

import '../../data/library_actions.dart';
import '../../data/library_sorting.dart';
import '../../data/library_store.dart';
import '../../data/models.dart';
import '../../playback/now_playing.dart';
import '../../settings/app_settings.dart';
import '../../settings/language_settings.dart';
import '../../settings/plan_store.dart';
import '../../state/episode_jump.dart';
import '../../state/notifier_scope.dart';
import '../../theme/app_palette.dart';
import '../../theme/app_text.dart';
import '../../widgets/anchored_menu.dart';
import '../../widgets/artwork.dart';
import '../../widgets/feedback.dart';
import '../../widgets/folder_card.dart';
import '../../widgets/osm_surface.dart';
import '../../widgets/sf_symbol.dart';
import '../../widgets/swipe_actions.dart';
import '../../widgets/tap_area.dart';
import '../add_to_folder_sheet.dart';
import '../episode_picker_sheet.dart';
import '../add_show/add_show_sheet.dart';
import '../folder_edit_sheet.dart';
import 'drag_item.dart';
import 'episode_row.dart';

/// ルートのフォルダ1つ（カード1枚）。正は Swift `GroupSectionView`。
/// 「お気に入り」の中に出すショートカット（⭐️ を付けたフォルダ）も同じものを入れ子で使う。
class FolderSection extends StatelessWidget {
  const FolderSection({
    super.key,
    required this.folder,
    this.isShortcut = false,
    this.scope = '',
  });

  final Folder folder;
  final bool isShortcut;

  /// 画面のどこに置いたか。同じフォルダや番組が二か所に出ても（ショートカット、複数フォルダの番組）、
  /// エピソード一覧の id が重ならないようにする。
  final String scope;

  @override
  Widget build(BuildContext context) {
    final store = NotifierScope.of<LibraryStore>(context);
    final tree = _FolderTree(
      folder: folder,
      isSection: true,
      depth: 0,
      showsKey: store.folderStateID(folder),
      allowsPins: !isShortcut,
      scope: '$scope/${folder.id}',
    );
    if (isShortcut) {
      return Padding(padding: const EdgeInsets.only(left: 12), child: tree);
    }
    return OsmFolderCard(children: [tree]);
  }
}

/// フォルダの見出しと中身。[isSection] はルート（とショートカット）で、既定で開いている。
/// 子フォルダは既定で閉じている（Swift `SubfolderRowView`）。番組の開閉は、ルートのフォルダ単位で覚える。
class _FolderTree extends StatelessWidget {
  const _FolderTree({
    required this.folder,
    required this.isSection,
    required this.depth,
    required this.showsKey,
    required this.scope,
    this.allowsPins = false,
  });

  final Folder folder;
  final bool isSection;
  final int depth;
  final String showsKey;
  final String scope;
  final bool allowsPins;

  @override
  Widget build(BuildContext context) {
    final store = NotifierScope.of<LibraryStore>(context);
    final settings = NotifierScope.of<AppSettings>(context);
    final stateID = store.folderStateID(folder);
    final expanded = settings.isFolderExpanded(
      stateID,
      defaultValue: isSection,
    );
    final isFavoriteSection =
        allowsPins && LibraryStore.isFavoriteLibrarySection(folder);
    final pinned = isFavoriteSection
        ? store.pinnedTargets(folder)
        : const <Folder>[];
    final children = store.sortedChildren(folder.id, settings);
    final shows = store.sortedShowsIn(folder.id, settings);
    final episodes = LibraryActions.visible(
      store.sortedEpisodesIn(folder.id, settings),
      settings,
    );
    final hasContents =
        pinned.isNotEmpty ||
        children.isNotEmpty ||
        shows.isNotEmpty ||
        store.episodesIn(folder.id).isNotEmpty;
    final indent = 16.0 + depth * 14;
    final dividerIndent = indent + 50;
    // 子フォルダと番組（とショートカット）が10件以上なら、下の「先頭へ・末尾へ」の対象にする。
    // 直下の回は、その一覧が自分で載せる。
    final contentsId = '$scope/contents';
    final rowKeys = [
      for (final t in pinned) 'pin:${t.id}',
      for (final c in children) 'folder:${c.id}',
      for (final sh in shows) 'show:${sh.id}',
    ];
    GlobalKey? rowKey(String key) =>
        JumpListRegistration.keyOf(context, contentsId, rowKeys.length, key);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        _FolderHeader(
          folder: folder,
          isSection: isSection,
          depth: depth,
          isExpanded: expanded,
          hasContents: hasContents,
          onToggle: () {
            provideFeedback(context);
            settings.setFolderExpanded(!expanded, stateID);
          },
        ),
        AnimatedSize(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeInOut,
          alignment: Alignment.topCenter,
          child: !expanded
              ? const SizedBox(width: double.infinity)
              : JumpListRegistration(
                  id: contentsId,
                  rowKeys: rowKeys,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (final target in pinned) ...[
                        OsmCardDivider(leading: dividerIndent),
                        KeyedSubtree(
                          key: rowKey('pin:${target.id}'),
                          child: FolderSection(
                            folder: target,
                            isShortcut: true,
                            scope: '$scope/pin',
                          ),
                        ),
                      ],
                      for (final child in children) ...[
                        OsmCardDivider(leading: dividerIndent),
                        KeyedSubtree(
                          key: rowKey('folder:${child.id}'),
                          child: _FolderTree(
                            folder: child,
                            isSection: false,
                            depth: depth + 1,
                            showsKey: showsKey,
                            scope: '$scope/${child.id}',
                          ),
                        ),
                      ],
                      for (final show in shows) ...[
                        OsmCardDivider(leading: dividerIndent),
                        KeyedSubtree(
                          key: rowKey('show:${show.id}'),
                          child: _ShowNode(
                            show: show,
                            folderId: folder.id,
                            showsKey: showsKey,
                            indent: indent,
                            scope: scope,
                          ),
                        ),
                      ],
                      if (episodes.isNotEmpty) ...[
                        OsmCardDivider(leading: dividerIndent),
                        EpisodeList(
                          id: '$scope/episodes',
                          episodes: episodes,
                          folderId: folder.id,
                          indent: indent,
                        ),
                      ],
                    ],
                  ),
                ),
        ),
      ],
    );
  }
}

/// フォルダの見出し行。押すと開閉、左へスワイプで編集・削除、長押しで並び替えと子フォルダ作成。
/// 番組やエピソードを落とすと、このフォルダへ入る。
class _FolderHeader extends StatelessWidget {
  const _FolderHeader({
    required this.folder,
    required this.isSection,
    required this.depth,
    required this.isExpanded,
    required this.hasContents,
    required this.onToggle,
  });

  final Folder folder;
  final bool isSection;
  final int depth;
  final bool isExpanded;
  final bool hasContents;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final s = NotifierScope.of<LanguageSettings>(context).strings;
    final store = NotifierScope.of<LibraryStore>(context);
    final isFavoriteSection = LibraryStore.isFavoriteLibrarySection(folder);
    return DragTarget<LibraryDragItem>(
      onWillAcceptWithDetails: (_) => true,
      onAcceptWithDetails: (details) {
        provideFeedback(context);
        switch (details.data) {
          case ShowDragItem(:final showId, :final fromFolderId):
            store.moveShow(
              showId,
              fromFolderId: fromFolderId,
              toFolderId: folder.id,
            );
          case EpisodeDragItem(:final episodeId, :final fromFolderId):
            store.moveEpisode(
              episodeId,
              fromFolderId: fromFolderId,
              toFolderId: folder.id,
            );
        }
      },
      builder: (context, candidates, _) => AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        color: candidates.isNotEmpty
            ? AppPalette.accent.withValues(alpha: 0.12)
            : const Color(0x00000000),
        child: SwipeActions(
          editLabel: s.editFolder,
          deleteLabel: s.delete,
          onEdit: () => FolderEditSheet.open(context, folder: folder),
          onDelete: () {
            provideFeedback(context);
            store.deleteFolder(folder.id);
          },
          child: Builder(
            builder: (anchor) => GestureDetector(
              onLongPress: () => _openMenu(anchor),
              child: OsmFolderHeaderRow(
                name: folder.name,
                iconName: folder.iconName,
                badgeSize: isSection ? 40 : 34,
                leadingInset: 14.0 + depth * 14,
                isExpanded: isExpanded,
                hasChildren: hasContents,
                hasNewEpisode: store.folderHasNew(folder.id),
                hasInProgressEpisode: store.folderHasDirectInProgress(
                  folder.id,
                ),
                onTap: hasContents ? onToggle : null,
                // 「＋」でこのフォルダに番組を追加（登録先が入った状態で開く）。⭐️は子フォルダだけ。
                trailing: isFavoriteSection
                    ? null
                    : Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _AddShowButton(folder: folder),
                          if (!isSection) _StarButton(folder: folder),
                        ],
                      ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _openMenu(BuildContext anchor) async {
    provideFeedback(anchor);
    final s = NotifierScope.read<LanguageSettings>(anchor).strings;
    final store = NotifierScope.read<LibraryStore>(anchor);
    final picked = await showAnchoredMenu<String>(anchor, [
      if (folder.isRoot) ...[
        AnchoredMenuItem(
          s.moveFolderUp,
          value: 'up',
          symbol: 'arrow.up',
          isEnabled: store.canMoveRootFolder(folder, up: true),
        ),
        AnchoredMenuItem(
          s.moveFolderDown,
          value: 'down',
          symbol: 'arrow.down',
          isEnabled: store.canMoveRootFolder(folder, up: false),
        ),
      ],
      AnchoredMenuItem(s.addShowToThisFolder, value: 'addShow', symbol: 'plus'),
      AnchoredMenuItem(
        s.createSubfolder,
        value: 'sub',
        symbol: 'folder.badge.plus',
      ),
    ]);
    if (!anchor.mounted) return;
    switch (picked) {
      case 'up':
        await store.moveRootFolder(folder, up: true);
      case 'down':
        await store.moveRootFolder(folder, up: false);
      case 'addShow':
        await AddShowSheet.open(anchor, folder: folder);
      case 'sub':
        await FolderEditSheet.open(anchor, parent: folder);
    }
  }
}

/// フォルダの見出しの「＋」。このフォルダを登録先にして番組追加を開く。
class _AddShowButton extends StatelessWidget {
  const _AddShowButton({required this.folder});

  final Folder folder;

  @override
  Widget build(BuildContext context) {
    final s = NotifierScope.of<LanguageSettings>(context).strings;
    return TapArea(
      semanticLabel: '${s.addShowToThisFolder}: ${folder.name}',
      onTap: () {
        provideFeedback(context);
        AddShowSheet.open(context, folder: folder);
      },
      child: Padding(
        padding: const EdgeInsets.all(6),
        child: Container(
          width: 26,
          height: 26,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: AppPalette.accent.withValues(alpha: 0.1),
          ),
          alignment: Alignment.center,
          child: const SfSymbol(
            'plus',
            size: 12,
            weight: SfWeight.bold,
            color: AppPalette.accent,
          ),
        ),
      ),
    );
  }
}

/// 子フォルダの⭐️（お気に入りにショートカットを置く）。
class _StarButton extends StatelessWidget {
  const _StarButton({required this.folder});

  final Folder folder;

  @override
  Widget build(BuildContext context) {
    final s = NotifierScope.of<LanguageSettings>(context).strings;
    return TapArea(
      semanticLabel: s.favorite,
      onTap: () {
        provideFeedback(context);
        NotifierScope.read<LibraryStore>(context).toggleFolderFavorite(
          folder,
          isPaid: NotifierScope.read<PlanStore>(context).isPaid,
          strings: s,
        );
      },
      child: Padding(
        padding: const EdgeInsets.all(6),
        child: SfSymbol(
          folder.isFavorite ? 'star.fill' : 'star',
          size: 16,
          color: folder.isFavorite ? AppPalette.star : AppPalette.tertiaryText,
        ),
      ),
    );
  }
}

/// フォルダの中の番組1つ。押すと回の一覧を開閉、長押しで持ち上げて別のフォルダへ、
/// 動かさずに離すと「エピソード一覧」「フォルダから外す」。
class _ShowNode extends StatelessWidget {
  const _ShowNode({
    required this.show,
    required this.folderId,
    required this.showsKey,
    required this.indent,
    required this.scope,
  });

  final Show show;
  final int folderId;
  final String showsKey;
  final double indent;
  final String scope;

  @override
  Widget build(BuildContext context) {
    final s = NotifierScope.of<LanguageSettings>(context).strings;
    final store = NotifierScope.of<LibraryStore>(context);
    final settings = NotifierScope.of<AppSettings>(context);
    final open = settings.expandedShowIDs(showsKey);
    final isOpen = open.contains(show.feedURL);
    final episodes = LibraryActions.visible(
      store.sortedEpisodesOfShow(show.id, settings),
      settings,
    );
    void toggle() {
      provideFeedback(context);
      final next = {...open};
      if (!next.remove(show.feedURL)) next.add(show.feedURL);
      settings.setExpandedShowIDs(next, showsKey);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        SwipeActions(
          editLabel: s.episodeList,
          deleteLabel: s.removeFromFolder,
          onEdit: () => EpisodePickerSheet.openForShow(context, show),
          onDelete: () {
            provideFeedback(context);
            store.removeShowFromFolder(show.id, folderId);
          },
          child: Builder(
            builder: (anchor) => DragOrHold(
              data: ShowDragItem(show.id, folderId),
              label: show.title,
              onHold: () => _openMenu(anchor),
              child: TapArea(
                onTap: episodes.isEmpty ? null : toggle,
                child: _ShowRow(
                  show: show,
                  indent: indent,
                  hasEpisodes: episodes.isNotEmpty,
                  isOpen: isOpen,
                ),
              ),
            ),
          ),
        ),
        AnimatedSize(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeInOut,
          alignment: Alignment.topCenter,
          child: isOpen && episodes.isNotEmpty
              ? EpisodeList(
                  id: '$scope/show-${show.id}',
                  episodes: episodes,
                  indent: indent,
                )
              : const SizedBox(width: double.infinity),
        ),
      ],
    );
  }

  Future<void> _openMenu(BuildContext anchor) async {
    final s = NotifierScope.read<LanguageSettings>(anchor).strings;
    final store = NotifierScope.read<LibraryStore>(anchor);
    final picked = await showAnchoredMenu<String>(anchor, [
      AnchoredMenuItem(s.episodeList, value: 'list', symbol: 'list.bullet'),
      AnchoredMenuItem(
        s.removeFromFolder,
        value: 'remove',
        symbol: 'trash',
        isDestructive: true,
      ),
    ]);
    if (!anchor.mounted) return;
    switch (picked) {
      case 'list':
        await EpisodePickerSheet.openForShow(anchor, show);
      case 'remove':
        await store.removeShowFromFolder(show.id, folderId);
    }
  }
}

class _ShowRow extends StatelessWidget {
  const _ShowRow({
    required this.show,
    required this.indent,
    required this.hasEpisodes,
    required this.isOpen,
  });

  final Show show;
  final double indent;
  final bool hasEpisodes;
  final bool isOpen;

  @override
  Widget build(BuildContext context) {
    final store = NotifierScope.of<LibraryStore>(context);
    final settings = NotifierScope.of<AppSettings>(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(indent - 2, 9, 14, 9),
      child: Row(
        children: [
          ArtworkImage(
            url: store.showArtwork(show, settings),
            placeholderSymbol: 'dot.radiowaves.left.and.right',
            size: 44,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 2,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        show.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: AppText.subheadline.semibold.copyWith(
                          color: AppPalette.primaryText,
                        ),
                      ),
                    ),
                    if (store.showHasNew(show.id)) ...[
                      const SizedBox(width: 6),
                      const StatusDot(AppPalette.newIndicator),
                    ],
                  ],
                ),
                Text(
                  show.feedURL,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.caption.copyWith(
                    color: AppPalette.secondaryText,
                  ),
                ),
              ],
            ),
          ),
          if (hasEpisodes) ...[
            if (store.showHasInProgress(show.id)) ...[
              const SizedBox(width: 6),
              const StatusDot(AppPalette.inProgress),
            ],
            const SizedBox(width: 6),
            AnimatedRotation(
              turns: isOpen ? 0.25 : 0,
              duration: const Duration(milliseconds: 200),
              child: const SfSymbol(
                'chevron.right',
                size: 13,
                weight: SfWeight.semibold,
                color: AppPalette.tertiaryText,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// 開いたエピソードの一覧。10件以上なら、下の「先頭へ・再生中へ・末尾へ」の対象にする。
/// [folderId] があるのはフォルダ直下の回で、左スワイプの削除はフォルダから外す。
/// 番組の回の一覧では削除を出さない（Swift はここで「フォルダから外す」を呼ぶが、
/// その回はフォルダに直接入っていないので何も起きなかった）。
class EpisodeList extends StatelessWidget {
  const EpisodeList({
    super.key,
    required this.id,
    required this.episodes,
    this.folderId,
    this.indent = 16,
  });

  final String id;
  final List<Episode> episodes;
  final int? folderId;
  final double indent;

  @override
  Widget build(BuildContext context) {
    final s = NotifierScope.of<LanguageSettings>(context).strings;
    final store = NotifierScope.read<LibraryStore>(context);
    final folderId = this.folderId;
    return JumpListRegistration(
      id: id,
      rowKeys: [for (final e in episodes) e.audioURL],
      audioURLs: {for (final e in episodes) e.audioURL},
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final (i, e) in episodes.indexed) ...[
            if (i > 0) OsmCardDivider(leading: indent),
            SwipeActions(
              key: ValueKey(e.id),
              editLabel: s.addToFolder,
              deleteLabel: s.removeFromFolder,
              onEdit: () => AddToFolderSheet.open(context, [e]),
              onDelete: folderId == null
                  ? null
                  : () {
                      provideFeedback(context);
                      store.unlinkEpisodeFromFolder(e.id, folderId);
                    },
              child: DragOrHold(
                data: EpisodeDragItem(e.id, folderId),
                label: episodeDisplayTitle(e),
                onHold: () => showPlayedStateSheet(context, e),
                child: KeyedSubtree(
                  key: JumpListRegistration.keyOf(
                    context,
                    id,
                    episodes.length,
                    e.audioURL,
                  ),
                  child: EpisodeRow(
                    episode: e,
                    indent: indent,
                    onTap: () =>
                        NotifierScope.read<NowPlaying>(context).select(e),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
