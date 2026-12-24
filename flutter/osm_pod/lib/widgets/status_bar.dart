import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// 青シーン上は白、サブ画面は黒。最前面の画面の指定が効くので、
/// シートや全画面を閉じると下の画面の指定へ自動で戻る（切り替えが残らない）。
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
