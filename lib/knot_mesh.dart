import 'dart:math' as math;
import 'dart:ui';

import 'sculpture.dart';

/// Projected sweeps for the first frame and shader-free renderers.
/// Coordinates match the knot and camera in shaders/knot.frag.
void paintKnotMesh(Canvas canvas, Size size, Offset orbit, Sculpture form) {
  final cy = math.cos(orbit.dx), sy = math.sin(orbit.dx);
  final cx = math.cos(orbit.dy), sx = math.sin(orbit.dy);
  const count = 180;
  final scale = size.shortestSide * .5 / 1.035;
  final center = size.center(Offset.zero);
  // Split both continuous curves into three arcs so they can open into
  // three stones or two rings and a bead without drawing connecting lines.
  const segments = count ~/ 3;
  final path = List.generate(count + 3, (i) {
    final part = i ~/ (segments + 1);
    final u = i % (segments + 1) / segments;
    final t = 2 * math.pi * (part + u) / 3;
    final radius = .532 + .277 * math.cos(3 * t);
    var x = radius * math.cos(2 * t + 1.11) * form.knot;
    var y = radius * math.sin(2 * t + 1.11) * form.knot;
    var z = .277 * math.sin(3 * t) * form.knot;
    var tube = .176 * form.knot;
    if (form.ribbon > 0) {
      final a = .691 * math.cos(t), b = .372 * math.sin(2 * t);
      x += form.ribbon * (.904 * a - .427 * b);
      y += form.ribbon * (.427 * a + .904 * b);
      z += form.ribbon * .691 * math.sin(t);
      tube += form.ribbon * (.167 + .034 * math.sin(t));
    }
    if (form.stones > 0) {
      final s = -math.cos(math.pi * u);
      final width = const [.794, .65, .403][part];
      final h = const [.193, .209, .208][part];
      x += form.stones * (const [.02, -.104, .093][part] + (width - h) * s);
      y +=
          form.stones *
          (const [-.496, .018, .517][part] +
              const [.055, -.078, .056][part] * s);
      tube += form.stones * h * math.sqrt(1 - .84 * s * s);
    }
    if (form.orbits > 0) {
      final c = math.cos(2 * math.pi * u), s = math.sin(2 * math.pi * u);
      if (part == 0) {
        x += form.orbits * .816 * c;
        y += form.orbits * .72 * s;
        z -= form.orbits * .384 * s;
      } else if (part == 1) {
        x += form.orbits * .551 * (-.705 * c + .334 * s);
        y += form.orbits * .551 * (.71 * c + .333 * s);
        z += form.orbits * .486 * s;
      }
      tube += form.orbits * const [.108, .092, .303][part];
    }
    final ax = x * cy + z * sy, az = z * cy - x * sy;
    final ay = y * cx + az * sx, depth = az * cx - y * sx;
    final projected = scale * 5.4 / (5.4 - depth);
    return (
      point: center + Offset(ax, -ay) * projected,
      depth: depth,
      radius: tube * projected,
    );
  });
  final order = List.generate(count, (i) => i + i ~/ segments)
    ..sort((a, b) => path[a].depth.compareTo(path[b].depth));
  final paint = Paint()..strokeCap = StrokeCap.round;
  for (final i in order) {
    final a = path[i], b = path[i + 1];
    final axis = (b.point - a.point).direction + math.pi / 2;
    final normal = Offset.fromDirection(axis, a.radius);
    paint
      ..strokeWidth = 2 * a.radius
      ..shader = Gradient.linear(
        a.point - normal,
        a.point + normal,
        const [
          Color(0xffd1f6ff),
          Color(0xff375ec8),
          Color(0xff1b277c),
          Color(0xff817dd6),
          Color(0xfff5cbe7),
          Color(0xff6283ca),
          Color(0xffe3fbff),
        ],
        const [0, .09, .34, .66, .78, .87, 1],
      );
    canvas.drawLine(a.point, b.point, paint);
    paint.shader!.dispose();
  }
}
