import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

/// A raised glass surface above an existing button. Only its paint moves.
/// The button keeps its original hit area, keyboard focus and link semantics.
class GlassControl extends StatefulWidget {
  const GlassControl({
    super.key,
    required this.motion,
    required this.child,
    this.radius = 1000,
    this.filled = false,
  });

  final Widget child;
  final bool motion;
  final double radius;
  final bool filled;

  @override
  State<GlassControl> createState() => _GlassControlState();
}

class _GlassControlState extends State<GlassControl>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker = createTicker(_tick);
  Duration _previous = Duration.zero;
  Offset _aim = Offset.zero;
  Offset _light = Offset.zero;
  double _height = 0;
  double _speed = 0;
  double _shine = 0;
  bool _over = false;
  int? _held;

  void _follow(Offset point) {
    final size = context.size!;
    _aim = Offset(
      (point.dx / size.width * 2 - 1).clamp(-1.0, 1.0),
      (point.dy / size.height * 2 - 1).clamp(-1.0, 1.0),
    );
    if (_shine == 0) _light = _aim;
    _wake();
  }

  void _wake() {
    if (!widget.motion || _ticker.isActive) return;
    _previous = Duration.zero;
    _ticker.start();
  }

  void _release(PointerEvent event) {
    if (event.pointer != _held) return;
    _held = null;
    _wake();
  }

  void _tick(Duration elapsed) {
    final dt = ((elapsed - _previous).inMicroseconds / 1e6).clamp(0.0, .08);
    _previous = elapsed;
    final down = _held != null;
    final target = down
        ? -.52
        : _over
        ? 1.0
        : 0.0;
    final brightness = down
        ? .62
        : _over
        ? 1.0
        : 0.0;
    // Analytic spring. The light catches up before the heavier lens does.
    final rate = down ? 43.0 : 20.0;
    final decay = math.exp(-rate * dt);
    final offset = _height - target;
    final impulse = _speed + rate * offset;
    _height = target + (offset + impulse * dt) * decay;
    _speed = (impulse - rate * (offset + impulse * dt)) * decay;
    _shine += (brightness - _shine) * (1 - math.exp(-24 * dt));
    _light = Offset.lerp(_light, _aim, 1 - math.exp(-36 * dt))!;
    if ((_height - target).abs() < .001 &&
        _speed.abs() < .015 &&
        (_shine - brightness).abs() < .001 &&
        (_light - _aim).distance < .001) {
      _height = target;
      _speed = 0;
      _shine = brightness;
      _light = _aim;
      _ticker.stop();
    }
    setState(() {});
  }

  @override
  void didUpdateWidget(GlassControl oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.motion) {
      _ticker.stop();
      _height = _speed = _shine = 0;
      _held = null;
    } else if (!oldWidget.motion && _over) {
      _wake();
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final wide = widget.radius < 24;
    final raised = _height.clamp(0.0, 1.0);
    final side = _light.dx * raised;
    final pitch = _light.dy * raised;
    final transform =
        Matrix4.translationValues(
          side * 1.65,
          -_height * (wide ? 2.4 : 3.6) + pitch * .8,
          0,
        )..multiply(
          Matrix4.identity()
            ..setEntry(3, 2, raised * .00085)
            ..rotateX(pitch * .095)
            ..rotateY(-side * (wide ? .026 : .078)),
        );
    return MouseRegion(
      opaque: false,
      onEnter: (event) {
        _over = true;
        _follow(event.localPosition);
      },
      onHover: (event) => _follow(event.localPosition),
      onExit: (_) {
        _over = false;
        _wake();
      },
      child: Listener(
        behavior: HitTestBehavior.translucent,
        onPointerDown: (event) {
          if (!widget.motion || _held != null) return;
          _held = event.pointer;
          _follow(event.localPosition);
        },
        onPointerMove: (event) {
          if (event.pointer == _held) _follow(event.localPosition);
        },
        onPointerCancel: _release,
        onPointerUp: _release,
        child: Transform(
          transformHitTests: false,
          alignment: Alignment.center,
          transform: transform,
          child: CustomPaint(
            foregroundPainter: _ControlLight(
              _light,
              _shine,
              raised,
              widget.radius,
              widget.filled,
              colors.secondary,
            ),
            child: widget.child,
          ),
        ),
      ),
    );
  }
}

class _ControlLight extends CustomPainter {
  _ControlLight(
    this.aim,
    this.strength,
    this.lift,
    this.radius,
    this.filled,
    this.tint,
  );
  final Offset aim;
  final double strength;
  final double lift;
  final double radius;
  final bool filled;
  final Color tint;

  @override
  void paint(Canvas canvas, Size size) {
    if (strength == 0 || size.isEmpty) return;
    final bounds = Offset.zero & size;
    final edge = RRect.fromRectAndRadius(
      bounds,
      Radius.circular(radius),
    ).scaleRadii();
    // A filled shadow shows through transparent glass, muddying its face.
    // Restrict the contact shadow to the space outside the bevel.
    if (lift > 0) {
      canvas.save();
      canvas.clipPath(
        Path()
          ..fillType = PathFillType.evenOdd
          ..addRect(bounds.inflate(36))
          ..addRRect(edge),
      );
      canvas.drawRRect(
        edge.deflate(2).shift(Offset(-aim.dx * 4, 8 - aim.dy * 3) * lift),
        Paint()
          ..color = Colors.black.withValues(alpha: .40 * lift)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, 3 + lift * 5),
      );
      canvas.restore();
    }
    final focus = Offset(
      (aim.dx + 1) * size.width / 2,
      (aim.dy + 1) * size.height / 2,
    );
    final reach = math.min(144.0, size.height * 1.65);
    // A soft pool on the face, a narrow specular line on the bevel and a
    // weaker reflection across the lens. Never wash out the button label.
    final shine = Paint()
      ..shader = ui.Gradient.radial(
        focus,
        reach,
        [
          Colors.white.withValues(alpha: strength * (filled ? .29 : .14)),
          tint.withValues(alpha: strength * (filled ? .19 : .07)),
          tint.withValues(alpha: 0),
        ],
        const [0, .52, 1],
      );
    canvas.drawRRect(edge, shine);
    shine
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.65
      ..shader = ui.Gradient.radial(
        focus,
        reach * 1.25,
        [
          Colors.white.withValues(alpha: .98 * strength),
          tint.withValues(alpha: .72 * strength),
          tint.withValues(alpha: 0),
        ],
        const [0, .48, 1],
      );
    canvas.drawRRect(edge.deflate(.95), shine);
    shine
      ..strokeWidth = 1
      ..shader = ui.Gradient.radial(bounds.bottomRight - focus, reach, [
        Colors.white.withValues(alpha: .51 * strength),
        Colors.white.withValues(alpha: 0),
      ]);
    canvas.drawRRect(edge.deflate(2.5), shine);
  }

  @override
  bool shouldRepaint(_ControlLight old) =>
      aim != old.aim ||
      strength != old.strength ||
      lift != old.lift ||
      radius != old.radius ||
      filled != old.filled ||
      tint != old.tint;
}
