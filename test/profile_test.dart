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
  setUpAll(loadProfileFonts);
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
      expect(find.byType(Link), findsNothing);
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
    await tester.ensureVisible(find.text('View projects'));
    await advance(tester, 450);
    await tester.tap(find.text('View projects'));
    await advance(tester, 450);
    await tester.ensureVisible(find.textContaining('GitHub profile'));
    await advance(tester, 450);
    expect(find.textContaining('GitHub profile').hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Pointer tilts the panel and keeps the actions easy to hit', (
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
      expect(button.hitTestable(), findsOneWidget);
      expect((tester.getCenter(button) - before.center).distance, lessThan(10));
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

  testWidgets(
    'Card, lettering and controls share one pivot through hover and release',
    (tester) async {
      await mount(tester, const Size(1280, 720));
      final plane = find.byKey(const ValueKey('glass-plane'));
      final center = tester.getCenter(plane);
      final anchors = {
        for (final finder in [
          find.text('Abhranil Paul'),
          find.text('CREATIVE DEVELOPER'),
          find.textContaining('I build apps').first,
          find.text('View projects'),
          find.byKey(const ValueKey('project-covers')),
        ])
          finder: tester.getCenter(finder),
      };
      final pointer = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await pointer.addPointer(location: center);
      addTearDown(pointer.removePointer);
      for (final position in [
        const Offset(21, 120),
        const Offset(1260, 690),
        anchors.values.first,
        const Offset(-1, -1),
      ]) {
        await pointer.moveTo(position);
        for (final ms in [50, 100, 200, 500]) {
          await advance(tester, ms);
          final projection = tester.widget<Transform>(plane).transform;
          for (final entry in anchors.entries) {
            final expected =
                center +
                MatrixUtils.transformPoint(projection, entry.value - center);
            expect(
              (tester.getCenter(entry.key) - expected).distance,
              lessThan(.01),
            );
          }
        }
        if (position.dx > 0) {
          expect(
            (tester.getCenter(anchors.keys.first) - anchors.values.first)
                .distance,
            greaterThan(1),
          );
        }
      }
      expect(tester.getCenter(anchors.keys.first), anchors.values.first);
      expect(tester.takeException(), isNull);
    },
  );

  for (final reduce in [false, true]) {
    testWidgets(
      'Project covers share a stable hit area, reduced motion=$reduce',
      (tester) async {
        await mount(tester, const Size(1131, 1249), reduce: reduce);
        final fan = find.byKey(const ValueKey('project-covers'));
        final tiles = find.descendant(
          of: fan,
          matching: find.byType(Positioned),
        );
        expect(tiles, findsNWidgets(3));
        double span() =>
            tester.widget<Positioned>(tiles.last).left! -
            tester.widget<Positioned>(tiles.first).left!;
        final closed = span();
        final bounds = tester.getSize(fan);
        final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
        await mouse.addPointer(location: Offset.zero);
        addTearDown(mouse.removePointer);
        await mouse.moveTo(tester.getCenter(fan));
        await advance(tester, 450);
        expect(tester.getSize(fan), bounds);
        expect(span(), reduce ? equals(closed) : greaterThan(closed));
        await tester.tap(fan);
        await advance(tester, 450);
        expect(find.text('Selected projects'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets('Projects fades and lifts as one sheet on open and close', (
    tester,
  ) async {
    await mount(tester, const Size(1280, 720));
    final fade = find.byKey(const ValueKey('projects-fade'));
    double opacity() => tester.widget<FadeTransition>(fade).opacity.value;
    final title = find.text('Selected projects');
    await tester.tap(find.text('View projects'));
    await advance(tester, 150);
    expect(opacity(), inExclusiveRange(0, 1));
    final opening = tester.getRect(title);
    await advance(tester, 250);
    final open = tester.getRect(title);
    expect(opacity(), 1);
    expect(open.width, closeTo(opening.width, .01));
    expect(opening.top - open.top, inExclusiveRange(0, 20));
    await tester.tap(find.byTooltip('Close'));
    await advance(tester, 150);
    expect(opacity(), inExclusiveRange(0, 1));
    expect(tester.getRect(title).top, greaterThan(open.top));
    await advance(tester, 250);
    expect(title, findsNothing);
    expect(tester.takeException(), isNull);
  });

  for (final reduce in [false, true]) {
    testWidgets(
      'Projects respects ${reduce ? "system" : "manual"} reduced motion',
      (tester) async {
        await mount(tester, const Size(390, 844), reduce: reduce);
        if (!reduce) {
          await tester.tap(find.text('Motion'));
          await tester.pump();
        }
        await tester.tap(find.text('View projects'));
        await tester.pump();
        final fade = find.byKey(const ValueKey('projects-fade'));
        expect(tester.widget<FadeTransition>(fade).opacity.value, 1);
        await tester.tapAt(const Offset(10, 10));
        await tester.pump();
        await tester.pump();
        expect(find.text('Selected projects'), findsNothing);
      },
    );
  }
}
