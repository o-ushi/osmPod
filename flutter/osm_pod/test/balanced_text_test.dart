import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:osm_pod/widgets/fitted_text.dart';

void main() {
  // 幅ゼロの折り返しの印にも負の字間がかかると、行が実際より狭く測られ、最後の字の右が切れる
  // （「再生スキップ」の「プ」の丸が欠けて「フ」に見えた）。
  testWidgets('折り返しの印を入れても、1行の幅は元の文と同じ（負の字間でも）', (tester) async {
    const style = TextStyle(fontSize: 17, letterSpacing: -0.43);
    for (final text in ['再生スキップ', 'シェイクで巻き戻す時間', '別のエピソードを自動再生する']) {
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: Center(child: BalancedText(text, style: style)),
        ),
      );
      final box = tester.renderObject<RenderBalancedText>(
        find.byType(BalancedTextLayout),
      );
      final plain = TextPainter(
        text: TextSpan(text: text, style: style),
        textDirection: TextDirection.ltr,
      )..layout();
      expect(box.naturalWidth, closeTo(plain.width, 0.01), reason: text);
      expect(box.size.width, closeTo(plain.width, 0.01), reason: text);
      plain.dispose();
    }
  });
}
