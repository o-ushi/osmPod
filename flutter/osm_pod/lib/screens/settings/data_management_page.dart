import 'dart:io';

import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoActivityIndicator;
import 'package:flutter/widgets.dart';

import '../../data/cloud_sync.dart';
import '../../data/factory_reset.dart';
import '../../data/library_export.dart';
import '../../data/library_store.dart';
import '../../data/library_transfer.dart';
import '../../data/models.dart';
import '../../data/plan_limits.dart';
import '../../playback/now_playing.dart';
import '../../settings/app_settings.dart';
import '../../settings/language_settings.dart';
import '../../settings/plan_store.dart';
import '../../state/notifier_scope.dart';
import '../../state/platform_services.dart';
import '../../state/show_services.dart';
import '../../theme/app_palette.dart';
import '../../theme/app_text.dart';
import '../../widgets/artwork.dart';
import '../../widgets/sf_symbol.dart';
import '../../widgets/settings_parts.dart';
import '../../widgets/sheet.dart';
import '../../widgets/subpage.dart';
import 'show_management_page.dart';

/// データ管理のまとまり（Swift `DataManagementGroupView`）。iCloud 同期とデータ管理の入口。
class DataManagementGroupPage extends StatelessWidget {
  const DataManagementGroupPage({super.key});

  @override
  Widget build(BuildContext context) {
    final s = NotifierScope.of<LanguageSettings>(context).strings;
    return SheetPage(
      title: s.dataManagementGroup,
      children: [
        OsmSettingsSection(
          footer: s.cloudSyncSectionFooter,
          rows: [
            OsmSettingsRow(
              title: s.cloudSync,
              symbol: 'arrow.triangle.2.circlepath.icloud',
              symbolColor: const Color(0xFF32ADE6),
              opensPage: true,
              onTap: () => pushSheetPage(context, const CloudSyncPage()),
            ),
          ],
        ),
        OsmSettingsSection(
          footer: s.dataManagementFooter,
          rows: [
            OsmSettingsRow(
              title: s.dataManagement,
              symbol: 'externaldrive',
              symbolColor: const Color(0xFF8E8E93),
              opensPage: true,
              onTap: () => pushSheetPage(context, const DataManagementPage()),
            ),
          ],
        ),
      ],
    );
  }
}

/// iCloud 同期（Swift `CloudSyncSettingsView`）。切り替え（既定はオフ）、最終同期、今すぐ同期。
class CloudSyncPage extends StatefulWidget {
  const CloudSyncPage({super.key});

  @override
  State<CloudSyncPage> createState() => _CloudSyncPageState();
}

class _CloudSyncPageState extends State<CloudSyncPage> {
  var _isSyncing = false;

  @override
  void initState() {
    super.initState();
    final sync = NotifierScope.read<CloudSync>(context);
    if (sync.isEnabled) sync.checkAvailability();
  }

  Future<void> _syncNow(CloudSync sync) async {
    setState(() => _isSyncing = true);
    await sync.manualSync();
    if (mounted) setState(() => _isSyncing = false);
  }

  @override
  Widget build(BuildContext context) {
    final sync = NotifierScope.of<CloudSync>(context);
    final s = NotifierScope.of<LanguageSettings>(context).strings;
    final working = _isSyncing || sync.isWorking;
    final last = sync.lastSyncDate;
    return SheetPage(
      title: s.cloudSync,
      children: [
        OsmSettingsSection(
          footer: s.cloudSyncEnableFooter,
          rows: [
            SwitchRow(
              title: s.cloudSyncEnable,
              symbol: 'icloud',
              symbolColor: const Color(0xFF32ADE6),
              value: sync.isEnabled,
              onChanged: (v) => sync.isEnabled = v,
            ),
          ],
        ),
        if (sync.isEnabled)
          OsmSettingsSection(
            header: 'iCloud',
            footer: s.cloudSyncFooter,
            rows: [
              if (sync.isAvailable == false)
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: OsmSettingsSection.rowInset,
                    vertical: 14,
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 10,
                    children: [
                      const SfSymbol(
                        'exclamationmark.icloud.fill',
                        size: 20,
                        color: Color(0xFFFF9500),
                      ),
                      Expanded(
                        child: Text(
                          s.cloudSyncUnavailable,
                          style: AppText.footnote.copyWith(
                            color: AppPalette.primaryText,
                          ),
                        ),
                      ),
                    ],
                  ),
                )
              else ...[
                OsmSettingsRow(
                  title: last == null
                      ? s.cloudSyncNeverSynced
                      : s.cloudSyncLastSync,
                  symbol: 'clock.arrow.circlepath',
                  symbolColor: AppPalette.secondaryText,
                  trailing: last == null
                      ? null
                      : Text(
                          s.cloudSyncDate(last),
                          style: AppText.footnote.copyWith(
                            color: AppPalette.secondaryText,
                          ),
                        ),
                ),
                OsmSettingsRow(
                  title: s.cloudSyncNow,
                  symbol: 'arrow.triangle.2.circlepath',
                  symbolColor: const Color(0xFF32ADE6),
                  titleColor: working ? AppPalette.secondaryText : null,
                  trailing: working ? const CupertinoActivityIndicator() : null,
                  onTap: working ? null : () => _syncNow(sync),
                ),
              ],
              if (sync.status == CloudSyncStatus.error &&
                  sync.errorMessage != null)
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: OsmSettingsSection.rowInset,
                    vertical: 12,
                  ),
                  child: Text(
                    sync.errorMessage!,
                    style: AppText.footnote.copyWith(color: AppPalette.danger),
                  ),
                ),
            ],
          ),
      ],
    );
  }
}

/// データ管理（Swift `DataManagementView`）。選んだフォルダ・番組の書き出し、JSON の取り込み、
/// 選んだフォルダの削除、購入時の状態へ戻す。
class DataManagementPage extends StatefulWidget {
  const DataManagementPage({super.key});

  @override
  State<DataManagementPage> createState() => _DataManagementPageState();
}

class _DataManagementPageState extends State<DataManagementPage> {
  final _folders = <int>{};
  final _shows = <int>{};
  var _isImporting = false;
  var _isResetting = false;
  var _deleteCloudDataOnReset = false;
  String? _error;
  String? _notice;

  LibraryStore get _store => NotifierScope.read<LibraryStore>(context);

  Future<void> _export() async {
    final language = NotifierScope.read<LanguageSettings>(context);
    final settings = NotifierScope.read<AppSettings>(context);
    final platform = NotifierScope.read<PlatformServices>(context);
    setState(() => _error = null);
    try {
      final now = DateTime.now();
      final export = LibraryTransfer.buildExport(
        store: _store,
        settings: settings,
        language: language.language,
        selectedFolderIds: _folders,
        selectedShowIds: _shows,
        now: now,
      );
      final file = File(
        '${await platform.temporaryDirectory()}/${ExportDate.fileName(now)}',
      );
      await file.writeAsString(export.encode());
      await platform.shareFile(file.path);
    } on Object catch (e) {
      if (mounted) setState(() => _error = '$e');
    }
  }

  Future<void> _import() async {
    final language = NotifierScope.read<LanguageSettings>(context);
    final settings = NotifierScope.read<AppSettings>(context);
    final plan = NotifierScope.read<PlanStore>(context);
    final platform = NotifierScope.read<PlatformServices>(context);
    final fetcher = NotifierScope.read<ShowServices>(context).fetcher;
    final s = language.strings;
    setState(() => _error = _notice = null);
    final String? text;
    try {
      text = await platform.pickJSON();
    } on Object catch (e) {
      if (mounted) setState(() => _error = '$e');
      return;
    }
    if (text == null || !mounted) return;
    setState(() => _isImporting = true);
    try {
      final r = await LibraryTransfer.importLibrary(
        payload: LibraryExport.decode(text),
        store: _store,
        settings: settings,
        languageSettings: language,
        fetcher: fetcher,
        isPaid: plan.isPaid,
      );
      _notice = s.libraryImportDone(r.createdFolders, r.createdShows);
    } on LibraryImportFeedException catch (e) {
      _error = e.message(s);
    } on PlanLimitExceeded catch (e) {
      _error = switch (e.kind) {
        PlanLimitKind.showRegistration => s.showRegistrationLimitReached,
        PlanLimitKind.folderCreation => s.folderCreationLimitReached,
      };
    } on FormatException {
      _error = s.libraryImportInvalidFile;
    } on Object catch (e) {
      _error = '$e';
    } finally {
      if (mounted) setState(() => _isImporting = false);
    }
  }

  Future<void> _deleteFolders() async {
    final s = NotifierScope.read<LanguageSettings>(context).strings;
    final settings = NotifierScope.read<AppSettings>(context);
    final ok = await confirmAction(
      context,
      title: s.confirmDelete,
      message: [
        s.deleteFolderConfirm(_folders.length),
        if (settings.cloudSyncEnabled) s.iCloudSyncDeletionRiskNote,
      ].join('\n'),
      actionLabel: s.delete,
      isDestructive: true,
    );
    if (!ok || !mounted) return;
    // 親を消すと子も消えるので、まだ残っているものだけを消す。
    for (final id in _folders.toList()) {
      if (_store.folder(id) != null) await _store.deleteFolder(id);
    }
    if (mounted) setState(_folders.clear);
  }

  Future<void> _reset() async {
    final s = NotifierScope.read<LanguageSettings>(context).strings;
    final ok = await confirmAction(
      context,
      title: s.resetToPurchaseState,
      message: s.resetToPurchaseStateMessage,
      actionLabel: s.resetToPurchaseState,
      isDestructive: true,
    );
    if (!ok || !mounted) return;
    setState(() {
      _isResetting = true;
      _error = _notice = null;
    });
    try {
      await resetToFactory(
        store: _store,
        settings: NotifierScope.read<AppSettings>(context),
        language: NotifierScope.read<LanguageSettings>(context),
        consent: NotifierScope.read<SearchConsent>(context),
        nowPlaying: NotifierScope.read<NowPlaying>(context),
        platform: NotifierScope.read<PlatformServices>(context),
        cloudSync: NotifierScope.maybeRead<CloudSync>(context),
        deleteCloudData: _deleteCloudDataOnReset,
      );
      _folders.clear();
      _shows.clear();
    } on Object catch (e) {
      _error = '$e';
    } finally {
      if (mounted) setState(() => _isResetting = false);
    }
  }

  void _toggleFolder(int id) => setState(
    () => _folders.contains(id) ? _folders.remove(id) : _folders.add(id),
  );

  void _toggleShow(int id) =>
      setState(() => _shows.contains(id) ? _shows.remove(id) : _shows.add(id));

  List<Widget> _folderRows(Folder folder, int depth) => [
    _SelectRow(
      key: ValueKey('select-folder-${folder.id}'),
      title: folder.name,
      indent: depth * 18.0,
      leading: SfSymbol(
        folder.iconName,
        size: 18,
        color: AppPalette.folderTint(folder.iconName),
      ),
      isSelected: _folders.contains(folder.id),
      onTap: () => _toggleFolder(folder.id),
    ),
    for (final child in _store.children(
      folder.id,
    )..sort((a, b) => a.sortOrder.compareTo(b.sortOrder)))
      ..._folderRows(child, depth + 1),
  ];

  @override
  Widget build(BuildContext context) {
    final store = NotifierScope.of<LibraryStore>(context);
    final s = NotifierScope.of<LanguageSettings>(context).strings;
    final shows = store.shows.toList()
      ..sort((a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()));
    // 消えたもの（取り込み・削除のあと）は選択から外す。
    _folders.removeWhere((id) => store.folder(id) == null);
    _shows.removeWhere((id) => store.show(id) == null);
    final hasSelection = _folders.isNotEmpty || _shows.isNotEmpty;
    final busy = _isImporting || _isResetting;
    return SheetPage(
      title: s.dataManagement,
      children: [
        OsmSettingsSection(
          footer: s.showManagementButtonFooter,
          rows: [
            OsmSettingsRow(
              title: s.showManagementButton,
              symbol: 'rectangle.stack.badge.person.crop',
              symbolColor: const Color(0xFFFF9500),
              opensPage: true,
              onTap: () => pushSheetPage(context, const ShowManagementPage()),
            ),
          ],
        ),
        OsmSettingsSection(
          footer: s.dataManagementDeleteFooter,
          rows: [
            _ActionRow(
              title: s.exportSelected,
              symbol: 'square.and.arrow.up',
              onTap: hasSelection && !busy ? _export : null,
            ),
            _ActionRow(
              title: s.importJSON,
              symbol: 'square.and.arrow.down',
              color: AppPalette.success,
              onTap: busy ? null : _import,
              trailing: _isImporting
                  ? const CupertinoActivityIndicator()
                  : null,
            ),
            if (_isImporting)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                child: Text(
                  s.fetchingFeeds,
                  style: AppText.footnote.copyWith(
                    color: AppPalette.secondaryText,
                  ),
                ),
              ),
            _ActionRow(
              title: s.deleteFoldersBulk,
              symbol: 'folder.badge.minus',
              color: AppPalette.danger,
              isDestructive: true,
              onTap: _folders.isNotEmpty && !busy ? _deleteFolders : null,
            ),
            _ActionRow(
              title: s.resetToPurchaseState,
              symbol: 'arrow.counterclockwise',
              color: AppPalette.danger,
              isDestructive: true,
              onTap: busy ? null : _reset,
              trailing: _isResetting
                  ? const CupertinoActivityIndicator()
                  : null,
            ),
            SwitchRow(
              title: s.resetAlsoDeletesCloudData,
              value: _deleteCloudDataOnReset,
              onChanged: (v) => setState(() => _deleteCloudDataOnReset = v),
            ),
          ],
        ),
        if (_error != null || _notice != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(22, 0, 22, 20),
            child: Semantics(
              liveRegion: true,
              child: Text(
                _error ?? _notice!,
                style: AppText.footnote.copyWith(
                  color: _error != null
                      ? AppPalette.danger
                      : AppPalette.success,
                ),
              ),
            ),
          ),
        OsmSettingsSection(
          rows: [
            _ActionRow(
              title: s.selectAll,
              symbol: 'checkmark.circle',
              onTap: store.folders.isEmpty && shows.isEmpty
                  ? null
                  : () => setState(() {
                      _folders.addAll(store.folders.map((f) => f.id));
                      _shows.addAll(shows.map((x) => x.id));
                    }),
            ),
            _ActionRow(
              title: s.deselectAll,
              symbol: 'circle',
              color: const Color(0xFF8E8E93),
              onTap: hasSelection
                  ? () => setState(() {
                      _folders.clear();
                      _shows.clear();
                    })
                  : null,
            ),
          ],
        ),
        OsmSettingsSection(
          header: s.foldersSection,
          rows: [for (final root in store.rootFolders) ..._folderRows(root, 0)],
        ),
        OsmSettingsSection(
          header: s.showsSection,
          rows: [
            for (final show in shows)
              _SelectRow(
                key: ValueKey('select-show-${show.id}'),
                title: show.title,
                subtitle: show.feedURL,
                leading: ArtworkImage(
                  url: show.artworkURL,
                  placeholderSymbol: 'dot.radiowaves.left.and.right',
                  size: 36,
                  cornerRadius: 8,
                ),
                isSelected: _shows.contains(show.id),
                onTap: () => _toggleShow(show.id),
              ),
          ],
        ),
      ],
    );
  }
}

class _ActionRow extends StatelessWidget {
  const _ActionRow({
    required this.title,
    required this.symbol,
    required this.onTap,
    this.color = AppPalette.brandBlue,
    this.isDestructive = false,
    this.trailing,
  });

  final String title;
  final String symbol;
  final VoidCallback? onTap;
  final Color color;
  final bool isDestructive;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    enabled: onTap != null,
    child: Opacity(
      opacity: onTap == null ? 0.4 : 1,
      child: OsmSettingsRow(
        title: title,
        symbol: symbol,
        symbolColor: color,
        onTap: onTap,
        trailing: trailing,
        titleColor: isDestructive ? AppPalette.danger : null,
      ),
    ),
  );
}

class _SelectRow extends StatelessWidget {
  const _SelectRow({
    super.key,
    required this.title,
    required this.isSelected,
    required this.onTap,
    this.subtitle,
    this.leading,
    this.indent = 0,
  });

  final String title;
  final String? subtitle;
  final Widget? leading;
  final double indent;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(left: indent),
    child: ChoiceRow(
      title: title,
      subtitle: subtitle,
      leading: leading,
      isSelected: isSelected,
      onTap: onTap,
    ),
  );
}
