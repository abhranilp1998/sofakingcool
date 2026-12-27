import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sofakingcool/glass.dart';
import 'package:sofakingcool/knot.dart';
import 'package:sofakingcool/landscape.dart';
import 'package:sofakingcool/main.dart';
import 'package:sofakingcool/scene_preference.dart';
import 'package:sofakingcool/scene_switcher.dart';

import 'motion_helpers.dart';

Scene sample(Landscape value) {
  final recording = ui.PictureRecorder();
  Canvas(recording).drawColor(Color(value.shadow), BlendMode.src);
  final picture = recording.endRecording();
  final image = picture.toImageSync(12, 8);
  picture.dispose();
  return Scene(image, null, null, landscape: value);
}

Future<Scene> load({required Landscape landscape}) async => sample(landscape);

Future<void> open(
  WidgetTester tester, {
  bool reduce = false,
  Future<Scene> Function({required Landscape landscape}) loader = load,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      home: MediaQuery(
        data: MediaQueryData(
          size: const Size(800, 600),
          disableAnimations: reduce,
        ),
        child: Profile(load: loader),
      ),
    ),
  );
  await advance(tester, 150);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('Preview links temporarily override a saved scene', () async {
    expect(await ScenePreference.read(), Landscape.lake);
    await ScenePreference.save(Landscape.harbour);
    expect(await ScenePreference.read(preview: 'aurora'), Landscape.aurora);
    expect(await ScenePreference.read(preview: 'unknown'), Landscape.harbour);
    expect(await ScenePreference.read(), Landscape.harbour);
    expect(Landscape.values.map((l) => l.display).toSet(), hasLength(4));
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
      await advance(tester, 700);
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
    for (final scene in Landscape.values) {
      final title = tester.widget<Text>(find.text('Abhranil Paul'));
      expect(title.style!.fontFamily, scene.display);
      final theme = Theme.of(tester.element(find.byType(Glass)));
      expect(theme.colorScheme.primary, Color(scene.ice));
      expect(theme.textTheme.bodyMedium!.fontFamily, scene.body);
      expect(find.byType(RawImage), findsNWidgets(2));
      await tester.drag(find.byType(SceneSwitcher), const Offset(-100, 0));
      await advance(tester, 100);
      expect(await ScenePreference.read(), scene.step(1));
    }
    expect(tester.takeException(), isNull);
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

  testWidgets('Keyboard arrows change scenes when the lens has focus', (
    tester,
  ) async {
    await open(tester);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await advance(tester, 750);
    expect(find.text('Aurora'), findsOneWidget);
    expect(await ScenePreference.read(), Landscape.aurora);
  });
}
