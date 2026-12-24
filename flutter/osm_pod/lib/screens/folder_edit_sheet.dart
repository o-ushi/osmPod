import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoTextField;
import 'package:flutter/services.dart' show TextInputAction;
import 'package:flutter/widgets.dart';

import '../data/library_actions.dart';
import '../data/library_store.dart';
import '../data/models.dart';
import '../data/plan_limits.dart';
import '../settings/language_settings.dart';
import '../settings/plan_store.dart';
import '../state/notifier_scope.dart';
import '../theme/app_palette.dart';
import '../theme/app_text.dart';
import '../widgets/feedback.dart';
import '../widgets/osm_surface.dart';
import '../widgets/sheet.dart';
import '../widgets/sheet_close_button.dart';
import '../widgets/sf_symbol.dart';
import '../widgets/subpage.dart';
import '../widgets/tap_area.dart';

/// フォルダの作成・編集（Swift `FolderEditView`）。[folder] があれば編集、[parent] があれば子フォルダの作成。
/// FREE でフォルダの総数（既定の3件も入る）が上限なら、作らずに案内を出す。
class FolderEditSheet extends StatefulWidget {
  const FolderEditSheet({super.key, this.folder, this.parent, this.controller});

  final Folder? folder;
  final Folder? parent;
  final ScrollController? controller;

  /// 作ったフォルダ（編集・取り消しなら null）を返す。
  static Future<Folder?> open(
    BuildContext context, {
    Folder? folder,
    Folder? parent,
  }) => pushSheet<Folder>(
    context,
    (_, controller) =>
        FolderEditSheet(folder: folder, parent: parent, controller: controller),
  );

  /// 選べる記号（Swift と同じ16個）。
  static const icons = [
    'folder', 'heart', 'star', 'bookmark', //
    'clock', 'tray', 'archivebox', 'tag',
    'book.closed', 'lightbulb', 'headphones', 'music.note',
    'mic', 'waveform', 'list.bullet', 'checkmark.circle',
  ];

  @override
  State<FolderEditSheet> createState() => _FolderEditSheetState();
}

class _FolderEditSheetState extends State<FolderEditSheet> {
  late final _name = TextEditingController(text: widget.folder?.name ?? '');
  late String _icon = widget.folder?.iconName ?? 'folder';
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _name.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  bool get _canSave => _name.text.trim().isNotEmpty && !_saving;

  Future<void> _save() async {
    if (!_canSave) return;
    final s = NotifierScope.read<LanguageSettings>(context).strings;
    final store = NotifierScope.read<LibraryStore>(context);
    final name = _name.text.trim();
    provideFeedback(context);
    if (widget.folder case final folder?) {
      folder
        ..name = name
        ..iconName = _icon;
      await store.saveFolder(folder);
      if (mounted) Navigator.of(context).pop();
      return;
    }
    setState(() => _saving = true);
    try {
      final parent = widget.parent;
      final created = await store.createFolder(
        name: name,
        iconName: _icon,
        parentId: parent?.id,
        sortOrder: parent == null ? null : store.children(parent.id).length,
        isPaid: NotifierScope.read<PlanStore>(context).isPaid,
      );
      if (mounted) Navigator.of(context).pop(created);
    } on PlanLimitExceeded {
      if (!mounted) return;
      setState(() => _saving = false);
      await showMessage(
        context,
        title: s.error,
        message: s.folderCreationLimitReached,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = NotifierScope.of<LanguageSettings>(context).strings;
    final store = NotifierScope.of<LibraryStore>(context);
    final isEdit = widget.folder != null;
    final parent = widget.parent;
    final title = isEdit
        ? s.editFolder
        : parent != null
        ? s.createSubfolder
        : s.createFolder;
    return OsmSubpageScaffold(
      title: title,
      leading: SheetCloseButton(
        semanticLabel: s.close,
        onTap: () => Navigator.of(context).pop(),
      ),
      trailing: SheetActionButton(
        symbol: isEdit ? 'checkmark' : 'plus',
        semanticLabel: title,
        onTap: _canSave ? _save : null,
      ),
      body: ListView(
        controller: widget.controller,
        padding: const EdgeInsets.only(top: 8, bottom: 32),
        children: [
          OsmSettingsSection(
            header: s.folderName,
            rows: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: CupertinoTextField(
                  controller: _name,
                  autofocus: !isEdit,
                  placeholder: s.folderName,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  decoration: null,
                  style: AppText.body.copyWith(color: AppPalette.primaryText),
                  textInputAction: TextInputAction.done,
                  onSubmitted: (_) => _save(),
                ),
              ),
            ],
          ),
          if (parent != null && !isEdit)
            OsmSettingsSection(
              header: s.parentFolder,
              rows: [
                OsmSettingsRow(
                  title: store.displayPath(parent),
                  symbol: parent.iconName,
                  symbolColor: AppPalette.folderTint(parent.iconName),
                ),
              ],
            ),
          OsmSettingsSection(
            header: s.icon,
            rows: [
              Padding(
                padding: const EdgeInsets.all(12),
                child: GridView.count(
                  crossAxisCount: 4,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  mainAxisSpacing: 8,
                  crossAxisSpacing: 8,
                  childAspectRatio: 1.3,
                  children: [
                    for (final icon in FolderEditSheet.icons)
                      _IconCell(
                        icon: icon,
                        isSelected: icon == _icon,
                        onTap: () => setState(() => _icon = icon),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _IconCell extends StatelessWidget {
  const _IconCell({
    required this.icon,
    required this.isSelected,
    required this.onTap,
  });

  final String icon;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tint = AppPalette.folderTint(icon);
    return TapArea(
      onTap: onTap,
      semanticLabel: icon,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        alignment: Alignment.center,
        decoration: ShapeDecoration(
          color: isSelected ? tint.withValues(alpha: 0.12) : null,
          shape: RoundedSuperellipseBorder(
            borderRadius: BorderRadius.circular(12),
            side: isSelected
                ? BorderSide(color: tint, width: 1.5)
                : BorderSide.none,
          ),
        ),
        child: isSelected
            ? GradientBadge(symbol: icon, color: tint, size: 36)
            : SfSymbol(icon, size: 22, color: AppPalette.secondaryText),
      ),
    );
  }
}
