import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import 'card_reflection.dart';
import 'glass.dart';
import 'knot.dart';
import 'sculpture.dart';

enum WaterPass { all, surface, reflection }

/// Surface ripples are confined to the water portion of the same cover crop.
/// The reflected knot is drawn behind the panel and never receives input.
class WaterPainter extends CustomPainter {
  WaterPainter(
    this.scene,
    this.pointer, {
    this.panelBottom,
    this.card,
    this.scroll,
    this.layers = const [],
    this.motion = true,
    this.ink = 1,
    this.opacity = 1,
    this.pass = WaterPass.all,
    this.projection,
    this.form,
  }) : super(repaint: Listenable.merge([scene.frame, card, scroll]));
  final CardReflection? card;
  final ScrollController? scroll;
  final List<SceneLayer> layers;
  final bool motion;
  final double ink;
  final double opacity;
  final Scene scene;
  final WaterPass pass;
  final KnotProjection? projection;
  final Sculpture? form;
  final ValueListenable<Offset?> pointer;
  final double Function()? panelBottom;

  @override
  void paint(Canvas canvas, Size size) {
    final frame = scene.frame.value;
    final shader = scene.water;
    if (pass != WaterPass.surface && frame == null && card == null) return;
    final photo = scene.imageBounds(size);
    final camera =
        projection ??
        (bounds: photo, shore: scene.landscape.shore, scales: const <Offset>[]);
    final shore = camera.bounds.top + camera.shore * camera.bounds.height;
    if (pass == WaterPass.surface) {
      // The sky and water are disjoint, so each pixel gets its alpha once.
      // Show the whole photograph before the first animated pose arrives.
      canvas.save();
      if (frame != null && shader != null) {
        canvas.clipRect(
          Rect.fromLTWH(0, 0, size.width, math.max(0, shore)),
          doAntiAlias: false,
        );
      }
      canvas.drawImageRect(
        scene.image,
        Rect.fromLTWH(
          0,
          0,
          scene.image.width.toDouble(),
          scene.image.height.toDouble(),
        ),
        photo,
        Paint()
          ..filterQuality = FilterQuality.medium
          ..color = Colors.white.withValues(alpha: opacity),
      );
      canvas.restore();
    }
    if (shore >= size.height) return;
    final water = Rect.fromLTRB(0, math.max(0, shore), size.width, size.height);
    if (pass != WaterPass.reflection && frame != null && shader != null) {
      final cursor = pointer.value ?? const Offset(-2000, -2000);
      shader
        ..setFloat(0, photo.left)
        ..setFloat(1, photo.top)
        ..setFloat(2, photo.width)
        ..setFloat(3, photo.height)
        ..setFloat(4, scene.landscape.shore)
        ..setFloat(5, scene.landscape.index.toDouble())
        ..setFloat(6, frame.time)
        ..setFloat(7, cursor.dx)
        ..setFloat(8, cursor.dy)
        ..setFloat(9, frame.energy);
      shader.setFloat(10, opacity);
      canvas.drawRect(
        water,
        Paint()
          ..isAntiAlias = false
          ..shader = shader,
      );
    }
    if (pass == WaterPass.surface) return;
    final plane = card?.geometry(size, shore);
    if (plane != null) {
      void draw(Scene layer, double opacity) => card!.paint(
        canvas,
        size,
        plane,
        layer,
        time: frame?.time ?? 0,
        opacity: opacity,
        ink: ink,
        pointer: motion ? pointer.value : null,
      );
      final weights = form?.weights;
      if (layers.isEmpty || weights == null) {
        draw(scene, 1);
      } else {
        for (final layer in layers) {
          draw(layer.scene, weights[layer.scene.landscape.index]);
        }
      }
    }
    if (frame == null || (card != null && plane == null)) return;
    final mirror = scene.mirror;
    if (mirror == null) return;
    final box = frame.bounds;
    final squash = plane?.scale ?? .58;
    final horizon =
        plane?.axis ?? math.max(shore, box.bottom + box.height * .12);
    var base = horizon + (horizon - box.top) * squash;
    // In the stacked layout the text is between the object and the water.
    // Keep its reflection in the visible strip below the panel as it scrolls.
    if (panelBottom != null) {
      final end = panelBottom!() + box.height * squash;
      final gap = ((size.height - end - 78) * .5).clamp(0.0, 28.0);
      base = math.max(base, end + gap);
    }
    if (base - box.height * squash > size.height) return;
    canvas.save();
    canvas.clipRect(water);
    canvas.translate(box.left, base);
    canvas.scale(1, -squash);
    KnotPainter(
      shader: mirror,
      projection: camera,
      origin: () => box.topLeft,
      orbit: frame.orbit,
      light: frame.light,
      pixelRatio: frame.pixelRatio,
      time: frame.time,
      form: form,
      phase: frame.phase,
      energy: frame.energy,
      mirrorBase: (base - camera.bounds.top) / camera.bounds.height,
      mirrorScale: squash,
      sceneIndex: scene.landscape.index,
    ).paint(canvas, box.size);
    canvas.restore();
  }

  @override
  bool shouldRepaint(WaterPainter old) =>
      card != old.card ||
      layers != old.layers ||
      ink != old.ink ||
      opacity != old.opacity ||
      motion != old.motion ||
      scroll != old.scroll ||
      scene != old.scene ||
      pass != old.pass ||
      projection != old.projection ||
      form != old.form ||
      pointer != old.pointer ||
      panelBottom != old.panelBottom;
}
