import 'package:cupertino_ui/cupertino_ui.dart'
    show
        CupertinoAlertDialog,
        CupertinoDialogAction,
        CupertinoSheetRoute,
        showCupertinoDialog;
import 'package:flutter/widgets.dart';

import '../settings/language_settings.dart';
import '../state/device_info.dart';
import '../state/notifier_scope.dart';
import '../theme/app_palette.dart';
import 'keyboard.dart';
import 'sf_symbol.dart';
import 'subpage.dart';
import 'tap_area.dart';

/// シートを開く。中の一覧には [ScrollController] を渡す（下へ引くと閉じるのに使う）。
/// 開く前にキーボードを閉じる。
Future<T?> pushSheet<T>(
  BuildContext context,
  Widget Function(BuildContext context, ScrollController controller) builder,
) {
  dismissKeyboard();
  // iPad は Swift の `.sheet` と同じく、画面の中央に浮いた小さめのシートにする。
  if (DeviceInfo.isPad) {
    return Navigator.of(context).push(_FormSheetRoute<T>(builder));
  }
  return Navigator.of(context)
      .push(CupertinoSheetRoute<T>(scrollableBuilder: builder));
}

/// iPad のシート。背景を暗くし、外側を押すと閉じる。
class _FormSheetRoute<T> extends PopupRoute<T> {
  _FormSheetRoute(this.builder);

  final Widget Function(BuildContext context, ScrollController controller)
  builder;
  final _controller = ScrollController();

  static const maxWidth = 580.0;
  static const maxHeight = 760.0;

  @override
  Color? get barrierColor => AppPalette.scrim;

  @override
  bool get barrierDismissible => true;

  @override
  String? get barrierLabel => 'close';

  @override
  Duration get transitionDuration => const Duration(milliseconds: 280);

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) {
    final screen = MediaQuery.sizeOf(context);
    final padding = MediaQuery.paddingOf(context);
    final width = screen.width - 40 < maxWidth ? screen.width - 40 : maxWidth;
    final available = screen.height - padding.vertical - 40;
    final height = available < maxHeight ? available : maxHeight;
    return Center(
      child: SizedBox(
        width: width,
        height: height,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(26),
          child: MediaQuery.removePadding(
            context: context,
            removeTop: true,
            removeBottom: true,
            child: ColoredBox(
              color: AppPalette.background,
              child: builder(context, _controller),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    final curved = CurvedAnimation(
      parent: animation,
      curve: Curves.easeOutCubic,
    );
    return FadeTransition(
      opacity: curved,
      child: SlideTransition(
        position: Tween(
          begin: const Offset(0, 0.08),
          end: Offset.zero,
        ).animate(curved),
        child: child,
      ),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }
}

/// シート右上の決定ボタン（＋ や ✓）。押せないときは薄い。
class SheetActionButton extends StatelessWidget {
  const SheetActionButton({
    super.key,
    required this.symbol,
    required this.semanticLabel,
    required this.onTap,
  });

  final String symbol;
  final String semanticLabel;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    return TapArea(
      onTap: onTap,
      semanticLabel: semanticLabel,
      child: Container(
        width: 36,
        height: 36,
        margin: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: enabled ? AppPalette.accent : AppPalette.fill,
          shape: BoxShape.circle,
        ),
        alignment: Alignment.center,
        child: SfSymbol(
          symbol,
          size: 15,
          weight: SfWeight.bold,
          color: enabled ? AppPalette.onAccent : AppPalette.tertiaryText,
        ),
      ),
    );
  }
}

/// 知らせるだけの警告（OK だけ）。
Future<void> showMessage(
  BuildContext context, {
  required String title,
  required String message,
}) {
  final s = NotifierScope.read<LanguageSettings>(context).strings;
  return showCupertinoDialog<void>(
    context: context,
    builder: (dialog) => CupertinoAlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        CupertinoDialogAction(
          isDefaultAction: true,
          onPressed: () => Navigator.of(dialog).pop(),
          child: Text(s.ok),
        ),
      ],
    ),
  );
}

/// 確かめてから進める（取り消し／実行）。実行なら true。
Future<bool> confirmAction(
  BuildContext context, {
  required String title,
  String? message,
  required String actionLabel,
  bool isDestructive = false,
}) async {
  final s = NotifierScope.read<LanguageSettings>(context).strings;
  final ok = await showCupertinoDialog<bool>(
    context: context,
    builder: (dialog) => CupertinoAlertDialog(
      title: Text(title),
      content: message == null ? null : Text(message),
      actions: [
        CupertinoDialogAction(
          onPressed: () => Navigator.of(dialog).pop(false),
          child: Text(s.cancel),
        ),
        CupertinoDialogAction(
          isDestructiveAction: isDestructive,
          isDefaultAction: !isDestructive,
          onPressed: () => Navigator.of(dialog).pop(true),
          child: Text(actionLabel),
        ),
      ],
    ),
  );
  return ok ?? false;
}

/// 右上の ✓ で閉じるだけのシート（選んだ時点で保存されるもの）。
class OsmSubpageScaffoldWithDone extends StatelessWidget {
  const OsmSubpageScaffoldWithDone({
    super.key,
    required this.title,
    required this.doneLabel,
    required this.body,
  });

  final String title;
  final String doneLabel;
  final Widget body;

  @override
  Widget build(BuildContext context) => OsmSubpageScaffold(
    title: title,
    trailing: SheetActionButton(
      symbol: 'checkmark',
      semanticLabel: doneLabel,
      onTap: () => Navigator.of(context).pop(),
    ),
    body: body,
  );
}
