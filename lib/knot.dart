import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart' show DragStartBehavior;
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'knot_mesh.dart';
import 'sculpture.dart';

/// The reflected pass uses exactly the same pose as the visible sculpture.
typedef KnotFrame = ({
  Rect bounds,
  Offset orbit,
  Offset light,
  double phase,
  double time,
  double energy,
  double pixelRatio,
});

/// A movable glass sculpture. The material and its environment stay in the
/// same world while the object turns. Dragging sets the angle from which the
/// idle motion will resume.
class Knot extends StatefulWidget {
  const Knot({
    super.key,
    required this.shader,
    required this.tilt,
    required this.motion,
    this.imageBounds,
    this.onFrame,
    this.shore = 0,
    this.sceneIndex = 0,
    this.form,
    this.blend = 1,
    this.oldBounds,
  });
  final ValueChanged<KnotFrame>? onFrame;
  final double shore;
  final int sceneIndex;
  final Sculpture? form;
  final double blend;
  final Rect? oldBounds;
  final ui.FragmentShader? shader;
  final Rect? imageBounds;
  final ValueListenable<Offset> tilt;
  final bool motion;

  @override
  State<Knot> createState() => _KnotState();
}

class _KnotState extends State<Knot> with SingleTickerProviderStateMixin {
  static const rest = Offset(-.09, .13);
  final focus = FocusNode(debugLabel: 'Glass knot');
  late final Ticker ticker = createTicker(_tick);
  final flow = ValueNotifier(0.0);
  Duration last = Duration.zero;
  Offset rotation = Offset.zero;
  Offset hover = Offset.zero;
  Offset target = Offset.zero;
  Offset pane = Offset.zero;
  double time = 0;
  double yaw = 0;
  double idle = 0;
  double energy = 0;
  bool pressed = false;
  bool dragging = false;
  bool focused = false;

  @override
  void initState() {
    super.initState();
    if (widget.motion) ticker.start();
  }

  Offset get orbit {
    final orientation = pane * .69 + hover * .44;
    return rest +
        rotation +
        Offset(yaw + orientation.dx, .22 * math.sin(yaw) - orientation.dy);
  }

  Offset get light => pane + hover * .78;

  void _tick(Duration elapsed) {
    final aimed = widget.tilt.value;
    final moving = aimed != pane || pressed || (target - hover).distance > .001;
    final seconds = (elapsed - last).inMicroseconds / 1e6;
    // Limit redraws of the ray-marched surface at rest. Resume at display
    // speed during input and discard large jumps after a hidden tab returns.
    if (!moving && seconds < 1 / 32) return;
    last = elapsed;
    final dt = math.min(.08, seconds);
    final speed = (aimed - pane).distance / math.max(.005, dt);
    final impulse = speed / 12 + (target - hover).distance;
    energy = math.max(energy * math.exp(-3.2 * dt), math.min(1.0, impulse));
    pane = aimed;
    hover = Offset.lerp(hover, target, 1 - math.exp(-17 * dt))!;
    if ((target - hover).distance < .001) hover = target;
    idle = moving ? 0 : idle + dt;
    // Integrate just the idle portion of the motion. Input pauses the turn
    // at the current angle, so releasing a drag never resets its orientation.
    final ramp = ((idle - 1.3) / .95).clamp(0.0, 1.0);
    yaw =
        (yaw + dt * (2 * math.pi / 40) * ramp * ramp * (3 - 2 * ramp)) %
        (2 * math.pi);
    time += dt;
    flow.value = (flow.value + dt * (.94 + energy * 1.6)) % (2 * math.pi);
    _publishPose();
  }

  void _publishPose() {
    final box = context.findRenderObject() as RenderBox?;
    if (widget.onFrame != null && box != null && box.hasSize) {
      widget.onFrame!((
        bounds: box.localToGlobal(Offset.zero) & box.size,
        orbit: orbit,
        light: light,
        phase: flow.value,
        time: time,
        energy: energy,
        pixelRatio: View.of(context).devicePixelRatio,
      ));
    }
  }

  void _point(Offset local) {
    if (pressed || !widget.motion) return;
    final size = context.size!;
    final p = (local - size.center(Offset.zero)) * (2 / size.width);
    // Fade in the extra close-up response at the boundary. Otherwise the knot
    // turns abruptly when the pointer crosses the invisible square hit area.
    final edge = math.max(p.dx.abs(), p.dy.abs());
    final proximity = ((1 - edge) / .45).clamp(0.0, 1.0);
    target = p * (proximity * proximity * (3 - 2 * proximity));
    idle = 0;
  }

  void _turn(Offset delta) {
    idle = 0;
    energy = 1;
    setState(() => rotation += Offset(delta.dx, -delta.dy));
  }

  void _hold(bool down) {
    pressed = down;
    idle = 0;
  }

  void _reset() {
    setState(() {
      idle = yaw = 0;
      rotation = Offset.zero;
    });
  }

  KeyEventResult _handleKey(FocusNode node, KeyEvent event) {
    if (!widget.motion || event is KeyUpEvent) return KeyEventResult.ignored;
    final steps = {
      LogicalKeyboardKey.arrowLeft: const Offset(-.26, 0),
      LogicalKeyboardKey.arrowRight: const Offset(.26, 0),
      LogicalKeyboardKey.arrowUp: const Offset(0, -.26),
      LogicalKeyboardKey.arrowDown: const Offset(0, .26),
    };
    final delta = steps[event.logicalKey];
    if (delta != null) {
      _turn(delta);
    } else if (event.logicalKey == LogicalKeyboardKey.enter ||
        event.logicalKey == LogicalKeyboardKey.space ||
        event.logicalKey == LogicalKeyboardKey.home) {
      _reset();
    } else {
      return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  @override
  void didUpdateWidget(Knot oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.motion == widget.motion) return;
    last = Duration.zero;
    idle = 0;
    if (widget.motion) {
      ticker.start();
    } else {
      ticker.stop();
      hover = target = pane = Offset.zero;
      pressed = dragging = false;
      energy = 0;
    }
  }

  @override
  void dispose() {
    ticker.dispose();
    flow.dispose();
    focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final active = widget.motion;
    if (!active && widget.onFrame != null) {
      // Even a frozen scene needs one pose after layout or a resize.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && !widget.motion) _publishPose();
      });
    }
    final pixelRatio = MediaQuery.devicePixelRatioOf(context);
    final scroll = Scrollable.maybeOf(context)?.position;
    return Semantics(
      label: Sculpture.labels[widget.sceneIndex],
      image: !active,
      hint: active
          ? 'Drag or use arrow keys to rotate. Tap or press Enter to reset.'
          : null,
      onIncrease: active ? () => _turn(const Offset(.26, 0)) : null,
      onDecrease: active ? () => _turn(const Offset(-.26, 0)) : null,
      child: Focus(
        focusNode: focus,
        canRequestFocus: active,
        onKeyEvent: _handleKey,
        onFocusChange: (value) => setState(() => focused = value),
        child: MouseRegion(
          cursor: !active
              ? MouseCursor.defer
              : dragging
              ? SystemMouseCursors.grabbing
              : SystemMouseCursors.grab,
          onEnter: (e) => _point(e.localPosition),
          onHover: (e) => _point(e.localPosition),
          onExit: (_) => target = Offset.zero,
          child: Listener(
            onPointerDown: active ? (_) => _hold(true) : null,
            onPointerUp: active ? (_) => _hold(false) : null,
            onPointerCancel: active ? (_) => _hold(false) : null,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              // Web browsers may coalesce an entire pen stroke into one move.
              // Once a pan wins, include the travel from initial contact.
              dragStartBehavior: DragStartBehavior.down,
              onTap: active ? _reset : null,
              onPanStart: !active
                  ? null
                  : (_) => setState(() => dragging = true),
              onPanUpdate: !active
                  ? null
                  : (details) {
                      _turn(
                        details.delta * (math.pi * 1.45 / context.size!.width),
                      );
                    },
              onPanEnd: !active
                  ? null
                  : (_) => setState(() => dragging = false),
              onPanCancel: !active
                  ? null
                  : () => setState(() => dragging = false),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(24),
                  border: focused
                      ? Border.all(
                          color: Theme.of(context).colorScheme.secondary,
                          width: 2,
                        )
                      : null,
                ),
                child: RepaintBoundary(
                  child: ValueListenableBuilder<double>(
                    valueListenable: flow,
                    builder: (context, phase, _) {
                      return CustomPaint(
                        painter: KnotPainter(
                          shader: widget.shader,
                          imageBounds: widget.imageBounds,
                          origin: _origin,
                          scroll: scroll,
                          orbit: orbit,
                          light: light,
                          time: time,
                          shore: widget.shore,
                          sceneIndex: widget.sceneIndex,
                          form: widget.form,
                          blend: widget.blend,
                          oldBounds: widget.oldBounds,
                          phase: phase,
                          energy: energy,
                          pixelRatio: pixelRatio,
                        ),
                      );
                    },
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Offset _origin() =>
      (context.findRenderObject()! as RenderBox).localToGlobal(Offset.zero);
}

class KnotPainter extends CustomPainter {
  KnotPainter({
    required this.shader,
    required this.orbit,
    required this.light,
    required this.pixelRatio,
    this.phase = 0,
    this.energy = 0,
    this.imageBounds,
    this.origin,
    this.time = 0,
    this.shore = 0,
    this.sceneIndex = 0,
    this.form,
    this.blend = 1,
    this.oldBounds,
    this.mirrorBase = 0,
    this.mirrorScale = 0,
    Listenable? scroll,
  }) : super(repaint: scroll);
  final Rect? imageBounds;
  final Offset Function()? origin;
  final double time;
  final double shore;
  final int sceneIndex;
  final Sculpture? form;
  final double blend;
  final Rect? oldBounds;
  final double mirrorBase;
  final double mirrorScale;
  final ui.FragmentShader? shader;
  final Offset orbit;
  final Offset light;
  final double pixelRatio;
  final double phase;
  final double energy;

  @override
  void paint(Canvas canvas, Size size) {
    final shape = form ?? Sculpture.forms[sceneIndex];
    final material = shader;
    if (material == null) {
      paintKnotMesh(canvas, size, orbit, shape);
      return;
    }
    final bounds = imageBounds ?? (Offset.zero & size);
    final offset = (origin?.call() ?? Offset.zero) - bounds.topLeft;
    material
      ..setFloat(0, size.width)
      ..setFloat(1, size.height)
      ..setFloat(2, orbit.dx)
      ..setFloat(3, orbit.dy)
      ..setFloat(4, light.dx)
      ..setFloat(5, -light.dy)
      ..setFloat(6, math.max(.0015, 1.25 / (size.width * pixelRatio)))
      ..setFloat(7, math.cos(phase))
      ..setFloat(8, math.sin(phase))
      ..setFloat(9, energy)
      ..setFloat(10, offset.dx)
      ..setFloat(11, offset.dy)
      ..setFloat(12, bounds.width)
      ..setFloat(13, bounds.height)
      ..setFloat(14, time)
      ..setFloat(15, shore)
      ..setFloat(16, mirrorBase)
      ..setFloat(17, sceneIndex.toDouble())
      ..setFloat(18, mirrorScale)
      ..setFloat(19, shape.knot)
      ..setFloat(20, shape.ribbon)
      ..setFloat(21, shape.stones)
      ..setFloat(22, shape.orbits)
      ..setFloat(23, blend)
      ..setFloat(24, bounds.width / (oldBounds ?? bounds).width)
      ..setFloat(25, bounds.height / (oldBounds ?? bounds).height);
    canvas.drawRect(
      (Offset.zero & size).inflate(mirrorBase > 0 ? size.width * .1 : 0),
      Paint()..shader = material,
    );
  }

  @override
  bool shouldRepaint(KnotPainter old) =>
      orbit != old.orbit ||
      imageBounds != old.imageBounds ||
      time != old.time ||
      shore != old.shore ||
      mirrorBase != old.mirrorBase ||
      mirrorScale != old.mirrorScale ||
      sceneIndex != old.sceneIndex ||
      form != old.form ||
      blend != old.blend ||
      oldBounds != old.oldBounds ||
      origin != old.origin ||
      shader != old.shader ||
      light != old.light ||
      phase != old.phase ||
      energy != old.energy ||
      pixelRatio != old.pixelRatio;
}
