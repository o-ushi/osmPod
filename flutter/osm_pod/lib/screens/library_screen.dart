import 'package:cupertino_ui/cupertino_ui.dart'
    show CupertinoSliverRefreshControl;

import 'settings/help_sheet.dart';
import 'settings/plan_sheet.dart';
import 'settings/settings_sheet.dart';

import 'package:flutter/widgets.dart';

import '../data/library_actions.dart';
import '../data/library_refresh.dart';
import '../data/library_store.dart';
import '../playback/now_playing.dart';
import '../settings/app_settings.dart';
import '../settings/language_settings.dart';
import '../state/episode_jump.dart';
import '../state/notifier_scope.dart';
import '../state/startup_link.dart';
import '../theme/app_palette.dart';
import '../theme/app_text.dart';
import '../widgets/feedback.dart';
import '../widgets/more_menu.dart';
import '../widgets/osm_surface.dart';
import '../widgets/scene_header.dart';
import '../widgets/sheet.dart';
import '../widgets/sf_symbol.dart';
import '../widgets/status_bar.dart';
import '../widgets/subpage.dart';
import '../widgets/tap_area.dart';
import 'add_to_folder_sheet.dart';
import 'add_show/add_show_sheet.dart';
import 'episode_picker_sheet.dart';
import 'folder_edit_sheet.dart';
import 'library/episode_row.dart';
import 'library/folder_section.dart';
import 'library/sort_panel.dart';

/// ライブラリ（正は Swift `MainView`）。上の帯（ボタンと検索）、フォルダのカード、引っ張って更新、
/// 長い一覧のジャンプ、左端スワイプでスタートアップへ。
class LibraryScreen extends StatefulWidget {
  const LibraryScreen({super.key, this.bottomInset = 0});

  /// ミニプレーヤーの分、一覧の下を空ける。
  final double bottomInset;

  @override
  State<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends State<LibraryScreen> {
  final _search = TextEditingController();
  final _moreKey = GlobalKey();
  final _sortKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    _search.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  /// 全番組の更新。メニューからも引っ張ってもこれ。終わったら件数を出す（Swift `refreshShowLibrary`）。
  Future<void> _refresh() async {
    final s = NotifierScope.read<LanguageSettings>(context).strings;
    final result = await NotifierScope.read<LibraryRefresher>(context)
        .refreshAll(s);
    if (!mounted) return;
    await showMessage(
      context,
      title: s.refreshResultTitle,
      message: result.message(s),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = NotifierScope.of<LanguageSettings>(context).strings;
    final settings = NotifierScope.of<AppSettings>(context);
    final nowPlaying = NotifierScope.of<NowPlaying>(context);
    final jump = NotifierScope.of<EpisodeJump>(context);
    final query = _search.text.trim();
    final active = jump.active;
    return SceneStatusBar(
      child: ColoredBox(
        color: AppPalette.background,
        child: Stack(
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SceneNavBar(
                  title: 'osmPod',
                  searchController: _search,
                  searchPlaceholder: s.searchPrompt,
                  searchShortPlaceholder: s.search,
                  trailing: [
                    SceneHeaderButton(
                      symbol: 'forward.end.fill',
                      semanticLabel: s.skipToNextEpisode,
                      // 何も再生していなければ押せない（Swift と同じ）。
                      onTap: nowPlaying.episode == null
                          ? null
                          : () {
                              provideFeedback(context);
                              nowPlaying.skipToNext();
                            },
                    ),
                    SceneHeaderButton(
                      symbol: 'shuffle',
                      semanticLabel: settings.randomModeEnabled
                          ? s.randomModeOn
                          : s.randomModeOff,
                      isOn: settings.randomModeEnabled,
                      onTap: () {
                        provideFeedback(context);
                        settings.randomModeEnabled =
                            !settings.randomModeEnabled;
                      },
                    ),
                    SceneHeaderButton(
                      symbol: 'arrow.up.arrow.down',
                      semanticLabel: s.sortLabel,
                      buttonKey: _sortKey,
                      onTap: () {
                        if (_sortKey.currentContext case final anchor?) {
                          showSortPanel(anchor);
                        }
                      },
                    ),
                    SceneHeaderButton(
                      symbol: 'ellipsis',
                      semanticLabel: s.menuLabel,
                      buttonKey: _moreKey,
                      onTap: () => _openMoreMenu(context),
                    ),
                  ],
                ),
                Expanded(
                  child: query.isEmpty
                      ? _FolderList(
                          bottomInset: widget.bottomInset,
                          onRefresh: _refresh,
                        )
                      : _SearchResults(
                          query: query,
                          bottomInset: widget.bottomInset,
                          onClear: () {
                            _search.clear();
                            FocusManager.instance.primaryFocus?.unfocus();
                          },
                        ),
                ),
              ],
            ),
            if (active != null && query.isEmpty)
              Positioned(
                left: 0,
                right: 0,
                // ホームインジケータの分も上げる（ミニプレーヤーの下に潜らない）。
                bottom:
                    widget.bottomInset +
                    MediaQuery.paddingOf(context).bottom +
                    10,
                child: Center(child: _JumpBar(context: active)),
              ),
            const _StartupEdgeSwipe(),
          ],
        ),
      ),
    );
  }

  void _openMoreMenu(BuildContext context) {
    final s = NotifierScope.read<LanguageSettings>(context).strings;
    final refresher = NotifierScope.read<LibraryRefresher>(context);
    showMoreMenu(
      context,
      anchorKey: _moreKey,
      items: [
        MoreMenuItem(
          symbol: 'arrow.clockwise',
          title: s.updateShowMetadataShort,
          semanticLabel: s.updateShowMetadata,
          color: const Color(0xFF30B0C7),
          isEnabled: !refresher.isRefreshing,
          onSelected: _refresh,
        ),
        MoreMenuItem(
          symbol: 'plus',
          title: s.addShow,
          color: const Color(0xFF34C759),
          onSelected: () => AddShowSheet.open(context),
        ),
        MoreMenuItem(
          symbol: 'folder.badge.plus',
          title: s.createFolder,
          color: const Color(0xFFFF9F0A),
          onSelected: () => FolderEditSheet.open(context),
        ),
        MoreMenuItem(
          symbol: 'tray.and.arrow.down',
          title: s.addEpisodeToFolderShort,
          semanticLabel: s.addEpisodeToFolder,
          color: const Color(0xFF5E5CE6),
          onSelected: () => EpisodePickerSheet.openAll(context),
        ),
        MoreMenuItem(
          symbol: 'gearshape',
          title: s.settings,
          color: const Color(0xFF8E8E93),
          // 設定はステップ12。
          onSelected: () => SettingsSheet.open(context),
        ),
        MoreMenuItem(
          symbol: 'crown',
          title: s.planManagementMenu,
          color: const Color(0xFFFF2D55),
          onSelected: () => PlanSheet.open(context),
        ),
        MoreMenuItem(
          symbol: 'questionmark.circle',
          title: s.help,
          color: AppPalette.brandBlue,
          onSelected: () => HelpSheet.open(context),
        ),
      ],
    );
  }
}

/// フォルダのカードの一覧。下へ引くと全番組を更新する。
class _FolderList extends StatelessWidget {
  const _FolderList({required this.bottomInset, required this.onRefresh});

  final double bottomInset;
  final Future<void> Function() onRefresh;

  @override
  Widget build(BuildContext context) {
    final s = NotifierScope.of<LanguageSettings>(context).strings;
    final roots = NotifierScope.of<LibraryStore>(context).rootFolders;
    return CustomScrollView(
      physics: const AlwaysScrollableScrollPhysics(
        parent: BouncingScrollPhysics(),
      ),
      slivers: [
        CupertinoSliverRefreshControl(onRefresh: onRefresh),
        if (roots.isEmpty)
          SliverFillRemaining(
            hasScrollBody: false,
            child: _EmptyLibrary(
              title: s.noFoldersYet,
              description: s.noFoldersDescription,
            ),
          )
        else
          SliverPadding(
            padding: EdgeInsets.fromLTRB(0, 18, 0, bottomInset + 80),
            sliver: SliverList.separated(
              itemCount: roots.length,
              separatorBuilder: (_, _) => const SizedBox(height: 14),
              itemBuilder: (context, i) =>
                  FolderSection(key: ValueKey(roots[i].id), folder: roots[i]),
            ),
          ),
      ],
    );
  }
}

/// 検索の結果（題・概要・番組名）。打つたびに絞り込む。長押しで入れるフォルダを選ぶ。
class _SearchResults extends StatelessWidget {
  const _SearchResults({
    required this.query,
    required this.bottomInset,
    required this.onClear,
  });

  final String query;
  final double bottomInset;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final s = NotifierScope.of<LanguageSettings>(context).strings;
    final store = NotifierScope.of<LibraryStore>(context);
    final results = store.searchEpisodes(query);
    if (results.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            spacing: 14,
            children: [
              const GradientBadge(
                symbol: 'magnifyingglass',
                color: AppPalette.brandBlue,
                size: 64,
              ),
              Text(
                s.noSearchResults,
                textAlign: TextAlign.center,
                style: AppText.headline.copyWith(color: AppPalette.primaryText),
              ),
              OsmPrimaryButton(title: s.searchClear, onTap: onClear),
            ],
          ),
        ),
      );
    }
    return ListView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: EdgeInsets.fromLTRB(16, 16, 16, bottomInset + 24),
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 8),
          child: Text(
            s.episodeCountLabel(results.length),
            style: AppText.footnote.semibold.copyWith(
              color: AppPalette.secondaryText,
            ),
          ),
        ),
        OsmSurface(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (i, e) in results.indexed) ...[
                if (i > 0)
                  Container(
                    height: 1,
                    margin: const EdgeInsets.only(left: 16),
                    color: AppPalette.separator,
                  ),
                GestureDetector(
                  key: ValueKey(e.id),
                  onLongPress: () {
                    provideFeedback(context);
                    AddToFolderSheet.open(context, [e]);
                  },
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      EpisodeRow(
                        episode: e,
                        onTap: () =>
                            NotifierScope.read<NowPlaying>(context).select(e),
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          spacing: 4,
                          children: [
                            Text(
                              store.show(e.showId)?.title ?? '',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppText.caption2.copyWith(
                                color: AppPalette.secondaryText,
                              ),
                            ),
                            EpisodeFolderBadges(episode: e),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

/// 長い一覧の「先頭へ」「再生中へ」「末尾へ」。再生中へは、今のエピソードがその一覧にあるときだけ。
class _JumpBar extends StatelessWidget {
  const _JumpBar({required this.context});

  final EpisodeJumpContext context;

  @override
  Widget build(BuildContext buildContext) {
    final s = NotifierScope.of<LanguageSettings>(buildContext).strings;
    final jump = NotifierScope.read<EpisodeJump>(buildContext);
    final current = NotifierScope.of<NowPlaying>(buildContext).episode;
    final hasCurrent =
        current != null && context.audioURLs.contains(current.audioURL);
    Widget button(String symbol, String label, String audioURL) => TapArea(
      semanticLabel: label,
      onTap: () {
        provideFeedback(buildContext);
        jump.jumpTo(audioURL);
      },
      child: SizedBox(
        width: 44,
        height: 40,
        child: Center(
          child: SfSymbol(
            symbol,
            size: 17,
            weight: SfWeight.semibold,
            color: AppPalette.accent,
          ),
        ),
      ),
    );
    return OsmSurface(
      radius: 24,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 6,
          children: [
            button('arrow.up.to.line', s.jumpToEpisodeListTop, context.topKey),
            if (hasCurrent)
              button(
                'play.circle.fill',
                s.jumpToNowPlayingEpisode,
                current.audioURL,
              ),
            button(
              'arrow.down.to.line',
              s.jumpToEpisodeListBottom,
              context.bottomKey,
            ),
          ],
        ),
      ),
    );
  }
}

class _EmptyLibrary extends StatelessWidget {
  const _EmptyLibrary({required this.title, required this.description});

  final String title;
  final String description;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        spacing: 12,
        children: [
          const GradientBadge(
            symbol: 'folder',
            color: AppPalette.brandBlue,
            size: 72,
          ),
          Text(
            title,
            style: AppText.title3.semibold.copyWith(
              color: AppPalette.primaryText,
            ),
          ),
          Text(
            description,
            textAlign: TextAlign.center,
            style: AppText.subheadline.copyWith(
              color: AppPalette.secondaryText,
            ),
          ),
        ],
      ),
    ),
  );
}

/// 左端から右へスワイプすると、スタートアップへ戻る（Swift `osmSwipeBackToStartup`）。
/// ライブラリが最前面のときだけ（シートやプッシュの下では効かない）。
class _StartupEdgeSwipe extends StatefulWidget {
  const _StartupEdgeSwipe();

  @override
  State<_StartupEdgeSwipe> createState() => _StartupEdgeSwipeState();
}

class _StartupEdgeSwipeState extends State<_StartupEdgeSwipe> {
  double _dx = 0;

  @override
  Widget build(BuildContext context) => Positioned(
    left: 0,
    top: 0,
    bottom: 0,
    width: 20,
    child: GestureDetector(
      behavior: HitTestBehavior.translucent,
      onHorizontalDragStart: (_) => _dx = 0,
      onHorizontalDragUpdate: (d) => _dx += d.delta.dx,
      onHorizontalDragEnd: (d) {
        final isFrontmost = ModalRoute.of(context)?.isCurrent ?? true;
        if (!isFrontmost) return;
        if (_dx > 60 || d.velocity.pixelsPerSecond.dx > 300) {
          NotifierScope.read<StartupLink>(context).requestStartup();
        }
      },
    ),
  );
}
