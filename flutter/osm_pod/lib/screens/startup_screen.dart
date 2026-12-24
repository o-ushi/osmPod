import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../l10n/app_language.dart';
import '../settings/app_settings.dart';
import '../settings/language_settings.dart';
import '../state/notifier_scope.dart';
import '../state/startup_link.dart';
import '../theme/app_palette.dart';
import '../theme/app_text.dart';
import '../widgets/anchored_menu.dart';
import '../widgets/sf_symbol.dart';
import '../widgets/tap_area.dart';
import '../widgets/fitted_text.dart';

enum _Phase { startup, usage, done }

/// 確認用（シミュレータで押せないため）。`--dart-define=STARTUP_PHASE=usage` で使い方から始める。
const _forcedPhase = String.fromEnvironment('STARTUP_PHASE');

/// スタートアップ → 使い方 → 本体の順に見せる。本体は下で動かしたまま上に重ねる（Swift `OsmStartupGate`）。
class StartupGate extends StatefulWidget {
  const StartupGate({super.key, required this.child});

  final Widget child;

  @override
  State<StartupGate> createState() => _StartupGateState();
}

class _StartupGateState extends State<StartupGate> {
  _Phase? _phase;
  int _seenRequest = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final startup = NotifierScope.of<StartupSettings>(context);
    final link = NotifierScope.of<StartupLink>(context);
    // 起動時だけ決める。URL で開かれた起動では出さない。
    _phase ??= _forcedPhase == 'usage'
        ? _Phase.usage
        : startup.showStartup && !link.opened
        ? _Phase.startup
        : _Phase.done;
    // 表示中に URL が届いたら、設定は変えずに閉じる。
    if (link.opened) _phase = _Phase.done;
    // ホームの左端スワイプ。設定がオンのときだけ戻る。
    if (link.startupRequest != _seenRequest) {
      _seenRequest = link.startupRequest;
      if (_phase == _Phase.done && startup.showStartup) {
        _phase = startup.showUsage ? _Phase.usage : _Phase.startup;
      }
    }
  }

  void _finishStartup(bool dontShowAgain) {
    final startup = NotifierScope.read<StartupSettings>(context);
    // チェックを付けると使い方もオフになるので、その前の値で今回の行き先を決める。
    final showUsageNow = startup.showUsage;
    if (dontShowAgain) startup.showStartup = false;
    setState(() => _phase = showUsageNow ? _Phase.usage : _Phase.done);
  }

  void _finishUsage(bool dontShowAgain) {
    if (dontShowAgain) {
      NotifierScope.read<StartupSettings>(context).showUsage = false;
    }
    setState(() => _phase = _Phase.done);
  }

  @override
  Widget build(BuildContext context) {
    final phase = _phase!;
    return Stack(
      children: [
        ExcludeSemantics(excluding: phase != _Phase.done, child: widget.child),
        if (phase != _Phase.done)
          Positioned.fill(
            child: AnnotatedRegion<SystemUiOverlayStyle>(
              value: SystemUiOverlayStyle.light,
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 250),
                child: phase == _Phase.startup
                    ? StartupScreen(
                        key: const ValueKey('startup'),
                        onContinue: _finishStartup,
                      )
                    : UsageScreen(
                        key: const ValueKey('usage'),
                        onContinue: _finishUsage,
                      ),
              ),
            ),
          ),
      ],
    );
  }
}

/// 濃淡の青の地に、アイコン・アプリ名・説明。右上に言語の旗、下端にボタン。
class StartupScreen extends StatelessWidget {
  const StartupScreen({super.key, required this.onContinue});

  final ValueChanged<bool> onContinue;

  @override
  Widget build(BuildContext context) {
    final language = NotifierScope.of<LanguageSettings>(context);
    final s = language.strings;
    return _StartupBackground(
      child: Column(
        children: [
          Align(
            alignment: Alignment.centerRight,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(8, 6, 20, 0),
              child: _LanguageButton(language),
            ),
          ),
          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) => SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 32),
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: constraints.maxHeight),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      DecoratedBox(
                        decoration: const ShapeDecoration(
                          shape: RoundedSuperellipseBorder(
                            borderRadius: BorderRadius.all(Radius.circular(38)),
                          ),
                          shadows: [
                            BoxShadow(
                              color: Color(0x55000000),
                              blurRadius: 30,
                              offset: Offset(0, 14),
                            ),
                          ],
                        ),
                        child: ClipRSuperellipse(
                          borderRadius: BorderRadius.circular(38),
                          child: Image.asset(
                            'assets/images/app_icon.png',
                            width: 164,
                            height: 164,
                          ),
                        ),
                      ),
                      const SizedBox(height: 28),
                      Text(
                        'osmPod',
                        style: AppText.body.copyWith(
                          fontSize: 42,
                          height: 50 / 42,
                          letterSpacing: -1.2,
                          fontWeight: FontWeight.w800,
                          color: AppPalette.onHero,
                        ),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        s.helpIntro,
                        textAlign: TextAlign.center,
                        style: AppText.body.copyWith(
                          height: 1.45,
                          color: AppPalette.onHeroSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          _BottomBar(
            label: s.startupStart,
            dontShowAgainLabel: s.startupDontShowAgain,
            onContinue: onContinue,
          ),
        ],
      ),
    );
  }
}

/// スタートアップの後の、外部 AI の使い方。
class UsageScreen extends StatelessWidget {
  const UsageScreen({super.key, required this.onContinue});

  final ValueChanged<bool> onContinue;

  @override
  Widget build(BuildContext context) {
    final s = NotifierScope.of<LanguageSettings>(context).strings;
    return _StartupBackground(
      child: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(24, 24, 24, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 16,
                children: [
                  Text(
                    s.usageTitle,
                    textAlign: TextAlign.center,
                    style: AppText.body.copyWith(
                      fontSize: 30,
                      height: 36 / 30,
                      fontWeight: FontWeight.w800,
                      color: AppPalette.onHero,
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.all(18),
                    decoration: ShapeDecoration(
                      color: AppPalette.onHero.withValues(alpha: 0.12),
                      shape: RoundedSuperellipseBorder(
                        borderRadius: BorderRadius.circular(22),
                        side: BorderSide(
                          color: AppPalette.onHero.withValues(alpha: 0.22),
                        ),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      spacing: 12,
                      children: [
                        Row(
                          spacing: 10,
                          children: [
                            const SfSymbol(
                              'sparkles',
                              size: 20,
                              weight: SfWeight.semibold,
                              color: Color(0xFFFFD60A),
                            ),
                            Expanded(
                              child: BalancedText(
                                s.helpTAiTitle,
                                style: AppText.headline.copyWith(
                                  color: AppPalette.onHero,
                                ),
                              ),
                            ),
                          ],
                        ),
                        Text(
                          s.usageCopyBody,
                          style: AppText.subheadline.copyWith(
                            height: 1.45,
                            color: AppPalette.onHero,
                          ),
                        ),
                        Semantics(
                          label: s.usageCopyImageLabel,
                          image: true,
                          child: ClipRSuperellipse(
                            borderRadius: BorderRadius.circular(16),
                            child: ColoredBox(
                              color: AppPalette.surface,
                              child: Image.asset(
                                'assets/images/chrome_ai_copy_button.png',
                                fit: BoxFit.contain,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          _BottomBar(
            label: s.usageGoHome,
            dontShowAgainLabel: s.startupDontShowAgain,
            onContinue: onContinue,
          ),
        ],
      ),
    );
  }
}

class _StartupBackground extends StatelessWidget {
  const _StartupBackground({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: const BoxDecoration(gradient: AppPalette.hero),
    child: SafeArea(child: child),
  );
}

class _LanguageButton extends StatelessWidget {
  const _LanguageButton(this.settings);

  final LanguageSettings settings;

  @override
  Widget build(BuildContext context) => Builder(
    builder: (anchor) => TapArea(
      semanticLabel: settings.language.displayName,
      onTap: () async {
        final picked = await showAnchoredMenu(anchor, [
          for (final l in AppLanguage.values)
            AnchoredMenuItem(
              '${l.flag}  ${l.displayName}',
              value: l,
              isChecked: l == settings.language,
            ),
        ]);
        if (picked != null) settings.language = picked;
      },
      child: Container(
        width: 48,
        height: 48,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: AppPalette.onHero.withValues(alpha: 0.16),
        ),
        child: Text(
          settings.language.flag,
          style: AppText.body.copyWith(fontSize: 26, height: 1.1),
        ),
      ),
    ),
  );
}

/// 「次回から表示しない」と、確定ボタン。
class _BottomBar extends StatefulWidget {
  const _BottomBar({
    required this.label,
    required this.dontShowAgainLabel,
    required this.onContinue,
  });

  final String label;
  final String dontShowAgainLabel;
  final ValueChanged<bool> onContinue;

  @override
  State<_BottomBar> createState() => _BottomBarState();
}

class _BottomBarState extends State<_BottomBar> {
  bool _dontShowAgain = false;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
    child: Column(
      children: [
        Semantics(
          selected: _dontShowAgain,
          child: TapArea(
            onTap: () => setState(() => _dontShowAgain = !_dontShowAgain),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                spacing: 10,
                children: [
                  SfSymbol(
                    _dontShowAgain ? 'checkmark.square.fill' : 'square',
                    size: 20,
                    color: AppPalette.onHero,
                  ),
                  Text(
                    widget.dontShowAgainLabel,
                    style: AppText.subheadline.copyWith(
                      color: AppPalette.onHero,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        TapArea(
          onTap: () => widget.onContinue(_dontShowAgain),
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 17),
            alignment: Alignment.center,
            decoration: ShapeDecoration(
              color: AppPalette.surface,
              shape: RoundedSuperellipseBorder(
                borderRadius: BorderRadius.circular(20),
              ),
              shadows: const [
                BoxShadow(
                  color: Color(0x40000000),
                  blurRadius: 18,
                  offset: Offset(0, 8),
                ),
              ],
            ),
            child: Text(
              widget.label,
              style: AppText.headline.copyWith(color: AppPalette.brandBlue),
            ),
          ),
        ),
      ],
    ),
  );
}
