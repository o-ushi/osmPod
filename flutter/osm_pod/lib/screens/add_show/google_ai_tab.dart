import 'package:cupertino_ui/cupertino_ui.dart';

import '../../data/podcast_search.dart';
import '../../settings/language_settings.dart';
import '../../state/notifier_scope.dart';
import '../../theme/app_palette.dart';
import '../../theme/app_text.dart';
import '../../widgets/fitted_text.dart';
import '../../widgets/sf_symbol.dart';
import '../../widgets/sheet.dart';
import '../../widgets/subpage.dart';
import 'add_show_sheet.dart';
import 'feed_url_batch.dart';

/// Google AI で探す（Swift `PodcastDiscoveryAIView`）。
///
/// - Google へ送る前に、毎回、送る内容と相手を見せて確認する。取り消せば Safari を開かない。
/// - クリップボードは、画面を出しただけでは読まない。「クリップボードを読み取る」を押したときだけ読む。
/// - 読み取った URL へ接続する前にも確認する（[FeedURLBatch]）。
class GoogleAITab extends StatefulWidget {
  const GoogleAITab({super.key, required this.onPasteURL});

  /// 「RSS入力へ貼り付け」で、RSS の直接入力へ渡す。
  final ValueChanged<String> onPasteURL;

  /// Google 検索（AI モード）の URL。
  static String googleURL(String query) => Uri.https(
    'www.google.com',
    '/search',
    {'q': query, 'udm': '50'},
  ).toString();

  @override
  State<GoogleAITab> createState() => _GoogleAITabState();
}

class _GoogleAITabState extends State<GoogleAITab> {
  final _topic = TextEditingController();

  /// 最後に読み取ったクリップボードの URL（null = まだ読んでいない）。
  List<String>? _clipboardURLs;

  /// 読み取りのたびに一覧を作り直す。
  int _scan = 0;

  @override
  void dispose() {
    _topic.dispose();
    super.dispose();
  }

  Future<void> _sendToGoogle() async {
    final s = NotifierScope.read<LanguageSettings>(context).strings;
    final services = NotifierScope.read<AddShowSession>(context).services;
    final topic = _topic.text.trim();
    final send = await showCupertinoDialog<bool>(
      context: context,
      builder: (dialog) => CupertinoAlertDialog(
        title: Text(s.sendToGoogleConfirmTitle),
        content: Text(s.sendToGoogleConfirmMessage(topic: topic)),
        actions: [
          CupertinoDialogAction(
            key: const ValueKey('googleCancel'),
            onPressed: () => Navigator.of(dialog).pop(false),
            child: Text(s.cancel),
          ),
          CupertinoDialogAction(
            key: const ValueKey('googleSend'),
            isDefaultAction: true,
            onPressed: () => Navigator.of(dialog).pop(true),
            child: Text(s.sendToGoogleConfirmSend),
          ),
        ],
      ),
    );
    if (send != true) return;
    await services.openURL(
      GoogleAITab.googleURL(s.discoverWithAIQuery(topic: topic)),
    );
  }

  Future<void> _scanClipboard() async {
    final services = NotifierScope.read<AddShowSession>(context).services;
    final text = await services.readClipboard();
    if (!mounted) return;
    setState(() {
      _clipboardURLs = extractFeedURLs(text ?? '');
      _scan++;
    });
  }

  Future<void> _pasteSingle() async {
    final s = NotifierScope.read<LanguageSettings>(context).strings;
    final services = NotifierScope.read<AddShowSession>(context).services;
    final text = await services.readClipboard();
    if (!mounted) return;
    final first = extractFeedURLs(text ?? '').firstOrNull;
    if (first == null) {
      await showMessage(
        context,
        title: s.error,
        message: s.discoverNoURLsInClipboard,
      );
      return;
    }
    widget.onPasteURL(first);
  }

  @override
  Widget build(BuildContext context) {
    final s = NotifierScope.of<LanguageSettings>(context).strings;
    final urls = _clipboardURLs;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AddShowCard(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 10,
            children: [
              const SfSymbol('sparkles', size: 18, color: Color(0xFF8E5CE6)),
              Expanded(
                child: Text(
                  s.discoverWithAIWelcome,
                  style: AppText.subheadline.copyWith(
                    color: AppPalette.secondaryText,
                  ),
                ),
              ),
            ],
          ),
        ),
        AddShowCard(
          header: s.discoverWithAIQueryLabel,
          footer: s.discoverWithAIFooter,
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 12,
            children: [
              // 案内文が1行に入らなければ「例：」を外し、それでも入らなければ少し縮める。
              LayoutBuilder(
                builder: (context, constraints) {
                  final hint = fitPlaceholder(
                    context,
                    candidates: [
                      s.discoverWithAIPlaceholder,
                      withoutExamplePrefix(s.discoverWithAIPlaceholder),
                    ],
                    style: AppText.body.copyWith(
                      color: AppPalette.tertiaryText,
                    ),
                    maxWidth: constraints.maxWidth - 32,
                  );
                  return CupertinoTextField(
                    key: const ValueKey('googleTopic'),
                    controller: _topic,
                    placeholder: hint.text,
                    placeholderStyle: hint.style,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    decoration: null,
                    autocorrect: false,
                    // 案内文と入力が長いときは2行まで折り返す（切らない）。
                    minLines: 1,
                    maxLines: 2,
                    textInputAction: TextInputAction.done,
                    style: AppText.body.copyWith(color: AppPalette.primaryText),
                  );
                },
              ),
              OsmPrimaryButton(
                key: const ValueKey('googleButton'),
                title: s.discoverWithAIButton,
                symbol: 'safari',
                onTap: _sendToGoogle,
              ),
            ],
          ),
        ),
        AddShowCard(
          header: s.discoverBatchImportTitle,
          footer: s.discoverBatchImportFooter,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 10,
            children: [
              OsmPrimaryButton(
                key: const ValueKey('scanClipboard'),
                title: s.discoverScanClipboard,
                symbol: 'doc.on.clipboard',
                isProminent: false,
                onTap: _scanClipboard,
              ),
              if (urls != null && urls.isEmpty)
                Text(
                  s.discoverNoURLsInClipboard,
                  style: AppText.subheadline.copyWith(
                    color: AppPalette.secondaryText,
                  ),
                )
              else if (urls != null)
                FeedURLBatch(
                  key: ValueKey('batch-$_scan'),
                  urls: urls,
                  confirmBeforeFetch: true,
                  onImported: (_) => setState(() => _clipboardURLs = null),
                ),
            ],
          ),
        ),
        AddShowCard(
          footer: s.pasteToRSSInputFooter,
          child: OsmPrimaryButton(
            title: s.pasteToRSSInput,
            symbol: 'arrow.down.doc',
            isProminent: false,
            onTap: _pasteSingle,
          ),
        ),
      ],
    );
  }
}
