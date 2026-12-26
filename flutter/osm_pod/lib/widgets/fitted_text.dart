import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// 短い題やボタンの文字。2行以上になるときは、行の長さをそろえて折り返す。
/// 日本語は、助詞の後や句読点の前後など切ってよい所でだけ折り返す（「スポッ／ト」にしない）。
/// 長い説明文には使わない（段落の幅が狭くなるため）。
///
/// 画面には、折り返しの印を入れた文を描く。中に元の文の [Text] を描かずに置くので、
/// 読み上げとテストの検索は元の文のまま。
class BalancedText extends StatelessWidget {
  const BalancedText(
    this.text, {
    super.key,
    this.style,
    this.textAlign = TextAlign.start,
    this.maxLines,
    this.overflow,
  });

  final String text;
  final TextStyle? style;
  final TextAlign textAlign;
  final int? maxLines;
  final TextOverflow? overflow;

  @override
  Widget build(BuildContext context) {
    final style = DefaultTextStyle.of(context).style.merge(this.style);
    return BalancedTextLayout(
      text: lineBreakSpan(text, style),
      textScaler: MediaQuery.textScalerOf(context),
      textDirection: Directionality.of(context),
      textAlign: textAlign,
      maxLines: maxLines,
      ellipsis: overflow == TextOverflow.ellipsis ? '…' : null,
      child: Text(text, style: style, textAlign: textAlign, maxLines: maxLines),
    );
  }
}

/// [BalancedText] の中身。直接は使わない。
class BalancedTextLayout extends SingleChildRenderObjectWidget {
  const BalancedTextLayout({
    super.key,
    required this.text,
    required this.textScaler,
    required this.textDirection,
    required this.textAlign,
    required this.maxLines,
    required this.ellipsis,
    required super.child,
  });

  final TextSpan text;
  final TextScaler textScaler;
  final TextDirection textDirection;
  final TextAlign textAlign;
  final int? maxLines;
  final String? ellipsis;

  @override
  RenderBalancedText createRenderObject(BuildContext context) =>
      RenderBalancedText(this);

  @override
  void updateRenderObject(
    BuildContext context,
    RenderBalancedText renderObject,
  ) => renderObject.settings = this;
}

class RenderBalancedText extends RenderBox
    with RenderObjectWithChildMixin<RenderBox> {
  RenderBalancedText(this._settings) {
    _painter = _newPainter();
  }

  BalancedTextLayout _settings;
  late TextPainter _painter;

  set settings(BalancedTextLayout value) {
    _settings = value;
    _painter.dispose();
    _painter = _newPainter();
    markNeedsLayout();
  }

  TextPainter _newPainter() => TextPainter(
    text: _settings.text,
    textScaler: _settings.textScaler,
    textDirection: _settings.textDirection,
    textAlign: _settings.textAlign,
    maxLines: _settings.maxLines,
    ellipsis: _settings.ellipsis,
  );

  /// 行数が足りず「…」で切ったか。テスト用。
  bool get didExceedMaxLines =>
      (_painter..layout(maxWidth: _paintWidth)).didExceedMaxLines;

  /// 1行で並べたときの幅。テスト用。
  double get naturalWidth => getMaxIntrinsicWidth(double.infinity);

  /// 描いた各行の文字（折り返しの印を除く）。テスト用。
  List<String> get lines {
    _painter.layout(maxWidth: _paintWidth);
    final text = _settings.text.toPlainText();
    final starts = [
      for (final line in _painter.computeLineMetrics())
        _painter.getPositionForOffset(Offset(0, line.baseline)).offset,
      text.length,
    ];
    return [
      for (var i = 0; i + 1 < starts.length; i++)
        text
            .substring(starts[i], starts[i + 1])
            .replaceAll(RegExp('[\u200B\u2060]'), '')
            .trim(),
    ];
  }

  @override
  void dispose() {
    _painter.dispose();
    super.dispose();
  }

  /// 折り返す幅。[maxWidth] のときと同じ行数のまま、行の長さがいちばんそろう幅。
  double _balancedWidth(double maxWidth) {
    if (!maxWidth.isFinite) return maxWidth;
    // 行の長さのそろい具合（いちばん短い行 ÷ いちばん長い行）。行数が違うか、切れるなら null。
    double? score(double width, int lines) {
      _painter.layout(maxWidth: width);
      if (_painter.didExceedMaxLines) return null;
      final metrics = _painter.computeLineMetrics();
      if (metrics.length != lines) return null;
      final widths = [for (final line in metrics) line.width];
      return widths.reduce(math.min) / widths.reduce(math.max);
    }

    _painter.layout(maxWidth: maxWidth);
    final lines = _painter.computeLineMetrics().length;
    if (lines < 2 || _painter.didExceedMaxLines) return maxWidth;
    final step = math.max(
      2.0,
      _settings.textScaler.scale(_settings.text.style?.fontSize ?? 17) / 2,
    );
    var best = maxWidth;
    var bestScore = score(maxWidth, lines) ?? 0;
    // 1語（折り返せない並び）より狭くすると、語の途中で切れるので試さない。
    _painter.layout();
    final narrowest = math.max(maxWidth / lines, _painter.minIntrinsicWidth);
    for (var width = maxWidth - step; width >= narrowest; width -= step) {
      final value = score(width, lines);
      if (value != null && value > bestScore) {
        best = width;
        bestScore = value;
      }
    }
    return math.min(maxWidth, best.ceilToDouble() + 1);
  }

  /// 描く幅。大きさを測る計算が [_painter] を別の幅で配置し直すので、描く前に戻す。
  double _paintWidth = double.infinity;

  Size _layoutText(BoxConstraints constraints) {
    final width = _balancedWidth(constraints.maxWidth);
    _painter.layout(maxWidth: width);
    return constraints.constrain(_painter.size);
  }

  @override
  double computeMinIntrinsicWidth(double height) {
    _painter.layout();
    return _painter.minIntrinsicWidth;
  }

  @override
  double computeMaxIntrinsicWidth(double height) {
    _painter.layout();
    return _painter.maxIntrinsicWidth;
  }

  @override
  double computeMinIntrinsicHeight(double width) =>
      _layoutText(BoxConstraints(maxWidth: width)).height;

  @override
  double computeMaxIntrinsicHeight(double width) =>
      computeMinIntrinsicHeight(width);

  @override
  Size computeDryLayout(BoxConstraints constraints) => _layoutText(constraints);

  @override
  void performLayout() {
    size = _layoutText(constraints);
    _paintWidth = _balancedWidth(constraints.maxWidth);
    // 読み上げとテストのための元の文。描かないが、同じ場所・大きさに置く。
    child?.layout(BoxConstraints.tight(size));
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    _painter.layout(maxWidth: _paintWidth);
    final free = size.width - _painter.width;
    final ltr = _settings.textDirection == TextDirection.ltr;
    final x = switch (_settings.textAlign) {
      TextAlign.center => free / 2,
      TextAlign.right => free,
      TextAlign.end => ltr ? free : 0.0,
      TextAlign.left => 0.0,
      _ => ltr ? 0.0 : free,
    };
    _painter.paint(
      context.canvas,
      offset + Offset(x, (size.height - _painter.height) / 2),
    );
  }

  @override
  bool hitTestSelf(Offset position) => true;

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      child?.hitTest(result, position: position) ?? false;
}

/// 1行の題。入りきらなければ [minScale] まで小さくし、それでも入らなければ「…」で切る。
class ShrinkingText extends StatelessWidget {
  const ShrinkingText(
    this.text, {
    super.key,
    required this.style,
    this.minScale = 0.8,
  });

  final String text;
  final TextStyle style;
  final double minScale;

  @override
  Widget build(BuildContext context) {
    final scaler = MediaQuery.textScalerOf(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        var style = this.style;
        if (constraints.maxWidth.isFinite) {
          final painter = TextPainter(
            text: TextSpan(text: text, style: style),
            textScaler: scaler,
            textDirection: Directionality.of(context),
            maxLines: 1,
          )..layout();
          final natural = painter.width;
          painter.dispose();
          if (natural > constraints.maxWidth) {
            // 丸めで僅かにはみ出さないよう、少しだけ余計に縮める。
            final scale = math.max(minScale, constraints.maxWidth / natural);
            style = style.copyWith(fontSize: style.fontSize! * scale - 0.05);
          }
        }
        return Text(
          text,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: style,
        );
      },
    );
  }
}

/// [before] と [after] の間で折り返してよいか。空白・句読点・括弧の前後と、
/// ひらがな（助詞など）から漢字・カタカナ・英字へ変わる所と、漢字とカタカナの境目はよい。
/// 単語の途中はよくない。
bool isGoodLineBreak(String before, String after) {
  bool isSpace(String c) => c.trim().isEmpty;
  bool isHiragana(String c) {
    final code = c.codeUnitAt(0);
    return code >= 0x3041 && code <= 0x309F;
  }

  const closing = '、。，．,.・)）」』】〉》!?！？:：;；/／…';
  const opening = '(（「『【〈《';
  const small = 'ぁぃぅぇぉっゃゅょゎァィゥェォッャュョヮー';
  bool isKatakana(String c) {
    final code = c.codeUnitAt(0);
    return code >= 0x30A1 && code <= 0x30FA;
  }

  bool isKanji(String c) {
    final code = c.codeUnitAt(0);
    return code >= 0x4E00 && code <= 0x9FFF;
  }

  if (isSpace(before) || isSpace(after)) return true;
  // 漢字とカタカナの境目は、たいてい語の境目（「アプリ内｜プライバシー」）。
  if (isKanji(before) && isKatakana(after) ||
      isKatakana(before) && isKanji(after)) {
    return true;
  }
  if (closing.contains(before) || opening.contains(after)) return true;
  return isHiragana(before) &&
      !isHiragana(after) &&
      !small.contains(after) &&
      !closing.contains(after);
}

/// 日本語の文字のあいだに、折り返してよい所は U+200B、よくない所は U+2060 を入れる。
/// 英語などの空白で区切る文は、そのまま。
String markLineBreaks(String text) {
  bool isCjk(int code) =>
      code >= 0x3000 && code <= 0x30FF ||
      code >= 0x4E00 && code <= 0x9FFF ||
      code >= 0xFF00 && code <= 0xFFEF;
  bool isSurrogate(int code) => code >= 0xD800 && code <= 0xDFFF;
  final out = StringBuffer();
  for (var i = 0; i < text.length; i++) {
    if (i > 0) {
      final before = text.codeUnitAt(i - 1);
      final after = text.codeUnitAt(i);
      if ((isCjk(before) || isCjk(after)) &&
          text[i - 1].trim().isNotEmpty &&
          text[i].trim().isNotEmpty &&
          !isSurrogate(before) &&
          !isSurrogate(after)) {
        out.write(isGoodLineBreak(text[i - 1], text[i]) ? '\u200B' : '\u2060');
      }
    }
    out.write(text[i]);
  }
  return out.toString();
}

/// [markLineBreaks] で印を入れた文を、印にだけ字間をかけない [TextSpan] にする。
/// 幅ゼロの印にも字間（AppText は負の値）がかかると、行の幅が字の数だけ実際より狭く測られ、
/// 行の最後の字の右側が切れる（「再生スキップ」の「プ」の丸が欠けて「フ」に見える）。
TextSpan lineBreakSpan(String text, TextStyle style) {
  const markStyle = TextStyle(letterSpacing: 0);
  final children = <InlineSpan>[];
  final run = StringBuffer();
  void flush() {
    if (run.isEmpty) return;
    children.add(TextSpan(text: run.toString()));
    run.clear();
  }

  for (final unit in markLineBreaks(text).split('')) {
    if (unit == '\u200B' || unit == '\u2060') {
      flush();
      children.add(TextSpan(text: unit, style: markStyle));
    } else {
      run.write(unit);
    }
  }
  flush();
  return TextSpan(style: style, children: children);
}

/// 入力欄の案内文を、[maxWidth] に1行で入るものにする。
/// [candidates] を前から試し、どれも入らなければ最後のものを [minScale] まで小さくする
/// （「タイトル・番組名・概要で検索」が入らなければ「検索」、のように）。
({String text, TextStyle style}) fitPlaceholder(
  BuildContext context, {
  required List<String> candidates,
  required TextStyle style,
  required double maxWidth,
  double minScale = 0.8,
}) {
  final scaler = MediaQuery.textScalerOf(context);
  double width(String text, TextStyle style) {
    final painter = TextPainter(
      text: TextSpan(text: text, style: style),
      textScaler: scaler,
      textDirection: Directionality.of(context),
      maxLines: 1,
    )..layout();
    final w = painter.width;
    painter.dispose();
    return w;
  }

  for (final text in candidates) {
    if (width(text, style) <= maxWidth) return (text: text, style: style);
  }
  final last = candidates.last;
  final natural = width(last, style);
  final scale = math.max(minScale, maxWidth / natural);
  return (
    text: last,
    style: style.copyWith(fontSize: (style.fontSize ?? 17) * scale - 0.05),
  );
}

/// 「例：」「e.g.」のような頭の言葉を除いた文。無ければそのまま。
String withoutExamplePrefix(String text) {
  final match = RegExp(r'^(例[：:]|e\.g\.,?|Ví dụ[：:]|Vd[：:])\s*')
      .firstMatch(text);
  return match == null ? text : text.substring(match.end);
}

/// 注記などの文。短い文（40字まで）は [BalancedText] で行の長さをそろえ、
/// 最後の行に1〜2文字だけ残らないようにする。長い文は段落のまま。
Widget noteText(String text, {TextStyle? style, TextAlign? textAlign}) =>
    text.runes.length <= 40
    ? BalancedText(text, style: style, textAlign: textAlign ?? TextAlign.start)
    : Text(text, style: style, textAlign: textAlign);
