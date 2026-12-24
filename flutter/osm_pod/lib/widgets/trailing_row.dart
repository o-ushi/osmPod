import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

enum TrailingRowSlot { lead, trailing }

/// 左の中身と右の部品（スイッチ・値・ボタン）を1行に並べる。
/// 中身が折り返さずには並ばないときは、右の部品を次の行の右端へ回す。
/// 「›」のような小さな印は、回さずに横へ置く。
class TrailingRow
    extends SlottedMultiChildRenderObjectWidget<TrailingRowSlot, RenderBox> {
  const TrailingRow({super.key, required this.lead, required this.trailing});

  /// これより狭い右の部品は、次の行へ回さない。
  static const minWrappingWidth = 40.0;

  /// 並べたときの、中身と右の部品の間（中身が右の部品に触れないように）。
  static const gap = 8.0;

  /// 回したときの、中身と右の部品の間。
  static const runSpacing = 6.0;

  final Widget lead;
  final Widget trailing;

  @override
  Iterable<TrailingRowSlot> get slots => TrailingRowSlot.values;

  @override
  Widget childForSlot(TrailingRowSlot slot) => switch (slot) {
    TrailingRowSlot.lead => lead,
    TrailingRowSlot.trailing => trailing,
  };

  @override
  RenderTrailingRow createRenderObject(BuildContext context) =>
      RenderTrailingRow();
}

class RenderTrailingRow extends RenderBox
    with SlottedContainerRenderObjectMixin<TrailingRowSlot, RenderBox> {
  RenderBox get _lead => childForSlot(TrailingRowSlot.lead)!;
  RenderBox get _trailing => childForSlot(TrailingRowSlot.trailing)!;

  /// 右の部品。
  RenderBox get trailing => _trailing;

  /// 右の部品を次の行へ回したか。
  bool get isWrapped => _isWrapped;
  bool _isWrapped = false;

  bool _wraps(double width) {
    final trailing = _trailing.getMaxIntrinsicWidth(double.infinity);
    if (trailing < TrailingRow.minWrappingWidth || !width.isFinite) {
      return false;
    }
    return _lead.getMaxIntrinsicWidth(double.infinity) +
            TrailingRow.gap +
            trailing >
        width;
  }

  double _trailingWidth() => _trailing.getMaxIntrinsicWidth(double.infinity);

  /// 右の部品は、中身の幅にする（横に広がる Row も縮める）。行より広ければ行の幅まで。
  BoxConstraints _trailingConstraints(double width) =>
      BoxConstraints(maxWidth: math.min(width, _trailingWidth()));

  @override
  double computeMinIntrinsicWidth(double height) => math.max(
    _lead.getMinIntrinsicWidth(height),
    _trailing.getMinIntrinsicWidth(height),
  );

  @override
  double computeMaxIntrinsicWidth(double height) =>
      _lead.getMaxIntrinsicWidth(height) +
      TrailingRow.gap +
      _trailing.getMaxIntrinsicWidth(height);

  @override
  double computeMinIntrinsicHeight(double width) => _height(width, min: true);

  @override
  double computeMaxIntrinsicHeight(double width) => _height(width, min: false);

  double _height(double width, {required bool min}) {
    double lead(double w) =>
        min ? _lead.getMinIntrinsicHeight(w) : _lead.getMaxIntrinsicHeight(w);
    double trailing(double w) => min
        ? _trailing.getMinIntrinsicHeight(w)
        : _trailing.getMaxIntrinsicHeight(w);
    if (_wraps(width)) {
      return lead(width) + TrailingRow.runSpacing + trailing(width);
    }
    final trailingWidth = _trailingWidth();
    return math.max(
      lead(math.max(0, width - trailingWidth - TrailingRow.gap)),
      trailing(trailingWidth),
    );
  }

  @override
  Size computeDryLayout(BoxConstraints constraints) {
    final width = constraints.maxWidth;
    final trailing = _trailing.getDryLayout(_trailingConstraints(width));
    if (_wraps(width)) {
      final lead = _lead.getDryLayout(BoxConstraints(maxWidth: width));
      return constraints.constrain(
        Size(width, lead.height + TrailingRow.runSpacing + trailing.height),
      );
    }
    final lead = _lead.getDryLayout(
      BoxConstraints.tightFor(
        width: math.max(0, width - trailing.width - TrailingRow.gap),
      ),
    );
    return constraints.constrain(
      Size(width, math.max(lead.height, trailing.height)),
    );
  }

  @override
  void performLayout() {
    final width = constraints.maxWidth;
    _trailing.layout(_trailingConstraints(width), parentUsesSize: true);
    final trailing = _trailing.size;
    _isWrapped = _wraps(width);
    final leadData = _lead.parentData! as BoxParentData;
    final trailingData = _trailing.parentData! as BoxParentData;
    if (_isWrapped) {
      _lead.layout(BoxConstraints.tightFor(width: width), parentUsesSize: true);
      final lead = _lead.size;
      leadData.offset = Offset.zero;
      trailingData.offset = Offset(
        width - trailing.width,
        lead.height + TrailingRow.runSpacing,
      );
      size = constraints.constrain(
        Size(width, lead.height + TrailingRow.runSpacing + trailing.height),
      );
      return;
    }
    _lead.layout(
      BoxConstraints.tightFor(
        width: math.max(0, width - trailing.width - TrailingRow.gap),
      ),
      parentUsesSize: true,
    );
    final lead = _lead.size;
    final height = math.max(lead.height, trailing.height);
    size = constraints.constrain(Size(width, height));
    leadData.offset = Offset(0, (size.height - lead.height) / 2);
    trailingData.offset = Offset(
      width - trailing.width,
      (size.height - trailing.height) / 2,
    );
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    for (final child in [_lead, _trailing]) {
      context.paintChild(
        child,
        (child.parentData! as BoxParentData).offset + offset,
      );
    }
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    for (final child in [_trailing, _lead]) {
      final offset = (child.parentData! as BoxParentData).offset;
      final hit = result.addWithPaintOffset(
        offset: offset,
        position: position,
        hitTest: (result, transformed) =>
            child.hitTest(result, position: transformed),
      );
      if (hit) return true;
    }
    return false;
  }
}
