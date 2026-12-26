import 'package:flutter/widgets.dart';

import '../settings/app_settings.dart';
import '../settings/language_settings.dart';
import '../state/notifier_scope.dart';
import '../state/startup_link.dart';
import '../theme/app_palette.dart';
import '../theme/app_text.dart';
import '../widgets/subpage.dart';
import '../widgets/fitted_text.dart';

/// プライバシーの説明と、検索の同意。正は Swift 版 `PrivacyView`。
/// Swift 版は起動時にも全画面で出していたが、Flutter 版は設定・ヘルプから開くときだけ
/// （同意は検索を初めて開いたときに聞く）。
class PrivacyScreen extends StatelessWidget {
  const PrivacyScreen({super.key, this.leading});

  /// 設定から開くときの閉じるボタン。
  final Widget? leading;

  static const externalPolicy =
      'https://docs.google.com/document/d/1pIMDhVRfQz6ae310EAIypjeiLDToNREpHiWSwPKPIno/preview';
  static const applePrivacy = 'https://www.apple.com/legal/privacy/';
  static const appleMediaServicesTerms =
      'https://www.apple.com/legal/internet-services/itunes/';
  static const googlePrivacy = 'https://policies.google.com/privacy';

  @override
  Widget build(BuildContext context) {
    final p = NotifierScope.of<LanguageSettings>(context).strings.privacy;
    final consent = NotifierScope.of<SearchConsent>(context);
    final status = consent.isGranted
        ? p.consentStatusGranted
        : p.consentStatusDeclined;
    Widget paragraph(String text) => Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
      child: noteText(
        text,
        style: AppText.body.copyWith(color: AppPalette.primaryText),
      ),
    );
    Widget link(String title, String symbol, String url, Color color) =>
        OsmSettingsRow(
          title: title,
          symbol: symbol,
          symbolColor: color,
          opensPage: true,
          onTap: () => openExternalURL(url),
        );

    return OsmSubpageScaffold(
      title: p.title,
      leading: leading,
      body: ListView(
        padding: EdgeInsets.fromLTRB(
          0,
          8,
          0,
          MediaQuery.paddingOf(context).bottom + 24,
        ),
        children: [
          OsmSettingsSection(
            header: p.consentSectionHeader,
            footer: p.consentFooter,
            rows: [
              OsmSettingsRow(
                title: status,
                symbol: 'magnifyingglass',
                symbolColor: consent.isGranted
                    ? AppPalette.success
                    : AppPalette.tertiaryText,
              ),
              OsmSettingsRow(
                title: consent.isGranted
                    ? p.consentWithdrawButton
                    : p.consentAgreeButton,
                onTap: consent.isGranted ? consent.deny : consent.grant,
                trailing: const SizedBox.shrink(),
              ),
            ],
          ),
          OsmSettingsSection(
            header: p.networkTitle,
            rows: [paragraph(p.networkBody)],
          ),
          OsmSettingsSection(
            header: p.iCloudTitle,
            rows: [paragraph(p.iCloudBody)],
          ),
          OsmSettingsSection(
            header: p.filesTitle,
            rows: [paragraph(p.filesBody)],
          ),
          OsmSettingsSection(
            header: p.retentionTitle,
            rows: [paragraph(p.retentionBody)],
          ),
          OsmSettingsSection(
            footer: p.osmPodPolicyFooter,
            rows: [
              link(
                p.osmPodPolicy,
                'doc.text',
                externalPolicy,
                AppPalette.brandBlue,
              ),
            ],
          ),
          OsmSettingsSection(
            header: p.relatedPolicies,
            footer: p.relatedPoliciesFooter,
            rows: [
              link(
                p.applePolicy,
                'apple.logo',
                applePrivacy,
                const Color(0xFF555555),
              ),
              link(
                p.appleMediaTerms,
                'apple.logo',
                appleMediaServicesTerms,
                const Color(0xFF555555),
              ),
              link(
                p.googlePolicy,
                'safari',
                googlePrivacy,
                const Color(0xFF34A853),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
