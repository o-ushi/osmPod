import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../settings/app_settings.dart';
import '../state/device_info.dart';
import '../state/platform_services.dart';
import '../state/notifier_scope.dart';

/// 押したときの手応え（Swift `HapticManager.provideFeedback`）。すべての画面がこれを呼ぶ。
/// 触覚は設定がオンのときだけ、iPad では出さない。操作音は設定がオンのときだけ。
void provideFeedback(BuildContext context) {
  final settings = NotifierScope.read<AppSettings>(context);
  if (settings.enableSoundFeedback) {
    NotifierScope.read<PlatformServices>(context)
        .playClick(settings.soundVolume);
  }
  if (!settings.enableHapticFeedback || DeviceInfo.isPad) return;
  switch (settings.hapticIntensity) {
    case HapticIntensity.light:
      HapticFeedback.lightImpact();
    case HapticIntensity.medium:
      HapticFeedback.mediumImpact();
    case HapticIntensity.strong:
      HapticFeedback.heavyImpact();
  }
}
