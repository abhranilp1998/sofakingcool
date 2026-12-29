import 'dart:ui' as ui;

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sofakingcool/glass.dart';
import 'package:sofakingcool/knot.dart';
import 'package:sofakingcool/landscape.dart';
import 'package:sofakingcool/sculpture.dart';

import 'motion_helpers.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final tilt = ValueNotifier(Offset.zero);
  Future<void> mount(WidgetTester tester, {bool motion = true}) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Center(
          child: SizedBox.square(
            dimension: 200,
            child: Knot(shader: null, tilt: tilt, motion: motion),
          ),
        ),
      ),
    );
    await tester.pump();
  }

  testWidgets('The panel and the local pointer independently steer the knot', (
    tester,
  ) async {
    await mount(tester);
    final initial = renderedKnot(tester);
    tilt.value = const Offset(.4, -.2);
    await advance(tester, 500);
    final pane = renderedKnot(tester);
    expect(pane.orbit, isNot(initial.orbit));
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    addTearDown(mouse.removePointer);
    final center = tester.getCenter(find.byType(Knot));
    await mouse.moveTo(center + const Offset(60, 50));
    await advance(tester, 500);
    final near = renderedKnot(tester);
    expect(near.orbit.dx, greaterThan(pane.orbit.dx));
    expect(near.orbit.dy, lessThan(pane.orbit.dy));
    expect(near.light, isNot(pane.light));
    await mouse.moveTo(Offset.zero);
    tilt.value = Offset.zero;
    await advance(tester, 500);
    expect(renderedKnot(tester).orbit, initial.orbit);
  });

  testWidgets('Crossing the knot hit area adds no sudden rotation', (
    tester,
  ) async {
    await mount(tester);
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    addTearDown(mouse.removePointer);
    final boundary = tester.getRect(find.byType(Knot)).centerLeft;
    await mouse.moveTo(boundary - const Offset(1, 0));
    await advance(tester, 350);
    final outside = renderedKnot(tester).orbit;
    await mouse.moveTo(boundary + const Offset(1, 0));
    await advance(tester, 350);
    expect((renderedKnot(tester).orbit - outside).distance, lessThan(.003));
  });

  testWidgets('Idle spin accelerates slowly and pauses while held', (
    tester,
  ) async {
    await mount(tester);
    final start = renderedKnot(tester);
    await advance(tester, 1100);
    final quiet = renderedKnot(tester);
    expect(quiet.orbit, start.orbit);
    expect(quiet.phase, isNot(start.phase));
    await advance(tester, 1600);
    final turning = renderedKnot(tester);
    expect(turning.orbit.dx, greaterThan(start.orbit.dx));
    await advance(tester, 1000);
    final beforePress = renderedKnot(tester);
    expect(beforePress.orbit.dx - turning.orbit.dx, closeTo(.157, .003));
    final touch = await tester.startGesture(
      tester.getCenter(find.byType(Knot)),
    );
    await advance(tester, 2500);
    expect(renderedKnot(tester).orbit, beforePress.orbit);
    await touch.moveBy(const Offset(60, 15));
    await touch.moveBy(const Offset(36, 15));
    await touch.up();
    await tester.pump();
    final dragged = renderedKnot(tester);
    expect(dragged.orbit.dx, greaterThan(beforePress.orbit.dx));
    await advance(tester, 1100);
    expect(renderedKnot(tester).orbit, dragged.orbit);
    await advance(tester, 1800);
    expect(renderedKnot(tester).orbit.dx, greaterThan(dragged.orbit.dx));
  });

  testWidgets('Disabling and re-enabling motion preserves the idle angle', (
    tester,
  ) async {
    await mount(tester);
    await advance(tester, 3200);
    final active = renderedKnot(tester);
    await mount(tester, motion: false);
    await advance(tester, 2000);
    final frozen = renderedKnot(tester);
    expect(frozen.orbit, active.orbit);
    expect(frozen.phase, active.phase);
    await mount(tester);
    await advance(tester, 400);
    expect(renderedKnot(tester).orbit, frozen.orbit);
    await advance(tester, 2100);
    expect(renderedKnot(tester).orbit.dx, greaterThan(frozen.orbit.dx));
  });

  testWidgets('A drag changes both axes until a tap resets the object', (
    tester,
  ) async {
    await mount(tester);
    final start = renderedKnot(tester).orbit;
    await tester.drag(find.byType(Knot), const Offset(76, 52));
    await advance(tester, 500);
    final after = renderedKnot(tester).orbit;
    expect(after.dx, greaterThan(start.dx));
    expect(after.dy, lessThan(start.dy));
    await advance(tester, 650);
    expect(renderedKnot(tester).orbit, after);
    await tester.tap(find.byType(Knot));
    await advance(tester, 500);
    expect(renderedKnot(tester).orbit, start);
  });

  testWidgets('Arrow keys rotate the focused knot and Enter restores it', (
    tester,
  ) async {
    await mount(tester);
    final start = renderedKnot(tester).orbit;
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await advance(tester, 500);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await advance(tester, 500);
    expect(renderedKnot(tester).orbit.dx, lessThan(start.dx));
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await advance(tester, 500);
    expect(renderedKnot(tester).orbit, start);
  });

  testWidgets('Motion off freezes pointer, touch and panel responses', (
    tester,
  ) async {
    await mount(tester, motion: false);
    final start = renderedKnot(tester);
    tilt.value = const Offset(-.9, .6);
    await tester.drag(find.byType(Knot), const Offset(-50, 65));
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    addTearDown(mouse.removePointer);
    await mouse.moveTo(
      tester.getTopLeft(find.byType(Knot)) + const Offset(10, 10),
    );
    await advance(tester, 500);
    expect(renderedKnot(tester).orbit, start.orbit);
    expect(renderedKnot(tester).light, start.light);
    expect(renderedKnot(tester).phase, start.phase);
    tilt.value = Offset.zero;
  });

  const sidePixels = 96;
  Future<ByteData> renderKnot(
    ui.FragmentShader? shader, {
    Sculpture? form,
    double yaw = 0,
    double phase = 0,
    Rect? imageBounds,
    bool mirror = false,
    Offset origin = Offset.zero,
  }) async {
    final recorder = ui.PictureRecorder();
    final painter = KnotPainter(
      shader: shader,
      form: form,
      orbit: Offset(yaw, 0),
      light: Offset.zero,
      pixelRatio: 1,
      phase: phase,
      projection: imageBounds == null
          ? null
          : (bounds: imageBounds, shore: 0.0, scales: const <Offset>[]),
      origin: () => origin,
      mirrorBase: mirror ? .85 : 0,
      mirrorScale: mirror ? .3 : 0,
    );
    painter.paint(Canvas(recorder), const Size.square(sidePixels * 1.0));
    final picture = recorder.endRecording();
    final image = await picture.toImage(sidePixels, sidePixels);
    final bytes = (await image.toByteData())!;
    image.dispose();
    picture.dispose();
    return bytes;
  }

  testWidgets(
    'Glass and mirror sample all four photos with the current weights',
    (tester) async {
      await tester.runAsync(() async {
        final program = await ui.FragmentProgram.fromAsset('shaders/knot.frag');
        Future<Scene> solid(int argb, Landscape landscape) async {
          final recorder = ui.PictureRecorder();
          Canvas(recorder).drawColor(Color(argb), BlendMode.src);
          final picture = recorder.endRecording();
          final image = await picture.toImage(128, 128);
          picture.dispose();
          return Scene(
            image,
            null,
            program.fragmentShader(),
            mirror: program.fragmentShader(),
            landscape: landscape,
          );
        }

        // RGB primaries and gray at unequal weights. The equivalent pre-blended
        // photograph should produce the same pixels through both ray paths.
        const form = Sculpture(.125, .375, .25, .25);
        final photos = <Landscape, Scene>{
          for (final item in Landscape.values)
            item: await solid(
              const [
                0xff800000,
                0xff008000,
                0xff000080,
                0xff808080,
              ][item.index],
              item,
            ),
        };
        final expected = await solid(0xff305040, Landscape.lake);
        try {
          final selected = photos[Landscape.harbour]!..sampleLandscapes(photos);
          for (final mirror in [false, true]) {
            Future<ByteData> render(Scene scene) => renderKnot(
              mirror ? scene.mirror : scene.knot,
              form: form,
              mirror: mirror,
              imageBounds: const Rect.fromLTWH(0, 0, 128, 128),
            );
            final reference = await render(expected);
            final actual = await render(selected);
            var covered = 0;
            var mismatched = 0;
            for (var i = 0; i < actual.lengthInBytes; i += 4) {
              if (actual.getUint8(i + 3) < 40) continue;
              covered++;
              for (var c = 0; c < 3; c++) {
                if ((actual.getUint8(i + c) - reference.getUint8(i + c)).abs() >
                    2) {
                  mismatched++;
                }
              }
            }
            expect(covered, greaterThan(1000));
            expect(
              mismatched,
              lessThan(covered * .01),
              reason: 'mirror=$mirror',
            );
          }
        } finally {
          expected.dispose();
          for (final scene in photos.values) {
            scene.dispose();
          }
        }
      });
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Transmission follows the viewport and bends across a sharp boundary',
    (tester) async {
      await tester.runAsync(() async {
        // The two halves are solid red and blue. Moving the knot between them
        // tests registration. Placing it over their seam tests actual bending.
        final recorder = ui.PictureRecorder();
        final canvas = Canvas(recorder);
        canvas.drawRect(
          const Rect.fromLTWH(0, 0, 256, 256),
          Paint()..color = const Color(0xffb01010),
        );
        canvas.drawRect(
          const Rect.fromLTWH(256, 0, 256, 256),
          Paint()..color = const Color(0xff1010b0),
        );
        final picture = recorder.endRecording();
        final backdrop = await picture.toImage(512, 256);
        picture.dispose();
        final program = await ui.FragmentProgram.fromAsset('shaders/knot.frag');
        final shader = program.fragmentShader()..setImageSampler(0, backdrop);
        final scene = Scene(backdrop, null, shader);
        try {
          expect(
            scene.imageBounds(const Size(256, 256)),
            const Rect.fromLTWH(-128, 0, 512, 256),
          );
          expect(
            scene.imageBounds(const Size(512, 160)),
            const Rect.fromLTWH(0, -48, 512, 256),
          );
          Future<ByteData> at(double x) => renderKnot(
            shader,
            imageBounds: scene.imageBounds(const Size(512, 256)),
            origin: Offset(x, 80),
          );
          final left = await at(80);
          final right = await at(336);
          final center = await at(208);
          var tracks = 0;
          var bends = 0;
          for (var i = 0; i < sidePixels * sidePixels; i++) {
            final alpha = center.getUint8(i * 4 + 3);
            if (alpha < 150 || alpha > 225) continue;
            final x = i % sidePixels;
            int redMinusBlue(ByteData bytes) =>
                bytes.getUint8(i * 4) - bytes.getUint8(i * 4 + 2);
            if (redMinusBlue(left) > 45 && redMinusBlue(right) < -45) {
              tracks++;
            }
            if ((x < 36 && redMinusBlue(center) < -45) ||
                (x > 60 && redMinusBlue(center) > 45)) {
              bends++;
            }
          }
          expect(tracks, greaterThan(1000));
          expect(bends, greaterThan(60));
        } finally {
          scene.dispose();
        }
      });
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('Two views of the actual shader have different silhouettes', (
    tester,
  ) async {
    await tester.runAsync(() async {
      final scene = await Scene.load();
      try {
        expect(scene.shader, isNotNull);
        expect(scene.knot, isNotNull);
        Future<Set<int>> silhouette(double yaw, {double phase = 0}) async {
          final bytes = await renderKnot(scene.knot, yaw: yaw, phase: phase);
          return {
            for (int i = 0; i < sidePixels * sidePixels; i++)
              if (bytes.getUint8(i * 4 + 3) > 128) i,
          };
        }

        final front = await silhouette(0);
        final side = await silhouette(1.57);
        final flowing = await silhouette(0, phase: 3.14);
        expect(front.difference(flowing).length, greaterThan(25));
        expect(front.length, inInclusiveRange(2000, 7100));
        expect(side.length, greaterThan(1000));
        expect(front.difference(side).length, greaterThan(700));
      } finally {
        scene.dispose();
      }
    });
    expect(tester.takeException(), isNull);
  });

  testWidgets('Four distinct volumes turn and blend through new silhouettes', (
    tester,
  ) async {
    await tester.runAsync(() async {
      // Hold the lighting, photograph and camera fixed. Differences in the
      // coverage mask must come from geometry, independent of theme colors.
      final scene = await Scene.load();
      try {
        Future<Set<int>> mask(Sculpture form, double yaw) async {
          final pixels = await renderKnot(scene.knot, form: form, yaw: yaw);
          final coverage = {
            for (var i = 0; i < sidePixels * sidePixels; ++i)
              if (pixels.getUint8(4 * i + 3) > 128) i,
          };
          expect(coverage.length, inInclusiveRange(750, 7100));
          expect(
            coverage.any(
              (i) =>
                  i % sidePixels == 0 ||
                  i % sidePixels == sidePixels - 1 ||
                  i < sidePixels ||
                  i >= sidePixels * (sidePixels - 1),
            ),
            isFalse,
            reason: 'The glass must not touch the edges of its paint bounds.',
          );
          return coverage;
        }

        int difference(Set<int> a, Set<int> b) =>
            a.difference(b).length + b.difference(a).length;
        final forms = Sculpture.forms;
        final fronts = [for (final form in forms) await mask(form, 0)];
        for (int i = 0; i < forms.length; i++) {
          for (var j = 0; j < i; j++) {
            expect(difference(fronts[i], fronts[j]), greaterThan(550));
          }
          final side = await mask(forms[i], 1.32);
          expect(difference(fronts[i], side), greaterThan(350));
          final next = (i + 1) % forms.length;
          final midpoint = await mask(forms[i].toward(forms[next], .5), 0);
          expect(difference(fronts[i], midpoint), greaterThan(400));
          expect(difference(fronts[next], midpoint), greaterThan(400));
          final between = await mask(forms[i].toward(forms[next], .51), 0);
          expect(difference(midpoint, between), lessThan(350));
        }
      } finally {
        scene.dispose();
      }
    });
    expect(tester.takeException(), isNull);
  });
}
