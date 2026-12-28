import 'package:material_ui/material_ui.dart';

import 'landscape.dart';

/// Miniature engravings in a 20-point square, sized for the dial's glass stops.
class SceneMark extends CustomPainter {
  const SceneMark(this.landscape, this.color);

  final Landscape landscape;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 20, size.height / 20);
    final pen = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.45
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final drawing = Path();
    switch (landscape) {
      case Landscape.lake:
        canvas.drawCircle(const Offset(5, 5), 1.55, pen);
        drawing
          ..moveTo(1.5, 13)
          ..lineTo(6.2, 8.3)
          ..lineTo(10, 13)
          ..moveTo(8, 10.4)
          ..lineTo(12.3, 4.6)
          ..lineTo(18.5, 13)
          ..lineTo(1.5, 13)
          ..moveTo(5, 16.3)
          ..lineTo(15, 16.3);
      case Landscape.aurora:
        for (var i = 0; i < 3; i++) {
          final y = 7.0 + 3.6 * i;
          drawing
            ..moveTo(2, y + 2)
            ..cubicTo(7, y - 8, 10, y + 6, 17.6, y - 3);
        }
      case Landscape.canyon:
        drawing
          ..moveTo(1.5, 6)
          ..lineTo(8, 6)
          ..lineTo(7, 9.5)
          ..lineTo(5.2, 10)
          ..lineTo(4, 14)
          ..lineTo(1.6, 14)
          ..moveTo(18, 3.5)
          ..lineTo(12.7, 3.5)
          ..lineTo(11, 9)
          ..lineTo(14, 10)
          ..lineTo(15.3, 13)
          ..lineTo(18.5, 13)
          ..moveTo(9, 12)
          ..cubicTo(4, 14, 17, 14, 8, 17.5);
      case Landscape.harbour:
        drawing
          ..moveTo(9, 2)
          ..lineTo(3, 11.5)
          ..lineTo(9, 11.5)
          ..close()
          ..moveTo(12, 5.5)
          ..lineTo(16, 11.5)
          ..lineTo(12, 11.5)
          ..close()
          ..moveTo(1.7, 14.4)
          ..lineTo(18.3, 14.4)
          ..lineTo(15, 17.3)
          ..lineTo(5, 17.3)
          ..close();
    }
    canvas.drawPath(drawing, pen);
  }

  @override
  bool shouldRepaint(SceneMark old) =>
      landscape != old.landscape || color != old.color;
}
