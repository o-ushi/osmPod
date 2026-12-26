import 'dart:async';

import 'package:flutter/widgets.dart';

import '../data/library_refresh.dart';
import '../settings/language_settings.dart';

/// 番組の自動の更新（Swift `osmPodApp` の `refreshIfNeeded` の呼び方）。
/// - 起動直後: 間隔 0（必ず読む）。
/// - 前面に戻ったとき: 前に始めてから 30 秒経っていれば読む。
/// - 前面にいる間: 900 秒ごとに、前から 600 秒経っていれば読む。裏へ回ったら止める。
class AutoRefresh {
  AutoRefresh(this._refresher, this._language);

  final LibraryRefresher _refresher;
  final LanguageSettings _language;
  Timer? _loop;
  AppLifecycleListener? _listener;

  static const loopInterval = Duration(seconds: 900);
  static const loopMinimum = Duration(seconds: 600);
  static const launchMinimum = Duration.zero;

  void start() {
    unawaited(
      _refresher.refreshIfNeeded(
        _language.strings,
        minimumInterval: launchMinimum,
      ),
    );
    _startLoop();
    _listener = AppLifecycleListener(onStateChange: _onState);
  }

  void _onState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(_refresher.refreshIfNeeded(_language.strings));
      _startLoop();
    } else {
      _loop?.cancel();
      _loop = null;
    }
  }

  void _startLoop() {
    _loop ??= Timer.periodic(loopInterval, (_) {
      unawaited(
        _refresher.refreshIfNeeded(
          _language.strings,
          minimumInterval: loopMinimum,
        ),
      );
    });
  }

  void dispose() {
    _loop?.cancel();
    _listener?.dispose();
  }
}
