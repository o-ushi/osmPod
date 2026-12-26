import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../playback/now_playing.dart';
import '../state/device_info.dart';
import '../state/notifier_scope.dart';
import '../state/show_services.dart';
import '../theme/app_palette.dart';
import 'add_show/share_import_sheet.dart';
import 'library_screen.dart';
import 'player_screen.dart';
import 'startup_screen.dart';

/// 起動順: スタートアップ → 使い方 → 本体。
/// 検索の同意は起動時には聞かず、番組追加の「検索」を初めて開いたときにその場で聞く
/// （Flutter 版だけの変更。利用者の指示。osmStroll も起動時に全画面では出さない）。
class RootScreen extends StatelessWidget {
  const RootScreen({super.key});

  @override
  Widget build(BuildContext context) =>
      const StartupGate(child: _ShareImportListener(child: AppLayout()));
}

/// 共有から URL が届いたら、取り込みの画面を出す。
class _ShareImportListener extends StatefulWidget {
  const _ShareImportListener({required this.child});

  final Widget child;

  @override
  State<_ShareImportListener> createState() => _ShareImportListenerState();
}

class _ShareImportListenerState extends State<_ShareImportListener> {
  bool _showing = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final inbox = NotifierScope.of<ShareInbox>(context);
    if (inbox.pending.isEmpty || _showing) return;
    final urls = inbox.pending;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted || _showing) return;
      _showing = true;
      inbox.clear();
      await ShareImportSheet.open(context, urls);
      _showing = false;
    });
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// 画面の組み方。iPad かつ窓が横長（幅 > 高さ）のときだけ、左ライブラリ・右再生の2ペイン
/// （Swift `MainView.isLandscapeSplit`）。iPad かどうかは端末で決め、窓の大きさや横幅のクラスでは決めない
/// （iPadOS 26 以降は窓の大きさが変わり、iPad 縦も横幅のクラスが「広い」になるため）。
class AppLayout extends StatelessWidget {
  const AppLayout({super.key});

  static bool usesTwoPanes(Size size) =>
      DeviceInfo.isPad && size.width > size.height;

  /// 右ペインの幅は、画面幅の 40% と 420pt の小さい方。
  static double playerPaneWidth(double screenWidth) =>
      math.min(screenWidth * 0.4, 420);

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final nowPlaying = NotifierScope.of<NowPlaying>(context);
    if (usesTwoPanes(size)) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Expanded(child: LibraryScreen()),
          Container(width: 1, color: AppPalette.line),
          SizedBox(
            width: playerPaneWidth(size.width),
            // ステータスバーの字の色は横一列で1つ（左のライブラリに合わせて白）。右ペインの上も
            // 帯と同じ濃い青にして、右上の電池が明るい地に溶けないようにする。
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  height: MediaQuery.paddingOf(context).top,
                  color: AppPalette.heroEnd,
                ),
                Expanded(
                  child: MediaQuery.removePadding(
                    context: context,
                    removeTop: true,
                    child: const PlayerPane(isEmbedded: true),
                  ),
                ),
              ],
            ),
          ),
        ],
      );
    }
    final bottom = MediaQuery.paddingOf(context).bottom;
    final hasMiniPlayer = nowPlaying.episode != null;
    return Stack(
      children: [
        LibraryScreen(bottomInset: hasMiniPlayer ? 84 : 0),
        if (hasMiniPlayer)
          Positioned(
            left: 0,
            right: 0,
            bottom: math.max(bottom, 8) + 4,
            child: const MiniPlayer(),
          ),
      ],
    );
  }
}
