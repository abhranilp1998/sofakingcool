import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sofakingcool/glass.dart';
import 'package:sofakingcool/main.dart';
import 'package:sofakingcool/landscape.dart';
import 'package:url_launcher/link.dart';

import 'motion_helpers.dart';

Future<void> mount(
  WidgetTester tester,
  Size size, {
  bool reduce = false,
  double scale = 1,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    MaterialApp(
      theme: Landscape.lake.theme,
      home: MediaQuery(
        data: MediaQueryData(
          size: size,
          disableAnimations: reduce,
          textScaler: TextScaler.linear(scale),
        ),
        child: const Profile(),
      ),
    ),
  );
  await advance(tester, 450);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    // The test runner's default square glyphs can push the lower corner
    // outside the viewport. Match the font metrics used by the web build.
    for (final family in ['Inter', 'Outfit']) {
      final font = FontLoader(family);
      font.addFont(rootBundle.load('assets/${family.toLowerCase()}.ttf'));
      await font.load();
    }
  });
  for (final size in const [
    Size(320, 568),
    Size(390, 844),
    Size(620, 760),
    Size(844, 390),
    Size(1280, 720),
    Size(1131, 1249),
  ]) {
    testWidgets('View projects, inspect links and dismiss at $size', (
      tester,
    ) async {
      await mount(tester, size);
      expect(tester.takeException(), isNull);
      final button = find.text('View projects');
      await tester.ensureVisible(button);
      await advance(tester, 450);
      await tester.tap(button);
      await advance(tester, 450);
      expect(find.text('Selected projects'), findsOneWidget);
      final links = tester
          .widgetList<Link>(find.byType(Link))
          .map((w) => w.uri.toString());
      expect(
        links,
        containsAll([
          'https://github.com/abhranilp1998',
          'https://abhranilp1998.github.io/kal-route/',
          'https://abhranilp1998.github.io/moonwake-play/',
          'https://abhranilp1998.github.io/Planetory/',
        ]),
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await advance(tester, 450);
      expect(find.text('Selected projects'), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('Text at 200 percent remains scrollable', (tester) async {
    await mount(tester, const Size(320, 568), scale: 2);
    await tester.ensureVisible(find.text('GitHub'));
    await advance(tester, 450);
    expect(find.text('GitHub').hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Pointer lights and tilts the panel without moving actions', (
    tester,
  ) async {
    await mount(tester, const Size(1280, 720));
    final rect = tester.getRect(find.byType(Glass));
    final button = find.text('View projects');
    final before = tester.getRect(button);
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    addTearDown(mouse.removePointer);
    final surface = find
        .descendant(of: find.byType(Glass), matching: find.byType(Transform))
        .first;
    final origin = tester.widget<Transform>(surface).transform.clone();
    for (final location in [
      rect.topLeft + const Offset(12, 16),
      rect.bottomRight - const Offset(16, 16),
      before.center,
    ]) {
      await mouse.moveTo(location);
      await advance(tester, 450);
      expect(tester.getRect(button), before);
      expect(
        tester.widget<Transform>(surface).transform,
        isNot(equals(origin)),
        reason: "Pointer $location on $rect with button $before",
      );
    }
    await mouse.moveTo(const Offset(-1, -1));
    await advance(tester, 1500);
    expect(tester.widget<Transform>(surface).transform, equals(origin));
    await tester.tap(find.text('Motion'));
    await advance(tester, 450);
    expect(tester.widget<Glass>(find.byType(Glass)).motion, isFalse);
    await mouse.moveTo(rect.topLeft + const Offset(25, 25));
    await advance(tester, 450);
    expect(tester.widget<Transform>(surface).transform, equals(origin));
  });

  testWidgets('Both screen corners steer the sculpture outside the glass', (
    tester,
  ) async {
    await mount(tester, const Size(1280, 720));
    final rect = tester.getRect(find.byType(Glass));
    final origin = renderedKnot(tester);
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    const left = Offset(4, 8);
    const right = Offset(1270, 702);
    expect(rect.contains(left) || rect.contains(right), isFalse);
    await mouse.addPointer(location: left);
    addTearDown(mouse.removePointer);
    await mouse.moveTo(left + const Offset(2, 1));
    await advance(tester, 850);
    final first = renderedKnot(tester);
    expect(first.orbit.dx, lessThan(origin.orbit.dx - .5));
    expect(first.orbit.dy, greaterThan(origin.orbit.dy + .5));
    await mouse.moveTo(right);
    await advance(tester, 200);
    expect(renderedKnot(tester).energy, greaterThan(.2));
    await advance(tester, 700);
    final last = renderedKnot(tester);
    expect(last.orbit.dx, greaterThan(origin.orbit.dx + .5));
    expect(last.orbit.dy, lessThan(origin.orbit.dy - .5));
    expect(last.light.dx, greaterThan(first.light.dx));
    await mouse.moveTo(const Offset(-1, -1));
    await advance(tester, 1500);
    expect(renderedKnot(tester).orbit, origin.orbit);
    await advance(tester, 2000);
    expect(renderedKnot(tester).orbit.dx, greaterThan(origin.orbit.dx));
  });

  testWidgets('Touch tilts and releases back to center', (tester) async {
    await mount(tester, const Size(390, 844));
    final rect = tester.getRect(find.byType(Glass));
    final surface = find
        .descendant(of: find.byType(Glass), matching: find.byType(Transform))
        .first;
    final touch = await tester.startGesture(
      rect.topLeft + const Offset(40, 55),
    );
    await advance(tester, 450);
    expect(tester.widget<Transform>(surface).transform.isIdentity(), isFalse);
    await touch.up();
    await advance(tester, 1500);
    expect(tester.widget<Transform>(surface).transform.isIdentity(), isTrue);
  });

  testWidgets('Reduced motion suppresses tilt and its hint', (tester) async {
    await mount(tester, const Size(390, 844), reduce: true);
    expect(tester.widget<Glass>(find.byType(Glass)).motion, isFalse);
    final still = renderedKnot(tester);
    await advance(tester, 3000);
    expect(renderedKnot(tester).phase, still.phase);
    expect(renderedKnot(tester).orbit, still.orbit);
    expect(find.text('Motion'), findsNothing);
    expect(find.textContaining('tilt'), findsNothing);
    expect(find.text('View projects'), findsOneWidget);
  });
}
