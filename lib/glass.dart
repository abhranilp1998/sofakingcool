import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

import 'knot.dart';
import 'landscape.dart';

class Scene {
  Scene(
    this.image,
    this.shader,
    this.knot, {
    this.water,
    this.mirror,
    this.lens,
    this.landscape = Landscape.lake,
  });

  final Landscape landscape;
  final ui.FragmentShader? water;
  final ui.FragmentShader? mirror;
  final ui.FragmentShader? lens;
  final frame = ValueNotifier<KnotFrame?>(null);
  void reflect(KnotFrame value) => frame.value = value;

  final ui.Image image;
  final ui.FragmentShader? shader;
  final ui.FragmentShader? knot;

  // The panel and the sculpture sample the same centered BoxFit.cover crop
  // as the full-screen RawImage, including the off-screen part of the photo.
  Rect imageBounds(Size viewport) {
    final scale = math.max(
      viewport.width / image.width,
      viewport.height / image.height,
    );
    return Rect.fromCenter(
      center: viewport.center(Offset.zero),
      width: image.width * scale,
      height: image.height * scale,
    );
  }

  static Future<Scene> load({Landscape landscape = Landscape.lake}) async {
    final data = await rootBundle.load('assets/${landscape.asset}.png');
    final codec = await ui.instantiateImageCodec(Uint8List.sublistView(data));
    final image = (await codec.getNextFrame()).image;
    codec.dispose();
    Future<ui.FragmentShader?> shaderFor(String path) async {
      try {
        final program = await ui.FragmentProgram.fromAsset(path);
        return program.fragmentShader()..setImageSampler(0, image);
      } catch (error) {
        debugPrint('Using fallback for $path. $error');
        return null;
      }
    }

    final shaders = await Future.wait([
      shaderFor('shaders/liquid.frag'),
      shaderFor('shaders/knot.frag'),
      shaderFor('shaders/water.frag'),
      shaderFor('shaders/knot.frag'),
      shaderFor('shaders/liquid.frag'),
    ]);
    return Scene(
      image,
      shaders[0],
      shaders[1],
      landscape: landscape,
      water: shaders[2],
      mirror: shaders[3],
      lens: shaders[4],
    );
  }

  void dispose() {
    shader?.dispose();
    knot?.dispose();
    frame.dispose();
    water?.dispose();
    mirror?.dispose();
    lens?.dispose();
    image.dispose();
  }
}

/// The selector has its own sampler and uniforms. Sharing a shader instance
/// with the large pane would overwrite its crop and pointer position.
class GlassLens extends StatelessWidget {
  const GlassLens({
    super.key,
    required this.scene,
    required this.scroll,
    required this.child,
  });
  final Scene? scene;
  final ScrollController scroll;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final viewport = MediaQuery.sizeOf(context);
    Offset origin() =>
        (context.findRenderObject()! as RenderBox).localToGlobal(Offset.zero);
    return RepaintBoundary(
      child: CustomPaint(
        painter: _Pane(
          scene,
          viewport,
          27,
          Offset.zero,
          Offset.zero,
          0,
          Offset.zero,
          0,
          0,
          origin,
          scroll,
          lens: true,
        ),
        child: child,
      ),
    );
  }
}

class Glass extends StatefulWidget {
  const Glass({
    super.key,
    required this.scene,
    required this.motion,
    required this.scroll,
    required this.pointer,
    required this.builder,
  });

  final Scene? scene;
  final bool motion;
  final ScrollController scroll;
  final ValueListenable<Offset?> pointer;
  final Widget Function(ValueListenable<Offset> tilt) builder;

  @override
  State<Glass> createState() => _GlassState();
}

class _GlassState extends State<Glass> with SingleTickerProviderStateMixin {
  late final Ticker ticker = createTicker(_tick);
  final frame = ValueNotifier(0);
  final tiltSignal = ValueNotifier(Offset.zero);
  Duration previous = Duration.zero;
  Offset tilt = Offset.zero;
  Offset target = Offset.zero;
  Offset velocity = Offset.zero;
  Offset? pointer;
  Offset trail = Offset.zero;
  double power = 0;
  double goal = 0;
  double phase = 0;
  double swell = 0;

  @override
  void initState() {
    super.initState();
    widget.pointer.addListener(_track);
  }

  void _track() {
    if (!widget.motion) return;
    final position = widget.pointer.value;
    if (position == null) {
      target = Offset.zero;
      goal = 0;
    } else {
      // Tilt uses the whole viewport. The lens and its wake stay in panel space.
      final view = MediaQuery.sizeOf(context);
      final local = position - _origin();
      if (goal == 0) {
        trail = local;
        swell = .45;
      }
      pointer = local;
      target = Offset(
        2 * position.dx / view.width - 1,
        2 * position.dy / view.height - 1,
      );
      goal = 1;
    }
    if (!ticker.isActive) {
      previous = Duration.zero;
      ticker.start();
    }
  }

  void _tick(Duration elapsed) {
    final dt = ((elapsed - previous).inMicroseconds / 1e6).clamp(0.0, .1);
    previous = elapsed;
    // Exact damped spring step. The glass overshoots slightly and settles
    // with the same timing at different screen refresh rates.
    const rate = 13.0;
    final falloff = math.exp(-rate * dt);
    final c = falloff * math.cos(rate * dt);
    final s = falloff * math.sin(rate * dt);
    final offset = tilt - target;
    tilt = target + offset * (c + s) + velocity * (s / rate);
    velocity = velocity * (c - s) - offset * (2 * rate * s);
    power += (goal - power) * (1 - math.exp(-15 * dt));

    final distance = (pointer ?? trail) - trail;
    trail += distance * (1 - math.exp(-10 * dt));
    final wave = (distance.distance / 110).clamp(0.0, 1.0);
    swell += (wave - swell) * (1 - math.exp(-(wave > swell ? 18 : 5) * dt));
    phase = (phase + dt * 9) % (2 * math.pi);

    if ((tilt - target).distance < .001 &&
        velocity.distance < .01 &&
        (power - goal).abs() < .001 &&
        swell < .004) {
      tilt = target;
      velocity = Offset.zero;
      power = goal;
      swell = 0;
      trail = pointer ?? trail;
      ticker.stop();
    }
    tiltSignal.value = tilt;
    frame.value++;
  }

  @override
  void didUpdateWidget(Glass oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.pointer != widget.pointer) {
      oldWidget.pointer.removeListener(_track);
      widget.pointer.addListener(_track);
    }
    if (!widget.motion) {
      ticker.stop();
      tiltSignal.value = tilt = target = velocity = Offset.zero;
      power = goal = swell = 0;
      pointer = null;
    }
  }

  @override
  void dispose() {
    widget.pointer.removeListener(_track);
    ticker.dispose();
    frame.dispose();
    tiltSignal.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final viewport = MediaQuery.sizeOf(context);
    final colors = Theme.of(context).colorScheme;
    final radius = viewport.width < 580 ? 30.0 : 42.0;
    // The pointer, content, semantics and hit areas never inherit the tilt.
    return Stack(
      children: [
        Positioned.fill(
          child: IgnorePointer(
            child: AnimatedBuilder(
              animation: frame,
              builder: (_, _) {
                final ax = -tilt.dy * .085;
                final ay = tilt.dx * .09;
                return Transform(
                  alignment: Alignment.center,
                  transform: Matrix4.identity()
                    ..setEntry(3, 2, tilt == Offset.zero ? 0 : .0008)
                    ..rotateX(ax)
                    ..rotateY(ay),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(radius),
                      boxShadow: [
                        BoxShadow(
                          color: colors.onPrimary.withValues(alpha: .39),
                          blurRadius: 50,
                          offset: Offset(-tilt.dx * 12, 24 - tilt.dy * 10),
                        ),
                      ],
                    ),
                    child: CustomPaint(
                      painter: _Pane(
                        widget.scene,
                        viewport,
                        radius,
                        Offset(ax, ay),
                        pointer ?? Offset.zero,
                        power,
                        trail,
                        phase,
                        swell,
                        _origin,
                        widget.scroll,
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
        RepaintBoundary(child: widget.builder(tiltSignal)),
      ],
    );
  }

  Offset _origin() =>
      (context.findRenderObject()! as RenderBox).localToGlobal(Offset.zero);
}

class _Pane extends CustomPainter {
  _Pane(
    this.scene,
    this.viewport,
    this.radius,
    this.angles,
    this.pointer,
    this.power,
    this.trail,
    this.phase,
    this.swell,
    this.origin,
    ScrollController scroll, {
    this.lens = false,
  }) : super(repaint: Listenable.merge([scroll, if (!lens) scene?.frame]));
  final bool lens;
  final Scene? scene;
  final Size viewport;
  final double radius;
  final Offset angles;
  final Offset pointer;
  final double power;
  final Offset trail;
  final double phase;
  final double swell;
  final Offset Function() origin;

  @override
  void paint(Canvas canvas, Size size) {
    final shader = lens ? scene?.lens : scene?.shader;
    if (shader == null) {
      final rect = RRect.fromRectAndRadius(
        Offset.zero & size,
        Radius.circular(radius),
      );
      canvas.drawRRect(rect, Paint()..color = const Color(0xDF172854));
      canvas.drawRRect(
        rect,
        Paint()
          ..style = PaintingStyle.stroke
          ..color = Colors.white60,
      );
      return;
    }
    final extent = scene!.imageBounds(viewport);
    final top = origin();
    final ink = Color(scene!.landscape.shadow);
    final params = [
      size.width,
      size.height,
      top.dx,
      top.dy,
      extent.width,
      extent.height,
      extent.left,
      extent.top,
      angles.dx,
      angles.dy,
      pointer.dx,
      pointer.dy,
      power,
      radius,
      trail.dx,
      trail.dy,
      phase,
      swell,
      ink.r,
      ink.g,
      ink.b,
      scene!.landscape.shore,
      scene!.landscape.index.toDouble(),
      scene!.frame.value?.time ?? 0.0,
    ];
    for (var i = 0; i < params.length; i++) {
      shader.setFloat(i, params[i]);
    }
    canvas.drawRect(Offset.zero & size, Paint()..shader = shader);
  }

  @override
  bool shouldRepaint(_Pane old) =>
      scene != old.scene ||
      viewport != old.viewport ||
      power != old.power ||
      pointer != old.pointer ||
      trail != old.trail ||
      phase != old.phase ||
      swell != old.swell ||
      angles != old.angles ||
      radius != old.radius;
}
