import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// キーボードを閉じる。Swift 版の `resignFirstResponder` 送信に当たる。
/// メニューやシートを開く前に呼び、閉じたあとに入力欄へ戻ってキーボードが出るのを防ぐ。
void dismissKeyboard() {
  FocusManager.instance.primaryFocus?.unfocus();
  SystemChannels.textInput.invokeMethod<void>('TextInput.hide');
}
