import 'dart:async';

import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoSlider;
import 'package:flutter/widgets.dart';

import '../../l10n/app_language.dart';
import '../../l10n/date_display.dart';
import '../../settings/app_settings.dart';
import '../../settings/language_settings.dart';
import '../../state/device_info.dart';
import '../../state/notifier_scope.dart';
import '../../state/platform_services.dart';
import '../../theme/app_palette.dart';
import '../../theme/app_text.dart';
import '../../widgets/feedback.dart';
import '../../widgets/settings_parts.dart';
import '../../widgets/sheet.dart';
import '../../widgets/subpage.dart';
import '../../widgets/tap_area.dart';
import 'data_management_page.dart';
import 'playback_options_page.dart';
import 'show_management_page.dart';

/// 設定（Swift `SettingsView`）。選ぶものはすべて ✓ の行・切り替え・横並びで、キーボードは出ない。
class SettingsSheet {
  static Future<void> open(BuildContext context) => pushSheet<void>(
    context,
    (_, controller) => SheetPages(root: _SettingsHome(controller: controller)),
  );
}

class _SettingsHome extends StatefulWidget {
  const _SettingsHome({required this.controller});

  final ScrollController controller;

  @override
  State<_SettingsHome> createState() => _SettingsHomeState();
}

class _SettingsHomeState extends State<_SettingsHome> {
  // 最下部を7回押すと開発者モードが切り替わる（Release でも有効。PlanSheet の DEBUG 切り替えとは別物）。
  var _devTaps = 0;
  String? _toast;
  Timer? _toastTimer;

  @override
  void dispose() {
    _toastTimer?.cancel();
    super.dispose();
  }

  void _registerDevTap() {
    _devTaps++;
    if (_devTaps < 7) return;
    _devTaps = 0;
    final settings = NotifierScope.read<AppSettings>(context);
    final s = NotifierScope.read<LanguageSettings>(context).strings;
    final on = !settings.developerModeEnabled;
    settings.developerModeEnabled = on;
    if (on) settings.developerModeEnabledAt = DateTime.now();
    provideFeedback(context);
    _showToast(
      on ? s.developerModeEnabledMessage : s.developerModeDisabledMessage,
    );
  }

  void _showToast(String message) {
    _toastTimer?.cancel();
    setState(() => _toast = message);
    _toastTimer = Timer(const Duration(seconds: 2), () {
      if (mounted) setState(() => _toast = null);
    });
  }

  Future<void> _shareDebugLog() async {
    final s = NotifierScope.read<LanguageSettings>(context).strings;
    final platform = NotifierScope.read<PlatformServices>(context);
    // 共有する前に、ログに何が入るかを毎回見せる。
    final ok = await confirmAction(
      context,
      title: s.privacy.logConfirmTitle,
      message: s.privacy.logContents,
      actionLabel: s.privacy.shareLog,
    );
    if (!ok || !mounted) return;
    try {
      await platform.shareFile(await platform.exportDebugLog());
    } on Object {
      if (!mounted) return;
      await showMessage(
        context,
        title: s.shareDebugLogFailedMessage,
        message: '',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final language = NotifierScope.of<LanguageSettings>(context);
    final settings = NotifierScope.of<AppSettings>(context);
    final startup = NotifierScope.of<StartupSettings>(context);
    final s = language.strings;
    return SheetPage(
      title: s.settings,
      controller: widget.controller,
      bottom: _toast == null ? null : SheetToast(message: _toast!),
      children: [
        OsmSettingsSection(
          header: s.languageSection,
          footer: s.languageFooter,
          rows: [
            MenuPickerRow<AppLanguage>(
              key: const ValueKey('language'),
              title: s.languageSection,
              values: AppLanguage.values,
              labelOf: (l) => '${l.flag} ${l.displayName}',
              selected: language.language,
              onChanged: (l) => language.language = l,
            ),
          ],
        ),
        OsmSettingsSection(
          header: s.startupSettingsGroup,
          rows: [
            SwitchRow(
              title: s.startupSetting,
              symbol: 'sparkles',
              symbolColor: const Color(0xFF5E5CE6),
              value: startup.showStartup,
              onChanged: (v) => startup.showStartup = v,
            ),
            SwitchRow(
              title: s.usageSetting,
              symbol: 'book',
              symbolColor: const Color(0xFF30B0C7),
              value: startup.showUsage,
              // スタートアップがオフなら使い方も出ない（Swift と同じく押せなくする）。
              onChanged: startup.showStartup
                  ? (v) => startup.showUsage = v
                  : null,
            ),
          ],
        ),
        OsmSettingsSection(
          rows: [
            DisclosureRow(
              title: s.settingsGroupDisplay,
              symbol: 'slider.horizontal.3',
              color: const Color(0xFFFF9500),
              children: [
                SegmentRow<DateFormatSetting>(
                  values: DateFormatSetting.values,
                  labelOf: (f) => f.rawValue,
                  selected: settings.dateFormat,
                  onChanged: (f) => settings.dateFormat = f,
                ),
                // iPad には触覚が無いので出さない（Swift と同じ）。
                if (!DeviceInfo.isPad) ...[
                  SwitchRow(
                    title: s.hapticFeedback,
                    value: settings.enableHapticFeedback,
                    onChanged: (v) {
                      settings.enableHapticFeedback = v;
                      if (v) provideFeedback(context);
                    },
                  ),
                  if (settings.enableHapticFeedback)
                    MenuPickerRow<HapticIntensity>(
                      title: s.hapticIntensityLabel,
                      values: HapticIntensity.values,
                      labelOf: (i) => s.hapticIntensityName(i.name),
                      selected: settings.hapticIntensity,
                      onChanged: (i) {
                        settings.hapticIntensity = i;
                        provideFeedback(context);
                      },
                    ),
                ],
                SwitchRow(
                  title: s.soundFeedback,
                  value: settings.enableSoundFeedback,
                  onChanged: (v) {
                    settings.enableSoundFeedback = v;
                    if (v) provideFeedback(context);
                  },
                ),
                if (settings.enableSoundFeedback) const _VolumeRow(),
              ],
            ),
            // 再生は、オプションのページへ直接進む。
            OsmSettingsRow(
              title: s.settingsPlayback,
              symbol: 'play.circle',
              opensPage: true,
              onTap: () => pushSheetPage(context, const PlaybackOptionsPage()),
            ),
          ],
        ),
        OsmSettingsSection(
          header: s.settingsDataSection,
          footer: s.backupAndDeleteFooter,
          rows: [
            OsmSettingsRow(
              title: s.cloudSync,
              symbol: 'arrow.triangle.2.circlepath.icloud',
              symbolColor: const Color(0xFF32ADE6),
              opensPage: true,
              onTap: () => pushSheetPage(context, const CloudSyncPage()),
            ),
            OsmSettingsRow(
              title: s.showManagementButton,
              symbol: 'rectangle.stack.badge.person.crop',
              symbolColor: const Color(0xFFFF9500),
              opensPage: true,
              onTap: () => pushSheetPage(context, const ShowManagementPage()),
            ),
            OsmSettingsRow(
              title: s.backupAndDelete,
              symbol: 'externaldrive',
              symbolColor: const Color(0xFF8E8E93),
              opensPage: true,
              onTap: () => pushSheetPage(context, const DataManagementPage()),
            ),
          ],
        ),
        if (settings.developerModeEnabled)
          OsmSettingsSection(
            header: s.developerModeSection,
            footer: s.shareDebugLogFooter,
            rows: [
              OsmSettingsRow(
                title: s.shareDebugLogButton,
                symbol: 'square.and.arrow.up',
                symbolColor: const Color(0xFF8E8E93),
                onTap: _shareDebugLog,
              ),
            ],
          ),
        // 開発者モードの入口（見えない 40pt）。
        // 読み上げには出さない（Swift と同じく、知っている人だけが使う入口）。
        ExcludeSemantics(
          child: TapArea(
            key: const ValueKey('developerModeTapArea'),
            onTap: _registerDevTap,
            child: const SizedBox(height: 40, width: double.infinity),
          ),
        ),
      ],
    );
  }
}

/// 操作音の大きさ。動かし終えたら保存して1回鳴らす（動かしている間は鳴らさない）。
class _VolumeRow extends StatefulWidget {
  const _VolumeRow();

  @override
  State<_VolumeRow> createState() => _VolumeRowState();
}

class _VolumeRowState extends State<_VolumeRow> {
  double? _dragging;

  @override
  Widget build(BuildContext context) {
    final settings = NotifierScope.of<AppSettings>(context);
    final s = NotifierScope.of<LanguageSettings>(context).strings;
    final value = _dragging ?? settings.soundVolume;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  s.soundVolume,
                  style: AppText.body.copyWith(color: AppPalette.primaryText),
                ),
              ),
              Text(
                '${(value * 100).round()}%',
                style: AppText.body.copyWith(color: AppPalette.secondaryText),
              ),
            ],
          ),
          CupertinoSlider(
            value: value,
            divisions: 10,
            activeColor: AppPalette.accent,
            onChanged: (v) => setState(() => _dragging = v),
            onChangeEnd: (v) {
              setState(() => _dragging = null);
              settings.soundVolume = v;
              NotifierScope.read<PlatformServices>(context).playClick(v);
            },
          ),
        ],
      ),
    );
  }
}
