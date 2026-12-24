import 'package:cupertino_ui/cupertino_ui.dart';

import '../../data/library_store.dart';
import '../../settings/language_settings.dart';
import '../../state/notifier_scope.dart';
import '../../state/show_services.dart';
import '../../widgets/sheet.dart';
import '../../widgets/sheet_close_button.dart';
import '../../widgets/subpage.dart';
import 'add_show_sheet.dart';
import 'feed_url_batch.dart';

/// 共有から取り込む（Swift `ShareImportSheet`）。Safari などで共有された URL を選び、登録先を選んで追加する。
/// 追加したら閉じる。
class ShareImportSheet extends StatefulWidget {
  const ShareImportSheet({super.key, required this.urls, this.controller});

  final List<String> urls;
  final ScrollController? controller;

  static Future<void> open(BuildContext context, List<String> urls) =>
      pushSheet<void>(
        context,
        (_, controller) => ShareImportSheet(urls: urls, controller: controller),
      );

  @override
  State<ShareImportSheet> createState() => _ShareImportSheetState();
}

class _ShareImportSheetState extends State<ShareImportSheet> {
  late final AddShowSession _session;

  @override
  void initState() {
    super.initState();
    final store = NotifierScope.read<LibraryStore>(context);
    _session = AddShowSession(
      store: store,
      services: NotifierScope.read<ShowServices>(context),
      folderId: store.rootFolders.firstOrNull?.id,
      onToast: (_) {},
    );
  }

  @override
  void dispose() {
    _session.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = NotifierScope.of<LanguageSettings>(context).strings;
    return NotifierScope<AddShowSession>(
      notifier: _session,
      child: OsmSubpageScaffold(
        title: s.shareImportTitle,
        leading: SheetCloseButton(
          semanticLabel: s.close,
          onTap: () => Navigator.of(context).pop(),
        ),
        body: ListView(
          controller: widget.controller,
          padding: const EdgeInsets.only(top: 4, bottom: 32),
          children: [
            const TargetFolderBar(),
            AddShowCard(
              header: s.shareImportTitle,
              footer: s.shareImportFooter,
              child: FeedURLBatch(
                urls: widget.urls,
                confirmBeforeFetch: false,
                onImported: (_) => Navigator.of(context).pop(),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
