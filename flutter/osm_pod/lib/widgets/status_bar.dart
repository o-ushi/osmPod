import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../theme/app_palette.dart';

/// 青シーン上は白、サブ画面は黒。最前面の画面の指定が効くので、
/// シートや全画面を閉じると下の画面の指定へ自動で戻る（切り替えが残らない）。
/// シート（CupertinoSheetRoute）を開くと、上の隙間はシート自身が白い字にする。
/// そこが黒く見えるよう、アプリのいちばん下の地は黒にしてある（[AppSafeAreaFrame]）。
class SceneStatusBar extends StatelessWidget {
  const SceneStatusBar({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => AnnotatedRegion<SystemUiOverlayStyle>(
    value: SystemUiOverlayStyle.light,
    child: child,
  );
}

class SubpageStatusBar extends StatelessWidget {
  const SubpageStatusBar({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => AnnotatedRegion<SystemUiOverlayStyle>(
    value: SystemUiOverlayStyle.dark,
    child: child,
  );
}

/// アプリ全体の外枠。
/// - 左右の安全域（iPhone Duo は右上の時計の列が右に 84pt）をまとめて避け、中の画面には
///   上下の安全域だけを渡す。
/// - 画面のいちばん下の地は黒。シートを開いたときに上に見える隙間が、iOS のシートと同じく黒になり、
///   シートが選ぶ白い字が読める。
/// - 左右の列の地は、そのときの字の色に合わせる（白い字なら黒、黒い字ならアプリの地の色）。
///   列に時計や電池が出る端末でも溶けない。
class AppSafeAreaFrame extends StatefulWidget {
  const AppSafeAreaFrame({super.key, required this.child});

  final Widget child;

  @override
  State<AppSafeAreaFrame> createState() => _AppSafeAreaFrameState();
}

class _AppSafeAreaFrameState extends State<AppSafeAreaFrame> {
  final _probe = GlobalKey();
  bool _lightText = false;
  bool _watching = false;

  /// 毎フレーム描いたあとに、上端で効いている字の色を読む（RenderView が選ぶのと同じ場所）。
  void _watch() {
    if (_watching) return;
    _watching = true;
    SchedulerBinding.instance.addPersistentFrameCallback((_) {
      SchedulerBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final probe = _probe.currentContext?.findRenderObject();
        if (probe is! _RenderStyleProbe) return;
        final style = probe.styleAtTop(MediaQuery.paddingOf(context).top);
        final light = style?.statusBarBrightness == Brightness.dark;
        if (light != _lightText) setState(() => _lightText = light);
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    final padding = MediaQuery.paddingOf(context);
    final hasSides = padding.left > 0 || padding.right > 0;
    if (hasSides) _watch();
    return ColoredBox(
      color: hasSides && !_lightText
          ? AppPalette.background
          : const Color(0xFF000000),
      child: Padding(
        padding: EdgeInsets.only(left: padding.left, right: padding.right),
        child: _StyleProbe(
          key: _probe,
          child: ColoredBox(
            color: const Color(0xFF000000),
            child: MediaQuery.removePadding(
              context: context,
              removeLeft: true,
              removeRight: true,
              child: widget.child,
            ),
          ),
        ),
      ),
    );
  }
}

/// 中身を自分の層にまとめ、その層から上端の [SystemUiOverlayStyle] を引けるようにする。
class _StyleProbe extends SingleChildRenderObjectWidget {
  const _StyleProbe({super.key, super.child});

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderStyleProbe();
}

class _RenderStyleProbe extends RenderProxyBox {
  @override
  bool get isRepaintBoundary => true;

  SystemUiOverlayStyle? styleAtTop(double top) {
    final layer = this.layer;
    if (layer is! OffsetLayer || !hasSize) return null;
    return layer.find<SystemUiOverlayStyle>(
      layer.offset + Offset(size.width / 2, top),
    );
  }
}
