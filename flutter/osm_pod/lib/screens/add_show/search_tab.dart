import 'package:cupertino_ui/cupertino_ui.dart';

import '../../data/podcast_search.dart';
import '../../settings/app_settings.dart';
import '../../settings/language_settings.dart';
import '../../state/notifier_scope.dart';
import '../../theme/app_palette.dart';
import '../../theme/app_text.dart';
import '../../widgets/artwork.dart';
import '../../widgets/feedback.dart';
import '../../widgets/keyboard.dart';
import '../../widgets/osm_surface.dart';
import '../../widgets/sf_symbol.dart';
import '../../widgets/sheet.dart';
import '../../widgets/sheet_close_button.dart';
import '../../widgets/subpage.dart';
import '../../widgets/tap_area.dart';
import '../privacy_screen.dart';
import 'add_show_sheet.dart';
import 'show_preview_sheet.dart';
import '../../widgets/fitted_text.dart';

/// アプリ内で探す（Swift `PodcastSearchView`）。今日の1本、ムード、検索語。
/// 国は表示言語の `itunesCountryCode`。検索の同意が無いときは、何も送らずに案内だけ出す。
class SearchTab extends StatefulWidget {
  const SearchTab({super.key});

  @override
  State<SearchTab> createState() => _SearchTabState();
}

class _SearchTabState extends State<SearchTab> {
  final _query = TextEditingController();
  List<PodcastSearchResult> _results = const [];
  bool _searching = false;
  bool _searched = false;
  DiscoveryMood? _mood;

  PodcastSearchResult? _todayPick;
  List<PodcastSearchResult> _pool = const [];
  bool _loadingPick = false;
  bool _pickRequested = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // 同意があるときだけ、最初の1回に今日の1本を読む（同意したあとに開いた場合も）。
    final consent = NotifierScope.of<SearchConsent>(context);
    if (consent.isGranted && !_pickRequested) {
      _pickRequested = true;
      _loadTodayPick();
    }
  }

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  String get _country =>
      NotifierScope.read<LanguageSettings>(context).language.itunesCountryCode;

  Future<void> _loadTodayPick() async {
    final session = NotifierScope.read<AddShowSession>(context);
    setState(() => _loadingPick = true);
    try {
      final pool = await session.services.directory.topPodcasts(
        country: _country,
      );
      if (!mounted) return;
      _pool = pool;
      _todayPick = pickTodayPick(pool, session.knownFeedURLs);
    } on Object {
      _todayPick = null;
    } finally {
      if (mounted) setState(() => _loadingPick = false);
    }
  }

  void _shufflePick() {
    if (_pool.isEmpty) {
      _loadTodayPick();
      return;
    }
    final session = NotifierScope.read<AddShowSession>(context);
    setState(() => _todayPick = pickTodayPick(_pool, session.knownFeedURLs));
  }

  Future<void> _searchText() async {
    final term = _query.text.trim();
    if (term.isEmpty) return;
    setState(() => _mood = null);
    await _perform(term);
  }

  Future<void> _searchMood(DiscoveryMood mood) async {
    final language = NotifierScope.read<LanguageSettings>(context);
    provideFeedback(context);
    setState(() {
      _mood = mood;
      _query.text = mood.label(language.strings);
    });
    await _perform(mood.searchTerm(language.language));
  }

  Future<void> _perform(String term) async {
    dismissKeyboard();
    final session = NotifierScope.read<AddShowSession>(context);
    final s = NotifierScope.read<LanguageSettings>(context).strings;
    setState(() {
      _searching = true;
      _results = const [];
    });
    try {
      final results = await session.services.directory.search(
        term,
        country: _country,
      );
      if (mounted) setState(() => _results = results);
    } on Object catch (error) {
      if (mounted) {
        await showMessage(
          context,
          title: s.error,
          message: describeAddShowError(error, s),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _searching = false;
          _searched = true;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = NotifierScope.of<LanguageSettings>(context).strings;
    final consent = NotifierScope.of<SearchConsent>(context);
    if (!consent.isGranted) return const _ConsentNeeded();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AddShowCard(
          header: s.discoverTodayPick,
          headerSymbol: 'sparkle',
          footer: s.discoverShowsFooter,
          child: _loadingPick
              ? const Padding(
                  padding: EdgeInsets.symmetric(vertical: 18),
                  child: Spinner(),
                )
              : _todayPick == null
              ? Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Text(
                    s.noSearchResults,
                    style: AppText.subheadline.copyWith(
                      color: AppPalette.secondaryText,
                    ),
                  ),
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 12,
                  children: [
                    PodcastResultRow(
                      result: _todayPick!,
                      onTap: () => ShowPreviewSheet.open(context, _todayPick!),
                    ),
                    Row(
                      spacing: 10,
                      children: [
                        Expanded(
                          child: _SoftButton(
                            symbol: 'play.circle',
                            title: s.discoverPreviewShow,
                            onTap: _todayPick!.feedUrl == null
                                ? null
                                : () => ShowPreviewSheet.open(
                                    context,
                                    _todayPick!,
                                  ),
                          ),
                        ),
                        Expanded(
                          child: _SoftButton(
                            symbol: 'shuffle',
                            title: s.discoverAnotherPick,
                            onTap: _shufflePick,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(22, 0, 22, 10),
          child: Text(
            s.discoverMoodsSection,
            style: AppText.headline.copyWith(color: AppPalette.primaryText),
          ),
        ),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 22),
          child: Row(
            spacing: 8,
            children: [
              for (final mood in DiscoveryMood.values)
                FolderChip(
                  key: ValueKey('mood-${mood.name}'),
                  label: mood.label(s),
                  symbol: mood.symbol,
                  color: const Color(0xFF5E5CE6),
                  isSelected: _mood == mood,
                  onTap: _searching ? null : () => _searchMood(mood),
                ),
            ],
          ),
        ),
        AddShowCard(
          footer: s.discoverSearchFooter,
          padding: const EdgeInsets.fromLTRB(14, 4, 8, 4),
          child: Row(
            children: [
              const SfSymbol(
                'magnifyingglass',
                size: 16,
                color: AppPalette.secondaryText,
              ),
              Expanded(
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final hint = fitPlaceholder(
                      context,
                      candidates: [s.discoverSearchPlaceholder, s.search],
                      style: AppText.body.copyWith(
                        color: AppPalette.tertiaryText,
                      ),
                      maxWidth: constraints.maxWidth - 16,
                    );
                    return CupertinoTextField(
                      key: const ValueKey('searchField'),
                      controller: _query,
                      enabled: !_searching,
                      placeholder: hint.text,
                      placeholderStyle: hint.style,
                      padding: const EdgeInsets.fromLTRB(8, 14, 8, 14),
                      decoration: null,
                      style: AppText.body.copyWith(
                        color: AppPalette.primaryText,
                      ),
                      textInputAction: TextInputAction.search,
                      onSubmitted: (_) => _searchText(),
                      onChanged: (_) => setState(() {}),
                    );
                  },
                ),
              ),
              if (_searching)
                const Padding(padding: EdgeInsets.all(10), child: Spinner())
              else
                CupertinoButton(
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  minimumSize: const Size(44, 44),
                  onPressed: _query.text.trim().isEmpty ? null : _searchText,
                  child: Text(
                    s.search,
                    style: AppText.headline.copyWith(
                      color: _query.text.trim().isEmpty
                          ? AppPalette.tertiaryText
                          : AppPalette.accent,
                    ),
                  ),
                ),
            ],
          ),
        ),
        if (_results.isNotEmpty)
          AddShowCard(
            header: s.searchResultsCount(_results.length),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            child: Column(
              children: [
                for (final (i, result) in _results.indexed) ...[
                  if (i > 0)
                    Container(
                      height: 1,
                      margin: const EdgeInsets.only(left: 72),
                      color: AppPalette.separator,
                    ),
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: PodcastResultRow(
                      key: ValueKey('result-${result.id}-${result.feedUrl}'),
                      result: result,
                      showsQuickAdd: true,
                      onTap: result.feedUrl == null
                          ? null
                          : () => ShowPreviewSheet.open(context, result),
                    ),
                  ),
                ],
              ],
            ),
          )
        else if (_searched && !_searching)
          Padding(
            padding: const EdgeInsets.fromLTRB(22, 0, 22, 22),
            child: Text(
              s.noSearchResults,
              textAlign: TextAlign.center,
              style: AppText.subheadline.copyWith(
                color: AppPalette.secondaryText,
              ),
            ),
          ),
      ],
    );
  }
}

/// 検索結果の1行（Swift `PodcastResultRow`）。[showsQuickAdd] なら右に ＋（押すとプレビューなしで追加）。
class PodcastResultRow extends StatelessWidget {
  const PodcastResultRow({
    super.key,
    required this.result,
    required this.onTap,
    this.showsQuickAdd = false,
  });

  final PodcastSearchResult result;
  final VoidCallback? onTap;
  final bool showsQuickAdd;

  @override
  Widget build(BuildContext context) {
    final s = NotifierScope.of<LanguageSettings>(context).strings;
    final session = NotifierScope.of<AddShowSession>(context);
    final registered = session.isRegistered(result.feedUrl);
    final name = result.collectionName ?? s.searchPodcast;
    return Row(
      children: [
        Expanded(
          child: TapArea(
            onTap: onTap,
            child: Row(
              spacing: 12,
              children: [
                ArtworkImage(
                  url: result.artworkUrl600,
                  placeholderSymbol: 'dot.radiowaves.left.and.right',
                  size: 60,
                  cornerRadius: 12,
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 3,
                    children: [
                      Text(
                        name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: AppText.headline.copyWith(
                          color: AppPalette.primaryText,
                        ),
                      ),
                      if ((result.artistName ?? '').isNotEmpty)
                        Text(
                          result.artistName!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppText.subheadline.copyWith(
                            color: AppPalette.secondaryText,
                          ),
                        ),
                      if (registered)
                        _Tag(
                          text: s.discoverAlreadyRegistered,
                          color: AppPalette.success,
                        )
                      else if (result.feedUrl == null)
                        _Tag(text: s.invalidURLError, color: AppPalette.danger),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        if (showsQuickAdd && result.feedUrl != null)
          _QuickAddButton(result: result, isRegistered: registered, name: name)
        else if (!registered && result.feedUrl != null)
          const SfSymbol(
            'chevron.right',
            size: 13,
            weight: SfWeight.semibold,
            color: AppPalette.tertiaryText,
          ),
      ],
    );
  }
}

class _QuickAddButton extends StatelessWidget {
  const _QuickAddButton({
    required this.result,
    required this.isRegistered,
    required this.name,
  });

  final PodcastSearchResult result;
  final bool isRegistered;
  final String name;

  @override
  Widget build(BuildContext context) {
    final s = NotifierScope.of<LanguageSettings>(context).strings;
    final session = NotifierScope.of<AddShowSession>(context);
    final busy = session.isBusy(result.feedUrl!);
    if (busy) {
      return const SizedBox(width: 44, height: 44, child: Spinner());
    }
    if (isRegistered) {
      return const SizedBox(
        width: 44,
        height: 44,
        child: Center(
          child: SfSymbol(
            'checkmark.circle.fill',
            size: 24,
            color: AppPalette.success,
          ),
        ),
      );
    }
    return TapArea(
      semanticLabel: s.addShowQuickAdd(name),
      onTap: () => session.register(
        context,
        busyKey: result.feedUrl!,
        action: (folderId, isPaid, strings) =>
            session.registration.registerSearchResult(
              result,
              folderId: folderId,
              isPaid: isPaid,
              strings: strings,
            ),
      ),
      child: SizedBox(
        width: 44,
        height: 44,
        child: Center(
          child: Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: shadedGradient(AppPalette.accent),
            ),
            alignment: Alignment.center,
            child: const SfSymbol(
              'plus',
              size: 14,
              weight: SfWeight.bold,
              color: AppPalette.onAccent,
            ),
          ),
        ),
      ),
    );
  }
}

class _Tag extends StatelessWidget {
  const _Tag({required this.text, required this.color});

  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) => Text(
    text,
    maxLines: 2,
    style: AppText.caption.semibold.copyWith(color: color),
  );
}

/// 白い面に青い文字の、小さめのボタン。
class _SoftButton extends StatelessWidget {
  const _SoftButton({
    required this.symbol,
    required this.title,
    required this.onTap,
  });

  final String symbol;
  final String title;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final color = onTap == null ? AppPalette.tertiaryText : AppPalette.accent;
    return TapArea(
      onTap: onTap,
      child: Container(
        height: 42,
        decoration: ShapeDecoration(
          color: AppPalette.selectedSurface,
          shape: RoundedSuperellipseBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          spacing: 6,
          children: [
            SfSymbol(symbol, size: 15, weight: SfWeight.semibold, color: color),
            Flexible(
              child: Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppText.subheadline.semibold.copyWith(color: color),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 検索の同意が無いとき。何も送らずに、送る中身を説明して、その場で同意を聞く
/// （起動時には聞かない。Flutter 版だけ）。詳しい説明はプライバシーの画面へ。
class _ConsentNeeded extends StatelessWidget {
  const _ConsentNeeded();

  @override
  Widget build(BuildContext context) {
    final s = NotifierScope.of<LanguageSettings>(context).strings;
    final consent = NotifierScope.of<SearchConsent>(context);
    return AddShowCard(
      header: s.privacy.consentSectionHeader,
      headerSymbol: 'hand.raised',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 14,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 10,
            children: [
              const SfSymbol(
                'magnifyingglass',
                size: 20,
                color: AppPalette.warning,
              ),
              Expanded(
                child: Text(
                  s.privacy.consentFooter,
                  style: AppText.subheadline.copyWith(
                    color: AppPalette.primaryText,
                  ),
                ),
              ),
            ],
          ),
          OsmPrimaryButton(
            title: s.privacy.consentAgreeButton,
            symbol: 'checkmark',
            onTap: () {
              provideFeedback(context);
              consent.grant();
            },
          ),
          OsmPrimaryButton(
            title: s.openPrivacySettings,
            symbol: 'hand.raised',
            isProminent: false,
            onTap: () => pushSheet<void>(
              context,
              (sheet, _) => PrivacyScreen(
                leading: SheetCloseButton(
                  semanticLabel: s.close,
                  onTap: () => Navigator.of(sheet).pop(),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
