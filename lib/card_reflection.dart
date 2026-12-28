import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

import 'glass.dart';

/// Screen-space line of reflection and vertical foreshortening, shared by
/// the panel and the 3D sculpture so they sit on the same water plane.
typedef WaterPlane = ({double axis, double scale});

/// A fully transparent page can lay out without painting. Only request a
/// texture after the lettering has actually reached its compositing layer.
class ReflectionFace extends RepaintBoundary {
  ReflectionFace({required this.card, required super.child})
    : super(key: card.face);
  final CardReflection card;

  @override
  RenderRepaintBoundary createRenderObject(BuildContext context) =>
      _FaceBoundary(card);

  @override
  void updateRenderObject(
    BuildContext context,
    RenderRepaintBoundary renderObject,
  ) {
    // The photo may finish loading after the first visible card. In that
    // case the lettering has not changed and Flutter would reuse its layer.
    if (card._pending) renderObject.markNeedsPaint();
  }
}

class _FaceBoundary extends RenderRepaintBoundary {
  _FaceBoundary(this.card);
  final CardReflection card;

  @override
  void paint(PaintingContext context, Offset offset) {
    super.paint(context, offset);
    card._didPaint(this);
  }
}

class CardReflection extends ChangeNotifier {
  final anchor = GlobalKey(debugLabel: 'Glass panel');
  final plane = GlobalKey(debugLabel: 'Projected card');
  final face = GlobalKey(debugLabel: 'Lettering and controls');
  ui.Image? _print;
  (Size, TextScaler, String?, bool)? _layout;
  bool _disposed = false;
  bool _pending = false;

  // Keep one low-resolution impression of the lettering and actions. Only
  // layout and type changes need a new image. The tilt, glass, 3D sculpture
  // and waves are drawn live, without reading back the GPU every frame.
  void prepare(Size size, TextScaler scaler, String? family, bool motion) {
    final layout = (size, scaler, family, motion);
    if (_layout == layout) return;
    _layout = layout;
    _pending = true;
  }

  void _didPaint(RenderRepaintBoundary box) {
    if (!_pending) return;
    _pending = false;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_disposed || !box.attached || box.size.isEmpty) return;
      final ratio = math.min(.78, 550 / box.size.longestSide);
      final next = box.toImageSync(pixelRatio: ratio);
      _print?.dispose();
      _print = next;
      notifyListeners();
    });
  }

  WaterPlane? geometry(Size view, double shore) {
    final box = anchor.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize || box.size.isEmpty) return null;
    // The waterline stays put as the hovering panel lifts away from it.
    final bottom = box.localToGlobal(Offset(0, box.size.height)).dy;
    final axis = math.max(shore, bottom + 7);
    if (axis >= view.height || bottom < 0) return null;
    final room = view.height - axis;
    final scale = ((room - math.min(room * .31, 52)) / box.size.height).clamp(
      .15,
      .68,
    );
    return (axis: axis, scale: scale);
  }

  void paint(
    Canvas canvas,
    Size view,
    WaterPlane water,
    Scene scene, {
    required double time,
    required double opacity,
    required double ink,
    required Offset? pointer,
  }) {
    final shader = scene.cardMirror;
    final print = _print;
    final surface = plane.currentContext?.findRenderObject() as RenderBox?;
    final type = face.currentContext?.findRenderObject() as RenderBox?;
    if (shader == null ||
        print == null ||
        surface == null ||
        type == null ||
        !surface.hasSize ||
        !type.hasSize ||
        opacity <= 0) {
      return;
    }
    final size = surface.size;
    final photo = scene.imageBounds(view);
    final text = type.localToGlobal(Offset.zero, ancestor: surface) & type.size;
    final projection = surface.getTransformTo(null);
    final bounds = MatrixUtils.transformRect(projection, Offset.zero & size);
    // Invert the projected z=0 plane, preserving its perspective division.
    for (var j = 0; j < 4; j++) {
      projection.setEntry(2, j, j == 2 ? 1 : 0);
    }
    if (projection.invert() == 0) return;
    final base = water.axis * (1 + water.scale);
    final strip = Rect.fromLTRB(
      bounds.left - 26,
      base - bounds.bottom * water.scale - 12,
      bounds.right + 26,
      base - bounds.top * water.scale + 14,
    ).intersect(Offset.zero & view);
    if (strip.isEmpty) return;
    final tint = Color(scene.landscape.shadow);
    final values = <double>[
      photo.left,
      photo.top,
      photo.width,
      photo.height,
      scene.landscape.shore,
      scene.landscape.index.toDouble(),
      time,
      water.axis,
      water.scale,
      size.width,
      size.height,
      view.width < 580 ? 30 : 42,
      for (final row in const [0, 1, 3])
        for (final col in const [0, 1, 3]) projection.entry(row, col),
      text.left,
      text.top,
      text.width,
      text.height,
      tint.r,
      tint.g,
      tint.b,
      opacity,
      ink,
      pointer?.dx ?? -2000,
      pointer?.dy ?? -2000,
    ];
    for (var i = 0; i < values.length; i++) {
      shader.setFloat(i, values[i]);
    }
    shader.setImageSampler(1, print);
    canvas.drawRect(strip, Paint()..shader = shader);
  }

  @override
  void dispose() {
    _disposed = true;
    _print?.dispose();
    super.dispose();
  }
}
