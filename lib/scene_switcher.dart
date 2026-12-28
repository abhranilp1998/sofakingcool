import 'dart:math' as math;

import 'package:flutter/gestures.dart' show DragStartBehavior;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'glass.dart';
import 'glass_control.dart';
import 'landscape.dart';
import 'projects.dart';
import 'scene_mark.dart';

/// The stops, moving ring and tap targets all use the same polar coordinates.
enum SceneDial {
  side(Size(164, 240), Offset(54, 120), 50, 88),
  compact(Size(150, 232), Offset(44, 116), 42, 76),
  top(Size(236, 138), Offset(118, 96), 42, 76);

  const SceneDial(this.size, this.center, this.radius, this.orbit);
  final Size size;
  final Offset center;
  final double radius;
  final double orbit;

  static SceneDial forWidth(double width) => width < 660
      ? top
      : width < 1050
      ? compact
      : side;

  bool get vertical => this != top;
  double get topSpace => vertical ? 0 : size.height - 16;
  double get overlap => this == compact ? 32 : 48;
  double get direction => vertical ? 0 : -math.pi / 2;
  Offset stop(double index) =>
      center +
      Offset.fromDirection(
        direction +
            (index / (Landscape.values.length - 1) - .5) * math.pi * 2 / 3,
        orbit,
      );
  Offset arrow(int step) =>
      center +
      (vertical ? Offset(0, (center.dy - 24) * step) : Offset(94.0 * step, 6));
}

class SceneSwitcher extends StatefulWidget {
  const SceneSwitcher({
    super.key,
    required this.dial,
    required this.selection,
    required this.scene,
    required this.layers,
    required this.onStep,
    required this.motion,
    required this.scroll,
  });

  final SceneDial dial;
  final Landscape selection;
  final Scene? scene;
  final List<SceneLayer> layers;
  final ValueChanged<int> onStep;
  final bool motion;
  final ScrollController scroll;

  @override
  State<SceneSwitcher> createState() => _SceneSwitcherState();
}

class _SceneSwitcherState extends State<SceneSwitcher> {
  Offset _drag = Offset.zero;
  Landscape? _preview;

  @override
  void didUpdateWidget(SceneSwitcher oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.selection != oldWidget.selection ||
        widget.dial != oldWidget.dial) {
      _preview = null;
    }
  }

  void _endDrag(DragEndDetails event) {
    final fast = event.velocity.pixelsPerSecond;
    final delta = _drag.distance >= 22 ? _drag : fast;
    if (_drag.distance < 22 && fast.distance < 250) return;
    final travel = delta.dx.abs() > delta.dy.abs() ? delta.dx : delta.dy;
    widget.onStep(travel < 0 ? 1 : -1);
  }

  Widget _at(Offset point, Widget child, {double extent = 48}) =>
      Positioned.fromRect(
        rect: Rect.fromCenter(center: point, width: extent, height: extent),
        child: child,
      );

  Widget _arrow(int step) => _at(
    widget.dial.arrow(step),
    IconButton(
      tooltip: step < 0 ? 'Previous scene' : 'Next scene',
      onPressed: () => widget.onStep(step),
      style: ButtonStyle(
        foregroundColor: const WidgetStatePropertyAll(Colors.white),
        overlayColor: const WidgetStatePropertyAll(Colors.white10),
        side: focusBorder(context, Colors.transparent, highlight: false),
      ),
      icon: RotatedBox(
        quarterTurns: widget.dial.vertical ? 1 : 0,
        child: Icon(
          step < 0 ? Icons.chevron_left_rounded : Icons.chevron_right_rounded,
          size: 28,
          shadows: const [Shadow(color: Colors.black, blurRadius: 7)],
        ),
      ),
    ),
  );

  Widget _stop(Landscape value) {
    final active = widget.selection == value;
    final over = value == _preview;
    final tone = Color(value.ice);
    final ink = Color(value.shadow);
    return _at(
      widget.dial.stop(value.index.toDouble()),
      Semantics(
        selected: active,
        label: 'Switch to ${value.title}',
        child: IconButton(
          onHover: (hovered) {
            if (hovered || _preview == value) {
              setState(() => _preview = hovered ? value : null);
            }
          },
          onPressed: () {
            if (!active) widget.onStep(value.index - widget.selection.index);
          },
          padding: EdgeInsets.zero,
          style: ButtonStyle(
            side: focusBorder(context, Colors.transparent, highlight: false),
            overlayColor: const WidgetStatePropertyAll(Colors.white10),
          ),
          icon: AnimatedContainer(
            duration: widget.motion
                ? const Duration(milliseconds: 260)
                : Duration.zero,
            curve: Curves.easeOutCubic,
            width: active || over ? 33 : 28,
            height: active || over ? 33 : 28,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: active
                    ? [Colors.white, Color(value.glint)]
                    : [
                        Color.lerp(ink, tone, .34)!.withValues(alpha: .91),
                        ink.withValues(alpha: .9),
                      ],
              ),
              border: Border.all(
                color: active || over
                    ? Colors.white
                    : tone.withValues(alpha: .62),
              ),
              boxShadow: const [
                BoxShadow(
                  color: Colors.black38,
                  blurRadius: 7,
                  offset: Offset(0, 2),
                ),
              ],
            ),
            child: Center(
              child: CustomPaint(
                size: const Size.square(18),
                painter: SceneMark(value, active ? ink : tone),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _lens() {
    final dial = widget.dial;
    final current = widget.selection;
    final face = _preview ?? current;
    final ink = Color(face.shadow);
    return _at(
      dial.center,
      extent: dial.radius * 2,
      Semantics(
        label: 'Scene',
        value:
            '${current.title}, ${current.index + 1} of ${Landscape.values.length}',
        liveRegion: true,
        button: true,
        onTapHint: 'Next scene',
        onTap: () => widget.onStep(1),
        excludeSemantics: true,
        child: GlassControl(
          motion: widget.motion,
          key: const ValueKey('scene-glass-control'),
          child: DecoratedBox(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: ink.withValues(alpha: .65),
                  blurRadius: 20,
                  offset: const Offset(0, 7),
                ),
              ],
            ),
            child: GlassLens(
              scene: widget.scene,
              layers: widget.layers,
              scroll: widget.scroll,
              radius: dial.radius,
              child: TextButton(
                style: ButtonStyle(
                  shape: const WidgetStatePropertyAll(CircleBorder()),
                  padding: const WidgetStatePropertyAll(EdgeInsets.all(6)),
                  side: focusBorder(
                    context,
                    Colors.transparent,
                    highlight: false,
                  ),
                ),
                onPressed: () => widget.onStep(1),
                child: ClipOval(
                  child: AnimatedSwitcher(
                    duration: widget.motion
                        ? const Duration(milliseconds: 180)
                        : Duration.zero,
                    switchInCurve: Curves.easeOut,
                    child: _DialFace(
                      key: ValueKey(face),
                      landscape: face,
                      preview: face != current,
                      scene: widget.scene,
                      large: dial == SceneDial.side,
                      motion: widget.motion,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final dial = widget.dial;
    // Scope the shortcuts so the sculpture keeps its own arrow key controls.
    return CallbackShortcuts(
      bindings: {
        for (final key in [
          LogicalKeyboardKey.arrowLeft,
          LogicalKeyboardKey.arrowUp,
        ])
          SingleActivator(key): () => widget.onStep(-1),
        for (final key in [
          LogicalKeyboardKey.arrowRight,
          LogicalKeyboardKey.arrowDown,
        ])
          SingleActivator(key): () => widget.onStep(1),
      },
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        dragStartBehavior: DragStartBehavior.down,
        onPanStart: (_) => _drag = Offset.zero,
        onPanUpdate: (event) => _drag += event.delta,
        onPanEnd: _endDrag,
        child: SizedBox.fromSize(
          size: dial.size,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned.fill(
                child: TweenAnimationBuilder<double>(
                  tween: Tween(end: widget.selection.index.toDouble()),
                  duration: widget.motion
                      ? const Duration(milliseconds: 520)
                      : Duration.zero,
                  curve: Curves.easeInOutCubic,
                  builder: (context, index, _) => CustomPaint(
                    painter: _Orbit(dial, index, Color(widget.selection.glint)),
                  ),
                ),
              ),
              _lens(),
              _arrow(-1),
              for (final value in Landscape.values) _stop(value),
              _arrow(1),
            ],
          ),
        ),
      ),
    );
  }
}

/// A hover only decodes a thumbnail. It never starts a scene transition or
/// writes to preferences. The selected landscape always reuses its sampler.
class _DialFace extends StatelessWidget {
  const _DialFace({
    super.key,
    required this.landscape,
    required this.preview,
    required this.scene,
    required this.large,
    required this.motion,
  });
  final Landscape landscape;
  final bool preview;
  final Scene? scene;
  final bool large;
  final bool motion;

  @override
  Widget build(BuildContext context) {
    final ink = Color(landscape.shadow);
    final pending = !preview && scene?.landscape != landscape;
    return Stack(
      fit: StackFit.expand,
      children: [
        if (preview)
          Image.asset(
            'assets/${landscape.asset}.png',
            cacheWidth: 256,
            fit: BoxFit.cover,
            errorBuilder: (_, _, _) => ColoredBox(color: ink),
          )
        else if (scene != null)
          RawImage(
            image: scene!.image,
            fit: BoxFit.cover,
            filterQuality: FilterQuality.medium,
          ),
        DecoratedBox(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: Colors.white54),
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Colors.white30,
                Colors.transparent,
                ink.withValues(alpha: .8),
                ink,
              ],
              stops: const [0, .38, .74, 1],
            ),
          ),
        ),
        if (pending && motion)
          const Center(
            child: SizedBox.square(
              dimension: 18,
              child: CircularProgressIndicator(
                strokeWidth: 1.6,
                color: Colors.white,
              ),
            ),
          )
        else
          Align(
            alignment: const Alignment(0, .38),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  landscape.title,
                  maxLines: 1,
                  style: TextStyle(
                    color: Colors.white,
                    fontFamily: landscape.display,
                    fontWeight: landscape.weight,
                    fontSize: large ? 17 : 15,
                    letterSpacing: -.3,
                    height: 1.15,
                    shadows: const [Shadow(color: Colors.black, blurRadius: 5)],
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _Orbit extends CustomPainter {
  const _Orbit(this.dial, this.index, this.accent);
  final SceneDial dial;
  final double index;
  final Color accent;

  @override
  void paint(Canvas canvas, Size size) {
    final center = dial.center;
    final radius = dial.orbit;
    final track = Path();
    // Etch the arc and minute marks into the space between the four stops.
    track.addArc(
      Rect.fromCircle(center: center, radius: radius),
      dial.direction - 1.36,
      2.72,
    );
    for (var i = -17; i <= 17; i++) {
      final angle = dial.direction + i * math.pi / 36;
      final unit = Offset.fromDirection(angle);
      final start = center + unit * (radius - 4);
      final end = start - unit * (i % 4 == 0 ? 6 : 2);
      track.moveTo(start.dx, start.dy);
      track.lineTo(end.dx, end.dy);
    }
    final pen = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    canvas.drawPath(
      track,
      pen
        ..strokeWidth = 2
        ..color = Colors.black26,
    );
    canvas.drawPath(
      track,
      pen
        ..strokeWidth = 1
        ..color = Colors.white70,
    );
    final marker = dial.stop(index);
    canvas.drawCircle(
      marker,
      19,
      Paint()
        ..color = accent.withValues(alpha: .48)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 9),
    );
    canvas.drawCircle(
      marker,
      20,
      pen
        ..strokeWidth = 1.5
        ..color = accent,
    );
  }

  @override
  bool shouldRepaint(_Orbit old) =>
      old.index != index || old.accent != accent || old.dial != dial;
}
