import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sofakingcool/glass.dart';
import 'package:sofakingcool/glass_control.dart';

import 'motion_helpers.dart';

void main() {
  testWidgets(
    'An elevated button leans toward either edge and presses down without moving its hit area',
    (tester) async {
      var taps = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: Center(
            child: GlassControl(
              motion: true,
              child: SizedBox(
                width: 200,
                height: 56,
                child: TextButton(
                  onPressed: () => taps++,
                  child: const Text('Open'),
                ),
              ),
            ),
          ),
        ),
      );
      final control = find.byType(GlassControl);
      final rect = tester.getRect(control);
      final transform = find
          .descendant(of: control, matching: find.byType(Transform))
          .first;
      Matrix4 surface() => tester.widget<Transform>(transform).transform;
      expect(surface().isIdentity(), isTrue);
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: Offset.zero);
      addTearDown(mouse.removePointer);
      await mouse.moveTo(rect.centerLeft + const Offset(20, 0));
      await advance(tester, 100);
      final rising = surface().getTranslation().y;
      expect(rising, inExclusiveRange(-3.6, 0));
      await advance(tester, 500);
      expect(surface().getTranslation().y, lessThan(rising));
      expect(surface().getTranslation().x, lessThan(-1));
      final right = rect.centerRight - const Offset(20, 0);
      await mouse.moveTo(right);
      await advance(tester, 500);
      expect(surface().getTranslation().x, greaterThan(1));
      expect(tester.getRect(control), rect);
      expect(tester.widget<Transform>(transform).transformHitTests, isFalse);
      await mouse.down(right);
      await advance(tester, 150);
      expect(surface().getTranslation().y, greaterThan(1));
      await mouse.up();
      await advance(tester, 350);
      expect(taps, 1);
      await mouse.moveTo(Offset.zero);
      await advance(tester, 650);
      expect(surface().isIdentity(), isTrue);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'The light follows the pointer before the glass settles and fades on exit',
    (tester) async {
      final pointer = ValueNotifier<Offset?>(null);
      final scroll = ScrollController();
      addTearDown(pointer.dispose);
      addTearDown(scroll.dispose);
      late ValueListenable<GlassLight> light;
      late ValueListenable<Offset> tilt;
      await tester.pumpWidget(
        MaterialApp(
          home: Center(
            child: Glass(
              pointer: pointer,
              scene: null,
              motion: true,
              scroll: scroll,
              builder: (angle, illumination) {
                tilt = angle;
                light = illumination;
                return const SizedBox(width: 540, height: 300);
              },
            ),
          ),
        ),
      );
      final center = tester.getCenter(find.byType(Glass));
      pointer.value = center;
      await advance(tester, 700);
      expect(light.value.position, center);
      expect(light.value.power, 1);
      pointer.value = center + const Offset(180, 0);
      await advance(tester, 50);
      expect((light.value.position - center).dx, greaterThan(130));
      expect(tilt.value.dx, inExclusiveRange(0, .25));
      await advance(tester, 800);
      expect(light.value.position, pointer.value);
      expect(tilt.value.dx, closeTo(.45, .001));
      pointer.value = null;
      await advance(tester, 100);
      expect(light.value.power, inExclusiveRange(0, 1));
      await advance(tester, 850);
      expect(light.value.power, 0);
      expect(tilt.value, Offset.zero);
      expect(tester.hasRunningAnimations, isFalse);
    },
  );

  testWidgets('Disabling motion while hovered cancels a control lift', (
    tester,
  ) async {
    Widget panel(bool motion) => MaterialApp(
      home: Center(
        child: GlassControl(
          motion: motion,
          child: const SizedBox(width: 120, height: 50),
        ),
      ),
    );
    await tester.pumpWidget(panel(true));
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    addTearDown(mouse.removePointer);
    final center = tester.getCenter(find.byType(GlassControl));
    await mouse.moveTo(center);
    await advance(tester, 150);
    final transform = find
        .descendant(
          of: find.byType(GlassControl),
          matching: find.byType(Transform),
        )
        .first;
    expect(tester.widget<Transform>(transform).transform.isIdentity(), isFalse);
    await tester.pumpWidget(panel(false));
    await mouse.moveTo(center + const Offset(15, 0));
    await advance(tester, 300);
    expect(tester.widget<Transform>(transform).transform.isIdentity(), isTrue);
    expect(tester.hasRunningAnimations, isFalse);
  });
}
