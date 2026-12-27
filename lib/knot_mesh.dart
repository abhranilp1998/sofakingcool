import 'dart:math' as math;
import 'dart:ui';

/// A lower-cost projected tube for the first frame and shader-free renderers.
/// Coordinates match the knot and camera in shaders/knot.frag.
void paintKnotMesh(Canvas canvas, Size size, Offset orbit) {
  final cy = math.cos(orbit.dx), sy = math.sin(orbit.dx);
  final cx = math.cos(orbit.dy), sx = math.sin(orbit.dy);
  const count = 180;
  final scale = size.shortestSide * .5 / 1.035;
  final center = size.center(Offset.zero);
  final path = List.generate(count, (i) {
    final t = 2 * math.pi * i / count;
    final radius = .532 + .277 * math.cos(3 * t);
    final x = radius * math.cos(2 * t + 1.11);
    final y = radius * math.sin(2 * t + 1.11);
    final z = .277 * math.sin(3 * t);
    final ax = x * cy + z * sy, az = z * cy - x * sy;
    final ay = y * cx + az * sx, depth = az * cx - y * sx;
    final projected = scale * 5.4 / (5.4 - depth);
    return (
      point: center + Offset(ax, -ay) * projected,
      depth: depth,
      radius: .176 * projected,
    );
  });
  final order = List.generate(count, (i) => i)
    ..sort((a, b) => path[a].depth.compareTo(path[b].depth));
  final paint = Paint()..strokeCap = StrokeCap.round;
  for (final i in order) {
    final a = path[i], b = path[(i + 1) % count];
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
