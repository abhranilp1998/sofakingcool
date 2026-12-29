import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

/// The same miniature illustrations appear on the card and in the project list.
enum ProjectCover { route, moonwake, atlas }

class CoverArt extends CustomPainter {
  const CoverArt(this.cover);
  final ProjectCover cover;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 48, size.height / 48);
    const box = Rect.fromLTWH(0, 0, 48, 48);
    final tile = RRect.fromRectAndRadius(box, const Radius.circular(11));
    final palette = switch (cover) {
      ProjectCover.route => const [Color(0xff409e99), Color(0xff052735)],
      ProjectCover.moonwake => const [Color(0xff1e155b), Color(0xff8a6af7)],
      ProjectCover.atlas => const [Color(0xff342655), Color(0xff0a0f23)],
    };
    canvas.drawShadow(Path()..addRRect(tile), Colors.black87, 5, true);
    canvas.save();
    canvas.clipRRect(tile);
    canvas.drawPaint(
      Paint()
        ..shader = ui.Gradient.linear(box.topLeft, box.bottomRight, palette),
    );
    final pen = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    final fill = Paint();
    if (cover == ProjectCover.route) {
      for (var x = -48.0; x < 48; x += 10) {
        canvas.drawLine(
          Offset(x, 0),
          Offset(x + 34, 48),
          pen
            ..color = Colors.white24
            ..strokeWidth = .6,
        );
      }
      final path = Path()
        ..moveTo(-2, 41)
        ..lineTo(12, 27)
        ..quadraticBezierTo(16, 23, 16, 18)
        ..lineTo(16, -2);
      canvas.drawPath(
        path,
        pen
          ..color = const Color(0xffffce6d)
          ..strokeWidth = 4,
      );
      canvas.drawPath(
        Path()
          ..moveTo(-2, 7)
          ..lineTo(32, 41)
          ..lineTo(50, 41),
        pen
          ..color = const Color(0xff88ffdc)
          ..strokeWidth = 4,
      );
      for (final stop in const [
        Offset(16, 8),
        Offset(16, 23),
        Offset(7, 32),
        Offset(32, 41),
      ]) {
        canvas.drawCircle(stop, 3.4, fill..color = Colors.white);
        canvas.drawCircle(stop, 1.7, fill..color = palette.last);
      }
    } else {
      for (final star in const [
        Offset(8, 9),
        Offset(6, 29),
        Offset(32, 6),
        Offset(41, 35),
        Offset(19, 40),
        Offset(38, 14),
      ]) {
        canvas.drawCircle(star, .8, fill..color = Colors.white70);
      }
      if (cover == ProjectCover.moonwake) {
        canvas.drawCircle(
          const Offset(16, 16),
          7,
          fill..color = const Color(0xffffe8bc),
        );
        canvas.drawCircle(
          const Offset(19, 13),
          6.5,
          fill..color = const Color(0xff45308c),
        );
        for (var i = 0.0; i < 15; i += 3) {
          canvas.drawPath(
            Path()
              ..moveTo(-2, 28 + i)
              ..cubicTo(17, 13 + i, 12, 48 + i, 32, 21 + i)
              ..lineTo(50, 13 + i),
            pen
              ..color = Color.lerp(
                const Color(0xff87fff4),
                Colors.white30,
                i / 15,
              )!
              ..strokeWidth = 1.4,
          );
        }
      } else {
        canvas.translate(24, 24);
        canvas.rotate(-.5);
        final orbit = Rect.fromCenter(
          center: Offset.zero,
          width: 44,
          height: 12,
        );
        pen
          ..color = const Color(0xffffd7ad)
          ..strokeWidth = 1.5;
        canvas.drawOval(orbit, pen);
        canvas.drawCircle(
          Offset.zero,
          13,
          fill
            ..shader = ui.Gradient.radial(
              const Offset(-4, -8),
              22,
              const [
                Color(0xfffff0a5),
                Color(0xffff915b),
                Color(0xffbf4269),
                Color(0xff392353),
              ],
              const [0, .44, .8, 1],
            ),
        );
        canvas.drawArc(orbit, 0, 3.14159, false, pen);
      }
    }
    canvas.restore();
    canvas.drawRRect(
      tile,
      pen
        ..strokeWidth = 1
        ..shader = ui.Gradient.linear(
          box.topLeft,
          box.bottomRight,
          const [Colors.white, Colors.white38, Colors.white70],
          const [0, .5, 1],
        ),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(CoverArt oldDelegate) => cover != oldDelegate.cover;
}
