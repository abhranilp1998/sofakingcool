import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sofakingcool/knot.dart';

// Use the real type metrics when checking wrapping and card geometry.
Future<void> loadProfileFonts() async {
  for (final entry in const {
    'Inter': 'inter',
    'Outfit': 'outfit',
    'Raleway': 'Raleway-SemiBold',
    'Rubik': 'Rubik-Regular',
    'Merriweather': 'Merriweather-Regular',
    'Libre Franklin': 'LibreFranklin-Bold',
  }.entries) {
    final font = FontLoader(entry.key);
    font.addFont(rootBundle.load('assets/${entry.value}.ttf'));
    await font.load();
  }
}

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
