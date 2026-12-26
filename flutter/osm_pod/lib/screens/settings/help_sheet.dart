import 'package:flutter/widgets.dart';

import '../../settings/language_settings.dart';
import '../../state/notifier_scope.dart';
import '../../state/platform_services.dart';
import '../../theme/app_palette.dart';
import '../../theme/app_text.dart';
import '../../widgets/settings_parts.dart';
import '../../widgets/sheet.dart';
import '../../widgets/subpage.dart';
import '../privacy_screen.dart';

/// ヘルプ（Swift `HelpView`）。見出し・はじめに・使い方の開閉行・プライバシー説明への入口。
/// Swift はプランで AppImage / AppImageFree を切り替えるが、2枚は同じ画像なので1枚だけ使う。
class HelpSheet {
  static Future<void> open(BuildContext context) => pushSheet<void>(
    context,
    (_, controller) => SheetPages(root: _HelpHome(controller: controller)),
  );
}

class _HelpHome extends StatefulWidget {
  const _HelpHome({required this.controller});

  final ScrollController controller;

  @override
  State<_HelpHome> createState() => _HelpHomeState();
}

class _HelpHomeState extends State<_HelpHome> {
  Future<({String version, String build})>? _version;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _version ??= NotifierScope.read<PlatformServices>(context).appVersion();
  }

  @override
  Widget build(BuildContext context) {
    final s = NotifierScope.of<LanguageSettings>(context).strings;
    const orange = Color(0xFFFF9500);
    const blue = AppPalette.brandBlue;
    const purple = Color(0xFFAF52DE);
    DisclosureRow topic(
      String title,
      String symbol,
      Color color,
      List<String> steps,
    ) => DisclosureRow(
      title: title,
      symbol: symbol,
      color: color,
      children: [StepList(steps: steps, color: color)],
    );
    return SheetPage(
      title: s.help,
      controller: widget.controller,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 20),
          child: Row(
            spacing: 18,
            children: [
              Container(
                width: 72,
                height: 72,
                decoration: const BoxDecoration(
                  boxShadow: [
                    BoxShadow(
                      color: Color(0x26000000),
                      blurRadius: 12,
                      offset: Offset(0, 3),
                    ),
                  ],
                ),
                child: ClipRSuperellipse(
                  borderRadius: BorderRadius.circular(16),
                  child: Image.asset('assets/images/app_icon.png'),
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 6,
                  children: [
                    Text(
                      s.appTitle,
                      style: AppText.title2.semibold.copyWith(
                        color: AppPalette.primaryText,
                      ),
                    ),
                    FutureBuilder(
                      future: _version,
                      builder: (context, snap) {
                        final v = snap.data;
                        if (v == null || v.version.isEmpty) {
                          return const SizedBox.shrink();
                        }
                        return Text(
                          s.helpVersionFormat
                              .replaceFirst('%@', v.version)
                              .replaceFirst('%@', v.build),
                          style: AppText.subheadline.medium.copyWith(
                            color: AppPalette.secondaryText,
                          ),
                        );
                      },
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(22, 0, 22, 20),
          child: Text(
            s.helpIntro,
            style: AppText.body.medium.copyWith(color: AppPalette.primaryText),
          ),
        ),
        OsmSettingsSection(
          rows: [
            topic(s.helpTAddTitle, 'magnifyingglass', orange, [
              s.helpTAdd1,
              s.helpTAdd2,
              s.helpTAdd3,
            ]),
            topic(s.helpTRssTitle, 'link', orange, [s.helpTRss1, s.helpTRss2]),
            topic(s.helpTAiTitle, 'sparkles', orange, [
              s.helpTAi1,
              s.helpTAi2,
              s.helpTAi3,
            ]),
            topic(s.helpTFolderTitle, 'folder', orange, [
              s.helpTFolder1,
              s.helpTFolder2,
            ]),
            topic(s.helpTSortTitle, 'arrow.up.arrow.down', orange, [
              s.helpTSort1,
            ]),
          ],
        ),
        OsmSettingsSection(
          rows: [
            topic(s.helpTSearchTitle, 'magnifyingglass.circle', blue, [
              s.helpTSearch1,
            ]),
            topic(s.helpTPlayTitle, 'play.circle', blue, [s.helpTPlay1]),
            topic(s.helpTRandomTitle, 'shuffle', blue, [
              s.helpTRandom1,
              s.helpTRandom2,
            ]),
            topic(s.helpTShakeTitle, 'iphone.radiowaves.left.and.right', blue, [
              s.helpTShake1,
              s.helpTShake2,
            ]),
            topic(s.helpTStallTitle, 'wifi.exclamationmark', blue, [
              s.helpTStall1,
              s.helpTStall2,
              s.helpTStall3,
            ]),
          ],
        ),
        OsmSettingsSection(
          rows: [
            topic(s.helpTBackupTitle, 'square.and.arrow.up', purple, [
              s.helpTBackup1,
            ]),
            topic(s.helpTPlanTitle, 'crown', purple, [s.helpTPlan1]),
          ],
        ),
        OsmSettingsSection(
          footer: s.privacy.linkFooter,
          rows: [
            OsmSettingsRow(
              key: const ValueKey('helpPrivacyLink'),
              title: s.privacy.title,
              symbol: 'hand.raised.fill',
              symbolColor: AppPalette.success,
              opensPage: true,
              onTap: () => pushSheetPage(
                context,
                Builder(
                  builder: (page) => PrivacyScreen(
                    leading: SheetBackButton(
                      label: s.back,
                      onTap: () => Navigator.of(page).pop(),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
