import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import 'glass.dart';
import 'knot.dart';

/// Surface ripples are confined to the water portion of the same cover crop.
/// The reflected knot is drawn behind the panel and never receives input.
class WaterPainter extends CustomPainter {
  WaterPainter(this.scene, this.pointer, {this.panelBottom})
    : super(repaint: scene.frame);
  final Scene scene;
  final ValueListenable<Offset?> pointer;
  final double Function()? panelBottom;

  @override
  void paint(Canvas canvas, Size size) {
    final frame = scene.frame.value;
    final shader = scene.water;
    if (frame == null || shader == null) return;
    final photo = scene.imageBounds(size);
    final shore = photo.top + scene.landscape.shore * photo.height;
    if (shore >= size.height) return;
    final water = Rect.fromLTRB(0, math.max(0, shore), size.width, size.height);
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
    canvas.drawRect(water, Paint()..shader = shader);

    final mirror = scene.mirror;
    if (mirror == null) return;
    final box = frame.bounds;
    const squash = .58;
    final horizon = math.max(shore, box.bottom + box.height * .12);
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
      imageBounds: photo,
      origin: () => box.topLeft,
      orbit: frame.orbit,
      light: frame.light,
      pixelRatio: frame.pixelRatio,
      time: frame.time,
      shore: scene.landscape.shore,
      phase: frame.phase,
      energy: frame.energy,
      mirrorBase: (base - photo.top) / photo.height,
      mirrorScale: squash,
      sceneIndex: scene.landscape.index,
    ).paint(canvas, box.size);
    canvas.restore();
  }

  @override
  bool shouldRepaint(WaterPainter old) =>
      scene != old.scene ||
      pointer != old.pointer ||
      panelBottom != old.panelBottom;
}
