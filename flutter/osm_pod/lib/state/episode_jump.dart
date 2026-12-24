import 'package:flutter/widgets.dart';

import 'notifier_scope.dart';

/// 長い一覧（10件以上）を開いているあいだ、下に「先頭へ」「再生中へ」「末尾へ」を出す
/// （Swift `EpisodeListJumpCoordinator` / `EpisodeListFloatingJumpBar`）。最後に開いた一覧が対象。
/// 「再生中へ」は、その一覧に今のエピソードがあるときだけ出す。
/// Swift はエピソードの一覧だけだった。Flutter 版は、子フォルダと番組が10件以上並んだフォルダも対象にする
/// （利用者の指示。フォルダの中身が長いと飛ぶ手段が無かったため）。
class EpisodeJump extends ChangeNotifier {
  static const threshold = 10;

  final _contexts = <String, EpisodeJumpContext>{};
  final _order = <String>[];

  /// 行の位置を知るための鍵（一覧ごと・行ごと）。行はエピソードなら audioURL、フォルダの中身なら
  /// `folder:id` などの文字列。同じ回が二つの一覧に出ることがある（お気に入りのショートカットなど）ので、
  /// 一覧の id も鍵に入れる。
  final _rowKeys = <(String, String), GlobalKey>{};

  EpisodeJumpContext? get active =>
      _order.isEmpty ? null : _contexts[_order.last];

  GlobalKey keyFor(String listId, String rowKey) =>
      _rowKeys.putIfAbsent((listId, rowKey), GlobalKey.new);

  void register(EpisodeJumpContext context) {
    final old = _contexts[context.id];
    _contexts[context.id] = context;
    if (old == null) {
      _order
        ..remove(context.id)
        ..add(context.id);
    }
    if (old != context) _schedule();
  }

  void unregister(String id) {
    if (_contexts.remove(id) == null) return;
    _order.remove(id);
    _rowKeys.removeWhere((k, _) => k.$1 == id);
    _schedule();
  }

  /// 作り直しの最中に呼ばれるので、知らせるのは次のフレーム。
  void _schedule() {
    WidgetsBinding.instance.addPostFrameCallback((_) => notifyListeners());
  }

  /// その行までスクロールする。見えていなければ何もしない（一覧は開いているので、通常は作られている）。
  void jumpTo(String rowKey) {
    final id = active?.id;
    if (id == null) return;
    final context = _rowKeys[(id, rowKey)]?.currentContext;
    if (context == null) return;
    Scrollable.ensureVisible(
      context,
      alignment: 0.5,
      duration: const Duration(milliseconds: 350),
      curve: Curves.easeInOut,
    );
  }
}

@immutable
class EpisodeJumpContext {
  const EpisodeJumpContext({
    required this.id,
    required this.topKey,
    required this.bottomKey,
    this.audioURLs = const {},
  });

  final String id;
  final String topKey;
  final String bottomKey;

  /// 一覧にあるエピソード（「再生中へ」を出すか決める）。フォルダの中身では空。
  final Set<String> audioURLs;

  @override
  bool operator ==(Object other) =>
      other is EpisodeJumpContext &&
      other.id == id &&
      other.topKey == topKey &&
      other.bottomKey == bottomKey &&
      other.audioURLs.length == audioURLs.length;

  @override
  int get hashCode => Object.hash(id, topKey, bottomKey, audioURLs.length);
}

/// 一覧を [EpisodeJump] に載せる・外す（エピソードの一覧とフォルダの中身で共通）。
/// [rowKeys] が [EpisodeJump.threshold] 件以上のあいだだけ載せ、画面から消えたら外す。
class JumpListRegistration extends StatefulWidget {
  const JumpListRegistration({
    super.key,
    required this.id,
    required this.rowKeys,
    this.audioURLs = const {},
    required this.child,
  });

  final String id;
  final List<String> rowKeys;
  final Set<String> audioURLs;
  final Widget child;

  /// 行に付ける鍵。短い一覧では付けない。
  static GlobalKey? keyOf(
    BuildContext context,
    String listId,
    int rowCount,
    String rowKey,
  ) => rowCount < EpisodeJump.threshold
      ? null
      : NotifierScope.read<EpisodeJump>(context).keyFor(listId, rowKey);

  @override
  State<JumpListRegistration> createState() => _JumpListRegistrationState();
}

class _JumpListRegistrationState extends State<JumpListRegistration> {
  EpisodeJump? _jump;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _jump = NotifierScope.read<EpisodeJump>(context);
    _sync();
  }

  @override
  void didUpdateWidget(JumpListRegistration old) {
    super.didUpdateWidget(old);
    if (old.id != widget.id) _jump?.unregister(old.id);
    _sync();
  }

  @override
  void dispose() {
    _jump?.unregister(widget.id);
    super.dispose();
  }

  void _sync() {
    final rows = widget.rowKeys;
    if (rows.length < EpisodeJump.threshold) {
      _jump?.unregister(widget.id);
      return;
    }
    _jump?.register(
      EpisodeJumpContext(
        id: widget.id,
        topKey: rows.first,
        bottomKey: rows.last,
        audioURLs: widget.audioURLs,
      ),
    );
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
