import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sofakingcool/glass.dart';
import 'package:sofakingcool/landscape.dart';
import 'package:sofakingcool/water.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('Every scene has a readable action palette and a safe default', () {
    for (final landscape in Landscape.values) {
      final scheme = landscape.theme.colorScheme;
      expect(Landscape.parse(landscape.name), landscape);
      final contrast =
          (scheme.primary.computeLuminance() + .05) /
          (scheme.onPrimary.computeLuminance() + .05);
      expect(contrast, greaterThan(7));
    }
    expect(Landscape.parse('unknown'), Landscape.lake);
    expect(Landscape.parse(null), Landscape.lake);
  });

  testWidgets('Lake ripples, pointer and mirrored 3D pose change only water', (
    tester,
  ) async {
    await tester.runAsync(() async {
      final scene = await Scene.load();
      final pointer = ValueNotifier<Offset?>(null);
      const viewport = Size(240, 136);
      try {
        expect(scene.water, isNotNull);
        expect(scene.mirror, isNotNull);
        Future<ByteData> render(
          double time,
          double yaw, {
          bool stacked = false,
        }) async {
          scene.reflect((
            bounds: const Rect.fromLTWH(132, 40, 52, 52),
            orbit: Offset(yaw, .1),
            light: Offset.zero,
            phase: .25,
            time: time,
            energy: .85,
            pixelRatio: 1,
          ));
          final recorder = ui.PictureRecorder();
          WaterPainter(
            scene,
            pointer,
            panelBottom: stacked ? () => 112.0 : null,
          ).paint(Canvas(recorder), viewport);
          final picture = recorder.endRecording();
          final image = await picture.toImage(240, 136);
          final bytes = (await image.toByteData())!;
          image.dispose();
          picture.dispose();
          return bytes;
        }

        final start = await render(1, 0);
        final idle = await render(2, 0);
        final turned = await render(1, 1.5);
        final belowPanel = await render(1, 0, stacked: true);
        final belowTurned = await render(1, 1.5, stacked: true);
        pointer.value = const Offset(55, 113);
        final touched = await render(1, 0);
        int changes(ByteData a, ByteData b, int from, int to) {
          var count = 0;
          for (int i = from * 240 * 4; i < to * 240 * 4; i += 4) {
            if ((a.getUint8(i + 1) - b.getUint8(i + 1)).abs() > 5) count++;
          }
          return count;
        }

        expect(start.getUint8((88 * 240 + 172) * 4 + 3), 0);
        expect(changes(start, idle, 0, 90), 0);
        expect(changes(start, idle, 94, 136), greaterThan(300));
        expect(changes(start, turned, 94, 136), greaterThan(90));
        expect(changes(start, touched, 94, 136), greaterThan(150));
        expect(changes(belowPanel, belowTurned, 112, 136), greaterThan(60));
        expect(changes(belowPanel, belowTurned, 94, 108), 0);
      } finally {
        scene.dispose();
        pointer.dispose();
      }
    });
    expect(tester.takeException(), isNull);
  });
}
