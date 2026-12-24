import 'package:flutter/widgets.dart';

/// `ChangeNotifier` を下の画面へ渡す。読む側は [of] で受け、変わると作り直される。
/// 状態管理はこの1系統だけにする（進捗ファイル ステップ3の決定）。
class NotifierScope<T extends ChangeNotifier> extends InheritedNotifier<T> {
  const NotifierScope({super.key, required T notifier, required super.child})
    : super(notifier: notifier);

  static T of<T extends ChangeNotifier>(BuildContext context) {
    final scope = context
        .dependOnInheritedWidgetOfExactType<NotifierScope<T>>();
    assert(scope != null, 'NotifierScope<$T> が上にありません');
    return scope!.notifier!;
  }

  /// 変化を購読せずに読む（ボタンの処理の中など）。
  static T read<T extends ChangeNotifier>(BuildContext context) {
    final scope = context.getInheritedWidgetOfExactType<NotifierScope<T>>();
    assert(scope != null, 'NotifierScope<$T> が上にありません');
    return scope!.notifier!;
  }

  /// 無いこともある状態を読む（ライブラリが開けなかったときなど）。
  static T? maybeRead<T extends ChangeNotifier>(BuildContext context) =>
      context.getInheritedWidgetOfExactType<NotifierScope<T>>()?.notifier;
}
