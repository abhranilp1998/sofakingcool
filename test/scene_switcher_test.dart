import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/gestures.dart'
    show PointerDeviceKind, PointerScrollEvent, PointerScrollInertiaCancelEvent;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sofakingcool/glass.dart';
import 'package:sofakingcool/glass_pointer.dart';
import 'package:sofakingcool/knot.dart';
import 'package:sofakingcool/landscape.dart';
import 'package:sofakingcool/main.dart';
import 'package:sofakingcool/scene_preference.dart';
import 'package:sofakingcool/scene_switcher.dart';
import 'package:sofakingcool/sculpture.dart';
import 'package:sofakingcool/water.dart';

import 'motion_helpers.dart';

Scene sample(Landscape value) {
  final recording = ui.PictureRecorder();
  Canvas(recording).drawColor(Color(value.shadow), BlendMode.src);
  final picture = recording.endRecording();
  final image = picture.toImageSync(value == Landscape.lake ? 12 : 16, 8);
  picture.dispose();
  return Scene(image, null, null, landscape: value);
}

Future<Scene> load({required Landscape landscape}) async => sample(landscape);

Future<void> open(
  WidgetTester tester, {
  bool reduce = false,
  Size size = const Size(800, 600),
  Future<Scene> Function({required Landscape landscape}) loader = load,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      home: MediaQuery(
        data: MediaQueryData(size: size, disableAnimations: reduce),
        child: Profile(load: loader),
      ),
    ),
  );
  await advance(tester, 150);
}

Map<String, double> faces(WidgetTester tester) => {
  for (final text in tester.widgetList<Text>(find.text('Abhranil Paul')))
    text.style!.fontFamily!: text.style!.color!.a,
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  // FontLoader waits indefinitely in the web widget-test harness. Verify real
  // font metrics on the VM and run the input checks on both renderers.
  if (!kIsWeb) setUpAll(loadProfileFonts);
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('Preview links temporarily override a saved scene', () async {
    expect(await ScenePreference.read(), Landscape.lake);
    await ScenePreference.save(Landscape.harbour);
    expect(await ScenePreference.read(preview: 'aurora'), Landscape.aurora);
    expect(await ScenePreference.read(preview: 'unknown'), Landscape.harbour);
    expect(await ScenePreference.read(), Landscape.harbour);
    expect(Landscape.values.map((l) => l.display).toSet(), hasLength(4));
  });

  testWidgets('The page fades in once and the selector blends with the card', (
    tester,
  ) async {
    await open(tester);
    final entrance = find.byKey(const ValueKey('profile-entrance'));
    double pageOpacity() => tester.widget<Opacity>(entrance).opacity;
    expect(pageOpacity(), inExclusiveRange(0, 1));
    await advance(tester, 300);
    expect(pageOpacity(), 1);
    await tester.tap(find.byTooltip('Next scene'));
    await advance(tester, 450);
    expect(pageOpacity(), 1);
    final glass = tester.widget<Glass>(find.byType(Glass));
    final lens = tester.widget<GlassLens>(find.byType(GlassLens));
    expect(lens.layers, same(glass.layers));
    expect(lens.layers, hasLength(2));
  });

  testWidgets(
    'Arrows wrap, crossfade and retain the knot and its orientation',
    (tester) async {
      await open(tester);
      final knot = tester.state(find.byType(Knot));
      await tester.drag(find.byType(Knot), const Offset(48, 15));
      await advance(tester, 100);
      final pose = renderedKnot(tester).orbit;
      await tester.tap(find.byTooltip('Previous scene'));
      await advance(tester, 250);
      expect(find.text('Harbour'), findsOneWidget);
      expect(tester.state(find.byType(Knot)), same(knot));
      expect(renderedKnot(tester).orbit, pose);
      expect(find.byType(RawImage), findsNWidgets(3));
      await advance(tester, 950);
      expect(find.byType(RawImage), findsNWidgets(2));
      expect(await ScenePreference.read(), Landscape.harbour);
      await tester.tap(find.byTooltip('Next scene'));
      await advance(tester, 750);
      expect(find.text('Blue Hour'), findsOneWidget);
      expect(await ScenePreference.read(), Landscape.lake);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('Swiping through each palette respects reduced motion', (
    tester,
  ) async {
    await open(tester, reduce: true);
    expect(
      tester
          .widget<Opacity>(find.byKey(const ValueKey('profile-entrance')))
          .opacity,
      1,
    );
    for (final scene in Landscape.values) {
      final title = tester.widget<Text>(find.text('Abhranil Paul'));
      expect(title.style!.fontFamily, scene.display);
      final theme = Theme.of(tester.element(find.byType(Glass)));
      expect(theme.colorScheme.primary, Color(scene.ice));
      expect(theme.textTheme.bodyMedium!.fontFamily, scene.body);
      expect(find.byType(RawImage), findsNWidgets(2));
      expect(renderedKnot(tester).form, same(Sculpture.forms[scene.index]));
      await tester.drag(find.byType(SceneSwitcher), const Offset(-100, 0));
      await advance(tester, 100);
      expect(await ScenePreference.read(), scene.step(1));
    }
    expect(tester.takeException(), isNull);
  });

  for (final size in const [Size(390, 844), Size(1280, 720)]) {
    testWidgets('Typography and geometry follow the scene at $size', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = size;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await open(tester, size: size);
      final title = find.text('Abhranil Paul');
      final controls = tester.getRect(find.text('View projects'));
      final panel = tester.getRect(find.byType(Glass));
      final sculpture = tester.getRect(find.byType(Knot));
      final nameY = tester.getCenter(title).dy;
      for (final scene in Landscape.values) {
        await tester.tap(find.byTooltip('Next scene'));
        await advance(tester, 450);
        expect(faces(tester)[scene.display], greaterThan(.9));
        await advance(tester, 100);
        final blend = faces(tester);
        expect(blend[scene.display], closeTo(.5, .02));
        expect(blend[scene.step(1).display], closeTo(.5, .02));
        await advance(tester, 100);
        expect(faces(tester)[scene.step(1).display], greaterThan(.9));
        await advance(tester, 500);
        expect(faces(tester), {scene.step(1).display: 1.0});
        expect(tester.getRect(find.byType(Glass)), panel);
        expect(tester.getRect(find.byType(Knot)), sculpture);
        expect(tester.getRect(find.text('View projects')), controls);
        expect(tester.getCenter(title).dy, closeTo(nameY, .1));
      }
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('A second swipe preserves the current palette and typography', (
    tester,
  ) async {
    await open(tester);
    Color color() =>
        Theme.of(tester.element(find.byType(Glass))).colorScheme.primary;
    await tester.tap(find.byTooltip('Next scene'));
    await advance(tester, 600);
    final before = faces(tester);
    expect(before, hasLength(2));
    final accent = color();
    await tester.tap(find.byTooltip('Next scene'));
    await tester.pump();
    await tester.pump();
    expect(faces(tester), before);
    expect(color(), accent);
    await advance(tester, 150);
    expect(
      faces(tester),
      hasLength(1),
      reason: 'Do not hold a double exposure after a second swipe.',
    );
    await advance(tester, 1000);
    expect(faces(tester), {Landscape.canyon.display: 1.0});
    expect(color(), Color(Landscape.canyon.ice));
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'A stalled frame cannot jump through the morph or blank the title',
    (tester) async {
      await open(tester);
      await tester.tap(find.byTooltip('Next scene'));
      await advance(tester, 400);
      final before = renderedKnot(tester).form!.ribbon;
      await tester.pump(const Duration(milliseconds: 320));
      final after = renderedKnot(tester).form!.ribbon;
      expect(after - before, inExclusiveRange(0, .08));
      for (var i = 0; i < 15; i++) {
        await tester.pump(Duration(milliseconds: i == 2 ? 850 : 50));
        expect(faces(tester).values.reduce((a, b) => a + b), closeTo(1, .0001));
      }
      expect(faces(tester), {Landscape.aurora.display: 1.0});
    },
  );

  testWidgets(
    'Changing the system motion preference finishes an active morph',
    (tester) async {
      Future<void> render(bool reduce) => tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: MediaQueryData(
              size: const Size(800, 600),
              disableAnimations: reduce,
            ),
            child: Profile(load: load),
          ),
        ),
      );
      await render(false);
      await advance(tester, 200);
      await tester.tap(find.byTooltip('Next scene'));
      await advance(tester, 350);
      expect(renderedKnot(tester).form!.ribbon, inExclusiveRange(0, 1));
      await render(true);
      expect(renderedKnot(tester).form, same(Sculpture.forms[1]));
      await render(false);
      await advance(tester, 50);
      expect(renderedKnot(tester).form, same(Sculpture.forms[1]));
      expect(faces(tester), {Landscape.aurora.display: 1.0});
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('Resizing during hover keeps the glass and sculpture mounted', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(MaterialApp(home: Profile(load: load)));
    await advance(tester, 450);
    final glass = tester.state(find.byType(Glass));
    final knot = tester.state(find.byType(Knot));
    final pointer = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await pointer.addPointer(location: const Offset(118, 120));
    addTearDown(pointer.removePointer);
    await pointer.moveTo(const Offset(122, 124));
    for (final size in const [
      Size(1280, 720),
      Size(750, 620),
      Size(620, 620),
      Size(619, 620),
      Size(390, 844),
      Size(371, 720),
      Size(370, 719),
      Size(320, 568),
      Size(1024, 800),
    ]) {
      tester.view.physicalSize = size;
      await advance(tester, 550);
      expect(tester.state(find.byType(Glass)), same(glass));
      expect(tester.state(find.byType(Knot)), same(knot));
      final matrix = tester
          .widget<Transform>(find.byKey(const ValueKey('glass-plane')))
          .transform;
      expect(
        matrix.getTranslation().x,
        closeTo(5 * (244 / size.width - 1), .01),
      );
      expect(find.text('View projects').hitTestable(), findsOneWidget);
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('A slow earlier load cannot replace the latest choice', (
    tester,
  ) async {
    final slow = Completer<Scene>();
    await open(
      tester,
      loader: ({required landscape}) => landscape == Landscape.aurora
          ? slow.future
          : load(landscape: landscape),
    );
    await tester.tap(find.byTooltip('Next scene'));
    await advance(tester, 50);
    await tester.tap(find.byTooltip('Next scene'));
    await advance(tester, 150);
    slow.complete(sample(Landscape.aurora));
    await advance(tester, 800);
    expect(
      tester.widget<Glass>(find.byType(Glass)).scene!.landscape,
      Landscape.canyon,
    );
    expect(await ScenePreference.read(), Landscape.canyon);
    expect(tester.takeException(), isNull);
  });

  for (final size in const [
    Size(320, 568),
    Size(390, 844),
    Size(667, 375),
    Size(800, 600),
    Size(844, 390),
    Size(1131, 1249),
  ]) {
    testWidgets('Dial straddles the card edge and every stop works at $size', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = size;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await open(tester, size: size);
      final panel = tester.getRect(find.byType(Glass));
      final lens = tester.getRect(find.byType(GlassLens));
      final dial = tester.getRect(find.byType(SceneSwitcher));
      expect(lens.overlaps(panel), isTrue);
      expect(dial.overlaps(tester.getRect(find.byType(Knot))), isFalse);
      expect(dial.right, lessThanOrEqualTo(size.width));
      expect(
        dial.top,
        greaterThan(tester.getBottomLeft(find.text('SofaKingCool')).dy),
      );
      if (size.width >= 667) {
        expect(lens.center.dx, closeTo(panel.right, 14));
        expect(
          tester.getBottomRight(find.text('View projects')).dy,
          lessThan(size.height),
        );
        expect(lens.center.dy, closeTo(panel.center.dy, .1));
        final hint = find.textContaining('Move anywhere');
        expect(tester.getBottomRight(hint).dy, lessThanOrEqualTo(size.height));
      } else {
        expect(lens.center.dx, closeTo(panel.center.dx, .1));
        expect(lens.center.dy, lessThan(panel.top));
      }
      for (final value in Landscape.values.reversed) {
        final target = find.bySemanticsLabel('Switch to ${value.title}');
        expect(tester.getSize(target).shortestSide, greaterThanOrEqualTo(44));
        await tester.tap(target);
        await advance(tester, 100);
        expect(await ScenePreference.read(), value);
      }
      await tester.tap(find.byType(GlassLens));
      await advance(tester, 100);
      expect(await ScenePreference.read(), Landscape.aurora);
      if (size.width == 1131) {
        await tester.drag(find.byType(GlassLens), const Offset(0, -80));
        await advance(tester, 100);
        expect(await ScenePreference.read(), Landscape.canyon);
      }
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets(
    'Hover previews a landscape without changing the page or saving it',
    (tester) async {
      await open(tester);
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: Offset.zero);
      addTearDown(mouse.removePointer);
      final destination = find.bySemanticsLabel('Switch to Harbour');
      await mouse.moveTo(tester.getCenter(destination));
      await advance(tester, 250);
      expect(find.text('Harbour'), findsOneWidget);
      expect(
        tester.widget<Glass>(find.byType(Glass)).scene!.landscape,
        Landscape.lake,
      );
      expect(await ScenePreference.read(), Landscape.lake);
      await mouse.moveTo(const Offset(10, 10));
      await advance(tester, 250);
      expect(find.text('Blue Hour'), findsOneWidget);
      expect(find.text('Harbour'), findsNothing);
    },
  );

  for (final size in const [
    Size(800, 1280),
    Size(1280, 800),
    Size(712, 1138),
  ]) {
    testWidgets('Tablet pen previews, selects and exits at $size', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 2;
      tester.view.physicalSize = size * 2;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await open(tester, size: size);
      final panel = tester.getRect(find.byType(Glass));
      final dial = tester.getRect(find.byType(SceneSwitcher));
      final lens = tester.getRect(find.byType(GlassLens));
      final pointer =
          tester.widget<Glass>(find.byType(Glass)).pointer as GlassPointer;
      expect(panel.overlaps(lens), isTrue);
      expect(dial.overlaps(tester.getRect(find.byType(Knot))), isFalse);
      expect(panel.bottom, lessThan(size.height));
      expect(dial.right, lessThan(size.width));
      if (size.height > size.width) {
        expect(lens.center.dx, closeTo(panel.center.dx, .1));
        expect(lens.center.dy, lessThan(panel.top));
      } else {
        expect(lens.center.dx, closeTo(panel.right, 12));
      }
      final pen = await tester.createGesture(kind: PointerDeviceKind.stylus);
      await pen.addPointer(location: const Offset(8, 8));
      addTearDown(pen.removePointer);
      final target = tester.getCenter(
        find.bySemanticsLabel('Switch to Canyon'),
      );
      await pen.moveTo(target);
      await advance(tester, 350);
      expect(find.text('Canyon'), findsOneWidget);
      expect(await ScenePreference.read(), Landscape.lake);
      expect(pointer.value, target);
      await pen.down(target);
      await pen.up();
      await advance(tester, 1250);
      expect(await ScenePreference.read(), Landscape.canyon);
      expect(pointer.value, target);
      await pen.moveTo(
        tester.getCenter(find.bySemanticsLabel('Switch to Aurora')),
      );
      await advance(tester, 350);
      expect(find.text('Aurora'), findsOneWidget);
      // The web browser can report proximity loss at the final hover point.
      pointer.endPenHover();
      await advance(tester, 650);
      expect(pointer.value, isNull);
      expect(find.text('Canyon'), findsOneWidget);
      expect(find.text('Aurora'), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets(
    'The glass follows a hovering pen through contact and sculpture drag',
    (tester) async {
      await open(tester);
      final pointer = tester.widget<Glass>(find.byType(Glass)).pointer;
      final pen = await tester.createGesture(kind: PointerDeviceKind.stylus);
      await pen.addPointer(location: Offset.zero);
      await pen.moveTo(const Offset(740, 70));
      await advance(tester, 500);
      final transform = tester.widget<Transform>(
        find.byKey(const ValueKey('glass-plane')),
      );
      expect(transform.transform.getTranslation().x, greaterThan(3));
      final center = tester.getCenter(find.byType(Knot));
      await pen.moveTo(center);
      await advance(tester, 500);
      final orbit = renderedKnot(tester).orbit;
      await pen.down(center);
      await pen.moveBy(const Offset(32, 0));
      await pen.moveBy(const Offset(46, 0));
      await pen.up();
      await advance(tester, 400);
      expect(renderedKnot(tester).orbit.dx, greaterThan(orbit.dx + .4));
      expect(pointer.value, center + const Offset(78, 0));
      await pen.removePointer();
      await advance(tester, 700);
      expect(pointer.value, isNull);
      expect(
        tester
            .widget<Transform>(find.byKey(const ValueKey('glass-plane')))
            .transform
            .isIdentity(),
        isTrue,
      );
      final finger = await tester.startGesture(const Offset(400, 40));
      expect(pointer.value, const Offset(400, 40));
      await finger.up();
      expect(pointer.value, isNull);
    },
  );

  testWidgets('Keyboard arrows change scenes when the lens has focus', (
    tester,
  ) async {
    await open(tester);
    // Motion is now the only control in the header.
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await advance(tester, 750);
    expect(find.text('Aurora'), findsOneWidget);
    expect(await ScenePreference.read(), Landscape.aurora);
  });

  testWidgets('Wheel stays local to the dial on a scrollable phone', (
    tester,
  ) async {
    const size = Size(320, 490);
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await open(tester, size: size, reduce: true);
    final dial = find.byType(SceneSwitcher);
    final page = tester.widget<SceneSwitcher>(dial).scroll;
    expect(page.position.maxScrollExtent, greaterThan(0));
    Future<void> send(Offset at) async {
      await tester.sendEventToBinding(
        PointerScrollEvent(position: at, scrollDelta: const Offset(0, 80)),
      );
      await advance(tester, 200);
    }

    await send(tester.getCenter(dial));
    expect(page.offset, 0);
    expect(await ScenePreference.read(), Landscape.aurora);
    await send(const Offset(25, 345));
    expect(page.offset, greaterThan(0));
    expect(await ScenePreference.read(), Landscape.aurora);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'Wheel accumulates a flick once, absorbs momentum and accepts reversal',
    (tester) async {
      await open(tester);
      final dial = find.byType(SceneSwitcher);
      final center = tester.getCenter(dial);
      Landscape current() => tester.widget<SceneSwitcher>(dial).selection;
      Future<void> wheel(double y, int ms, {double x = 0, Offset? at}) async {
        await tester.sendEventToBinding(
          PointerScrollEvent(
            timeStamp: Duration(milliseconds: ms),
            position: at ?? center,
            scrollDelta: Offset(x, y),
          ),
        );
        await tester.pump();
      }

      await wheel(90, 10, at: const Offset(56, 54));
      await wheel(7, 30);
      await wheel(13, 44);
      expect(current(), Landscape.lake);
      await wheel(23, 60);
      expect(current(), Landscape.aurora);
      for (final (i, delta) in [
        88.0,
        70.0,
        42.0,
        32.0,
        19.0,
        11.0,
        5.0,
        2.0,
      ].indexed) {
        await wheel(delta, 75 + i * 14);
        expect(current(), Landscape.aurora);
      }
      await wheel(0, 195, x: -42);
      expect(current(), Landscape.lake);
      await wheel(-100, 400);
      expect(current(), Landscape.harbour);
      await wheel(-100, 490);
      expect(current(), Landscape.canyon);
      await tester.sendEventToBinding(
        PointerScrollInertiaCancelEvent(position: center),
      );
      await wheel(-100, 500);
      expect(current(), Landscape.aurora);
      await advance(tester, 1200);
      expect(await ScenePreference.read(), Landscape.aurora);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('Hover and selection share a pending photo request', (
    tester,
  ) async {
    final pending = Completer<Scene>();
    var count = 0;
    await open(
      tester,
      loader: ({required landscape}) {
        if (landscape == Landscape.canyon) {
          count++;
          return pending.future;
        }
        return load(landscape: landscape);
      },
    );
    final stop = find.bySemanticsLabel('Switch to Canyon');
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    addTearDown(mouse.removePointer);
    await mouse.moveTo(tester.getCenter(stop));
    await advance(tester, 200);
    expect(count, 1);
    expect(await ScenePreference.read(), Landscape.lake);
    await tester.tap(stop);
    await advance(tester, 250);
    expect(count, 1);
    expect(renderedKnot(tester).form, same(Sculpture.forms[0]));
    pending.complete(sample(Landscape.canyon));
    await advance(tester, 1200);
    expect(await ScenePreference.read(), Landscape.canyon);
    expect(renderedKnot(tester).form, same(Sculpture.forms[2]));
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'Returning to a pending landscape shares the decode and wins the race',
    (tester) async {
      final b = Completer<Scene>();
      final c = Completer<Scene>();
      int loads = 0;
      await open(
        tester,
        loader: ({required landscape}) {
          if (landscape == Landscape.aurora) {
            loads++;
            return b.future;
          }
          if (landscape == Landscape.canyon) return c.future;
          return load(landscape: landscape);
        },
      );
      for (final action in ['Next scene', 'Next scene', 'Previous scene']) {
        await tester.tap(find.byTooltip(action));
        await advance(tester, 50);
      }
      expect(loads, 1);
      b.complete(sample(Landscape.aurora));
      await advance(tester, 500);
      c.complete(sample(Landscape.canyon));
      await advance(tester, 800);
      expect(await ScenePreference.read(), Landscape.aurora);
      expect(renderedKnot(tester).form, same(Sculpture.forms[1]));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('A second swipe starts at the current volume', (tester) async {
    await open(tester);
    await tester.tap(find.byTooltip('Next scene'));
    await advance(tester, 550);
    final half = renderedKnot(tester).form!;
    final before = renderedKnot(tester).projection!;
    expect(before.scales[0].dx, greaterThan(1));
    expect(before.scales[1].dx, lessThan(1));
    expect(half.knot, closeTo(.5, .05));
    expect(half.ribbon, closeTo(.5, .05));
    expect(half.stones, 0);
    // The new gesture must not snap the surface or background to an endpoint.
    await tester.tap(find.byTooltip('Next scene'));
    await advance(tester, 50);
    final restart = renderedKnot(tester).form!;
    final after = renderedKnot(tester).projection!;
    expect(after.bounds.width, closeTo(before.bounds.width, 1.5));
    expect(after.shore, closeTo(before.shore, .002));
    for (var i = 0; i < 2; i++) {
      expect(after.scales[i].dx, closeTo(before.scales[i].dx, .002));
    }
    expect(restart.knot, closeTo(half.knot, .05));
    expect(restart.ribbon, closeTo(half.ribbon, .05));
    final layers = tester.widget<Glass>(find.byType(Glass)).layers;
    expect(layers, hasLength(3));
    expect(layers[1].opacity, closeTo(.5, .05));
    await advance(tester, 1100);
    expect(renderedKnot(tester).form, same(Sculpture.forms[2]));
    expect(await ScenePreference.read(), Landscape.canyon);
    expect(tester.takeException(), isNull);
  });

  for (final reduce in [false, true]) {
    testWidgets(
      'Card reflection appears after a delayed first load, reduce=$reduce',
      (tester) async {
        final loaded = Completer<Scene>();
        await open(
          tester,
          reduce: reduce,
          loader: ({required landscape}) => loaded.future,
        );
        await advance(tester, 550);
        // The page and its text are already painted when the photo arrives.
        final lake = (await tester.runAsync(() => Scene.load()))!;
        expect(lake.cardMirror, isNotNull);
        loaded.complete(lake);
        await advance(tester, 150);
        final reflection = tester
            .widgetList<CustomPaint>(find.byType(CustomPaint))
            .map((widget) => widget.painter)
            .whereType<WaterPainter>()
            .singleWhere((painter) => painter.pass == WaterPass.reflection);
        expect(lake.frame.value, isNotNull);
        const size = Size(800, 600);
        final surface = reflection.card!.geometry(size, 405)!;
        final bottom = tester.getBottomLeft(find.byType(Glass)).dy;
        expect(surface.axis, greaterThan(bottom));
        Future<ByteData> mirror() async {
          final recorder = ui.PictureRecorder();
          reflection.paint(Canvas(recorder), size);
          final picture = recorder.endRecording();
          final image = await picture.toImage(800, 600);
          final pixels = (await image.toByteData())!;
          image.dispose();
          picture.dispose();
          return pixels;
        }

        final first = (await tester.runAsync(mirror))!;
        await advance(tester, 350);
        final next = (await tester.runAsync(mirror))!;
        // Only inspect the left half. A sculpture-only reflection would
        // leave this entire strip transparent.
        int marked = 0, changed = 0, above = 0;
        for (var y = 0; y < 600; y++) {
          for (var x = 80; x < 380; x++) {
            final i = (y * 800 + x) * 4;
            if (first.getUint8(i + 3) > 15) {
              if (y < bottom) above++;
              marked++;
            }
            if ((first.getUint8(i) - next.getUint8(i)).abs() > 5) changed++;
          }
        }
        expect(above, 0);
        expect(marked, greaterThan(5000));
        if (reduce) {
          expect(changed, 0);
        } else {
          expect(changed, greaterThan(500));
        }
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets('The live water and glass receive the same evolving surface', (
    tester,
  ) async {
    final lake = await tester.runAsync(() => Scene.load());
    final aurora = await tester.runAsync(
      () => Scene.load(landscape: Landscape.aurora),
    );
    await open(
      tester,
      loader: ({required landscape}) async =>
          landscape == Landscape.lake ? lake! : aurora!,
    );
    await tester.tap(find.byTooltip('Next scene'));
    for (final delay in [250, 300, 300, 350]) {
      await advance(tester, delay);
      final reflection = tester
          .widgetList<CustomPaint>(find.byType(CustomPaint))
          .map((w) => w.painter)
          .whereType<WaterPainter>()
          .singleWhere((p) => p.pass == WaterPass.reflection);
      final glass = renderedKnot(tester);
      expect(reflection.form, same(glass.form));
      expect(reflection.projection, glass.projection);
      expect(reflection.scene.frame.value!.orbit, glass.orbit);
    }
    expect(tester.takeException(), isNull);
  });
}
