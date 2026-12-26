import 'package:cupertino_ui/cupertino_ui.dart';

import '../../settings/language_settings.dart';
import '../../state/notifier_scope.dart';
import '../../theme/app_palette.dart';
import '../../theme/app_text.dart';
import '../../widgets/keyboard.dart';
import '../../widgets/subpage.dart';
import 'add_show_sheet.dart';

/// RSS を直接入力（Swift `AddShowView` の directRSS）。題と画像は任意で、空ならフィードのものを使う。
/// 追加したら欄を空にして、続けて入力できる。
class RssTab extends StatefulWidget {
  const RssTab({super.key, required this.feedURL});

  /// Google AI の「RSS入力へ貼り付け」からも書き込むので、外で持つ。
  final TextEditingController feedURL;

  @override
  State<RssTab> createState() => _RssTabState();
}

class _RssTabState extends State<RssTab> {
  final _title = TextEditingController();
  final _artwork = TextEditingController();

  @override
  void initState() {
    super.initState();
    widget.feedURL.addListener(_changed);
  }

  @override
  void dispose() {
    widget.feedURL.removeListener(_changed);
    _title.dispose();
    _artwork.dispose();
    super.dispose();
  }

  void _changed() => setState(() {});

  Future<void> _register() async {
    // キーボードを閉じて、下の「追加しました」が隠れないようにする。
    dismissKeyboard();
    final session = NotifierScope.read<AddShowSession>(context);
    final url = widget.feedURL.text.trim();
    final show = await session.register(
      context,
      busyKey: 'rss:$url',
      action: (folderId, isPaid, strings) =>
          session.registration.registerFeedURL(
            url,
            titleOverride: _title.text,
            artworkOverride: _artwork.text,
            folderId: folderId,
            isPaid: isPaid,
            strings: strings,
          ),
    );
    if (show != null && mounted) {
      widget.feedURL.clear();
      _title.clear();
      _artwork.clear();
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = NotifierScope.of<LanguageSettings>(context).strings;
    final session = NotifierScope.of<AddShowSession>(context);
    final url = widget.feedURL.text.trim();
    final busy = session.isBusy('rss:$url');
    Widget field(
      TextEditingController c,
      String placeholder, {
      Key? key,
      bool isURL = false,
    }) => Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: CupertinoTextField(
        key: key,
        controller: c,
        enabled: !busy,
        placeholder: placeholder,
        padding: const EdgeInsets.symmetric(vertical: 14),
        decoration: null,
        keyboardType: isURL ? TextInputType.url : TextInputType.text,
        autocorrect: !isURL,
        style: AppText.body.copyWith(color: AppPalette.primaryText),
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        OsmSettingsSection(
          header: s.rssFeed,
          footer: s.addShowMethodDirectRSSFooter,
          rows: [
            field(
              widget.feedURL,
              'https://example.com/feed.xml',
              key: const ValueKey('rssURL'),
              isURL: true,
            ),
          ],
        ),
        OsmSettingsSection(
          header: s.showInfoOptional,
          footer: s.showInfoFooter,
          rows: [
            field(_title, s.titlePlaceholder),
            field(_artwork, s.artworkURLPlaceholder, isURL: true),
          ],
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 22),
          child: busy
              ? const Padding(
                  padding: EdgeInsets.symmetric(vertical: 16),
                  child: Spinner(radius: 12),
                )
              : OsmPrimaryButton(
                  key: const ValueKey('rssAdd'),
                  title: s.addShow,
                  symbol: 'plus',
                  onTap: url.isEmpty ? null : _register,
                ),
        ),
      ],
    );
  }
}
