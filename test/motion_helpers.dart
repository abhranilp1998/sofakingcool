import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sofakingcool/knot.dart';

// The sculpture is always moving. Advance the test clock in frame-sized
// increments so the liquid spring and the idle timer both run.
Future<void> advance(WidgetTester tester, int milliseconds) async {
  await tester.pump();
  for (int elapsed = 0; elapsed < milliseconds; elapsed += 50) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

KnotPainter renderedKnot(WidgetTester tester) {
  return tester
          .widget<CustomPaint>(
            find.descendant(
              of: find.byType(Knot),
              matching: find.byType(CustomPaint),
            ),
          )
          .painter!
      as KnotPainter;
}
