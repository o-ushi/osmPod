import 'package:cupertino_ui/cupertino_ui.dart';

import '../../data/local_files.dart';
import '../../data/models.dart';
import '../../settings/language_settings.dart';
import '../../settings/plan_store.dart';
import '../../state/notifier_scope.dart';
import '../../theme/app_palette.dart';
import '../../theme/app_text.dart';
import '../../widgets/feedback.dart';
import '../../widgets/sheet.dart';
import '../../widgets/subpage.dart';
import 'add_show_sheet.dart';

/// ファイルを読み込む（Swift `AddShowView.localFilesSection`）。
///
/// - 「フォルダを番組として登録」: コピーせず、ブックマークで元の場所から鳴らす（正の経路）。
/// - 「ファイルを個別に選択」: アプリ内へコピーして「ローカルファイル」番組に入れる（Swift `importFiles`。
///   画面から到達することをステップ1で確かめたので移植した）。
class LocalFilesTab extends StatefulWidget {
  const LocalFilesTab({super.key});

  @override
  State<LocalFilesTab> createState() => _LocalFilesTabState();
}

class _LocalFilesTabState extends State<LocalFilesTab> {
  bool _working = false;
  String? _result;

  Future<void> _pick({required bool copy}) async {
    final s = NotifierScope.read<LanguageSettings>(context).strings;
    final session = NotifierScope.read<AddShowSession>(context);
    final isPaid = NotifierScope.read<PlanStore>(context).isPaid;
    final access = session.services.files;
    setState(() => _result = null);
    final PickedAudio? picked;
    try {
      picked = await access.pick(copy: copy);
    } on Object catch (error) {
      if (mounted) {
        await showMessage(context, title: s.error, message: '$error');
      }
      return;
    }
    if (picked == null || !mounted) return;
    setState(() => _working = true);
    ({int imported, int failed, Show? show})? r;
    Object? failure;
    try {
      r = await LocalFileRegistration(session.store).register(
        picked,
        folderId: session.folderId,
        isPaid: isPaid,
        strings: s,
        access: access,
      );
    } on Object catch (error) {
      failure = error;
    }
    if (!mounted) return;
    setState(() => _working = false);
    if (r == null || r.imported == 0) {
      await showMessage(
        context,
        title: s.error,
        message: failure == null
            ? s.localFilesNoAudioFound
            : describeAddShowError(failure, s),
      );
      return;
    }
    provideFeedback(context);
    setState(
      () => _result = s.localFilesImportedCount(r!.imported, failed: r.failed),
    );
    if (r.show case final show?) {
      session.toast(s.addShowAdded(show.title, session.folder?.name));
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = NotifierScope.of<LanguageSettings>(context).strings;
    return AddShowCard(
      footer: s.localFilesFooter,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 10,
        children: [
          OsmPrimaryButton(
            key: const ValueKey('registerFolder'),
            title: s.localFilesFolderButton,
            symbol: 'folder',
            onTap: _working ? null : () => _pick(copy: false),
          ),
          OsmPrimaryButton(
            key: const ValueKey('copyFiles'),
            title: s.localFilesPickerButton,
            symbol: 'music.note.list',
            isProminent: false,
            onTap: _working ? null : () => _pick(copy: true),
          ),
          if (_working) const Spinner(),
          if (_result case final message?)
            Text(
              message,
              textAlign: TextAlign.center,
              style: AppText.footnote.copyWith(color: AppPalette.secondaryText),
            ),
        ],
      ),
    );
  }
}
