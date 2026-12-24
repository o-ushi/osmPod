import 'package:flutter/widgets.dart';

import '../../theme/app_palette.dart';
import '../../theme/app_text.dart';
import '../../widgets/feedback.dart';
import '../../widgets/osm_surface.dart';

/// ライブラリで掴んで動かせるもの。フォルダの見出しへ落とすと、そのフォルダへ入る。
sealed class LibraryDragItem {
  const LibraryDragItem();
}

/// 番組。[fromFolderId] から出して、落とした先へ入れる（Swift `moveShow`）。
class ShowDragItem extends LibraryDragItem {
  const ShowDragItem(this.showId, this.fromFolderId);

  final int showId;
  final int? fromFolderId;
}

/// エピソード。フォルダ直下から掴んだときは元から出す。番組の回の一覧からなら入れるだけ。
class EpisodeDragItem extends LibraryDragItem {
  const EpisodeDragItem(this.episodeId, this.fromFolderId);

  final int episodeId;
  final int? fromFolderId;
}

/// 長押しで持ち上げる。動かせばドラッグ、動かさずに離せば [onHold]（長押しメニュー）。
/// iOS の長押し（持ち上げてメニュー、そのまま動かせばドラッグ）と同じ手ざわり。
class DragOrHold extends StatefulWidget {
  const DragOrHold({
    super.key,
    required this.data,
    required this.label,
    required this.child,
    this.onHold,
  });

  final LibraryDragItem data;

  /// 持ち上げたときに指の下に出す題。
  final String label;
  final Widget child;
  final VoidCallback? onHold;

  @override
  State<DragOrHold> createState() => _DragOrHoldState();
}

class _DragOrHoldState extends State<DragOrHold> {
  double _moved = 0;

  @override
  Widget build(BuildContext context) => LongPressDraggable<LibraryDragItem>(
    data: widget.data,
    hapticFeedbackOnStart: false,
    dragAnchorStrategy: pointerDragAnchorStrategy,
    onDragStarted: () {
      _moved = 0;
      provideFeedback(context);
    },
    onDragUpdate: (d) => _moved += d.delta.distance,
    onDraggableCanceled: (_, _) {
      if (_moved < 10) widget.onHold?.call();
    },
    feedback: _DragFeedback(label: widget.label),
    childWhenDragging: Opacity(opacity: 0.45, child: widget.child),
    child: widget.child,
  );
}

class _DragFeedback extends StatelessWidget {
  const _DragFeedback({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) => Transform.translate(
    offset: const Offset(-24, -44),
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 260),
      child: OsmSurface(
        radius: 14,
        isSelected: true,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppText.subheadline.semibold.copyWith(
              color: AppPalette.primaryText,
              decoration: TextDecoration.none,
            ),
          ),
        ),
      ),
    ),
  );
}
