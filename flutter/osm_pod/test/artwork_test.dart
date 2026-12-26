import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:osm_pod/widgets/artwork.dart';

final _png = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==',
);

void main() {
  testWidgets('初めて読むアートワークも、届いたら表示する（記号のままにならない）', (tester) async {
    var requests = 0;
    ArtworkCache.instance.client = MockClient((_) async {
      requests++;
      return http.Response.bytes(_png, 200);
    });
    await tester.pumpWidget(
      const Directionality(
        textDirection: TextDirection.ltr,
        child: Center(
          child: ArtworkImage(
            url: 'https://example.com/first-time.jpg',
            placeholderSymbol: 'star',
            size: 60,
          ),
        ),
      ),
    );
    expect(find.byType(Image), findsNothing);
    for (var i = 0; i < 10 && find.byType(Image).evaluate().isEmpty; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump();
    }
    expect(find.byType(Image), findsOneWidget);
    expect(requests, 1);
  });
}
