import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

import 'knot.dart';
import 'landscape.dart';
import 'sculpture.dart';

class Scene {
  Scene(
    this.image,
    this.shader,
    this.knot, {
    this.water,
    this.mirror,
    this.cardMirror,
    this.lens,
    this.landscape = Landscape.lake,
  }) {
    sampleLandscapes(const {});
  }

  // Keep the shader slot of each landscape stable. During an interrupted
  // transition the sculpture can contain parts of three or four landscapes.
  void sampleLandscapes(Map<Landscape, Scene> loaded) {
    for (final value in Landscape.values) {
      final texture = loaded[value]?.image ?? image;
      knot?.setImageSampler(value.index, texture);
      mirror?.setImageSampler(value.index, texture);
    }
  }

  // A single camera and waterline follow the visible mixture. Each sampler
  // then maps back to its own centered BoxFit.cover crop.
  KnotProjection project(
    Size viewport,
    List<SceneLayer> layers,
    Sculpture form,
  ) {
    if (layers.isEmpty) {
      return (
        bounds: imageBounds(viewport),
        shore: landscape.shore,
        scales: const <Offset>[],
      );
    }
    final weights = form.weights;
    final crops = List<Rect?>.filled(weights.length, null);
    double width = 0, height = 0, horizon = 0;
    for (final layer in layers) {
      final value = layer.scene.landscape;
      final crop = layer.scene.imageBounds(viewport);
      crops[value.index] = crop;
      final weight = weights[value.index];
      width += weight * crop.width;
      height += weight * crop.height;
      horizon += weight * (crop.top + crop.height * value.shore);
    }
    final bounds = Rect.fromCenter(
      center: viewport.center(Offset.zero),
      width: width,
      height: height,
    );
    return (
      bounds: bounds,
      shore: (horizon - bounds.top) / height,
      scales: [
        for (final crop in crops)
          crop == null
              ? const Offset(1, 1)
              : Offset(width / crop.width, height / crop.height),
      ],
    );
  }

  final Landscape landscape;
  final ui.FragmentShader? water;
  final ui.FragmentShader? mirror;
  final ui.FragmentShader? cardMirror;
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
      shaderFor('shaders/card_reflection.frag'),
    ]);
    return Scene(
      image,
      shaders[0],
      shaders[1],
      landscape: landscape,
      water: shaders[2],
      mirror: shaders[3],
      lens: shaders[4],
      cardMirror: shaders[5],
    );
  }

  void dispose() {
    shader?.dispose();
    knot?.dispose();
    frame.dispose();
    water?.dispose();
    mirror?.dispose();
    cardMirror?.dispose();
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
    required this.layers,
    required this.scroll,
    required this.child,
    required this.radius,
  });
  final double radius;
  final Scene? scene;
  final List<SceneLayer> layers;
  final ScrollController scroll;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final viewport = MediaQuery.sizeOf(context);
    Offset origin() =>
        (context.findRenderObject()! as RenderBox).localToGlobal(Offset.zero);
    Widget lens(Scene? layer, double opacity) => CustomPaint(
      key: ObjectKey(layer),
      painter: _Pane(
        layer,
        viewport,
        radius,
        Offset.zero,
        Offset.zero,
        0,
        const [],
        origin,
        scroll,
        lens: true,
        opacity: opacity,
      ),
    );
    return RepaintBoundary(
      child: Stack(
        children: [
          Positioned.fill(child: _blendGlass(scene, layers, lens)),
          child,
        ],
      ),
    );
  }
}

typedef SceneLayer = ({Scene scene, double opacity});

// Both glass surfaces must follow the landscape even during a second swipe.
// Keep interactive content outside the blend so it has only one hit target.
Widget _blendGlass(
  Scene? scene,
  List<SceneLayer> layers,
  Widget Function(Scene?, double) paint,
) {
  if (layers.isEmpty) return paint(scene, 1);
  return Stack(
    fit: StackFit.expand,
    children: [for (final layer in layers) paint(layer.scene, layer.opacity)],
  );
}

typedef GlassLight = ({Offset position, double power});
typedef _Wave = ({Offset center, double age, double amplitude});

class Glass extends StatefulWidget {
  const Glass({
    super.key,
    required this.scene,
    required this.motion,
    required this.scroll,
    required this.pointer,
    required this.builder,
    this.layers = const [],
    this.planeKey,
  });

  final Scene? scene;
  final bool motion;
  final ScrollController scroll;
  final ValueListenable<Offset?> pointer;
  final Widget Function(
    ValueListenable<Offset> tilt,
    ValueListenable<GlassLight> light,
  )
  builder;
  final List<SceneLayer> layers;
  final GlobalKey? planeKey;

  @override
  State<Glass> createState() => _GlassState();
}

class _GlassState extends State<Glass> with SingleTickerProviderStateMixin {
  late final Ticker ticker = createTicker(_tick);
  final frame = ValueNotifier(0);
  final tiltSignal = ValueNotifier(Offset.zero);
  final lightSignal = ValueNotifier<GlassLight>((
    position: Offset.zero,
    power: 0,
  ));
  Duration previous = Duration.zero;
  Offset tilt = Offset.zero;
  Offset target = Offset.zero;
  Offset velocity = Offset.zero;
  Offset? pointer;
  Offset light = Offset.zero;
  Offset lean = Offset.zero;
  Offset leverage = Offset.zero;
  double power = 0;
  double goal = 0;
  List<_Wave> waves = const [];
  Offset? lastDrop;
  double sinceDrop = 1;

  @override
  void initState() {
    super.initState();
    widget.pointer.addListener(_track);
    widget.scroll.addListener(_track);
  }

  void _track() {
    if (!widget.motion) return;
    final position = widget.pointer.value;
    final view = MediaQuery.sizeOf(context);
    if (position == null || !(Offset.zero & view).contains(position)) {
      target = Offset.zero;
      goal = 0;
    } else {
      // The sculpture follows the full viewport. Local leverage makes
      // crossing the panel feel consistent even in a very tall window.
      final size = context.size!;
      final local = position - _origin();
      final relative = local - size.center(Offset.zero);
      final outside = Offset(
        math.max(0, relative.dx.abs() - size.width / 2),
        math.max(0, relative.dy.abs() - size.height / 2),
      );
      goal = math.exp(-outside.distanceSquared / 9000);
      leverage = Offset(
        (relative.dx * 2 / size.width).clamp(-1.0, 1.0),
        (relative.dy * 2 / size.height).clamp(-1.0, 1.0),
      );
      if (power < .01) light = local;
      pointer = local;
      target = Offset(
        2 * position.dx / view.width - 1,
        2 * position.dy / view.height - 1,
      );
    }
    if (!ticker.isActive) {
      previous = Duration.zero;
      ticker.start();
    }
  }

  void _tick(Duration elapsed) {
    final dt = ((elapsed - previous).inMicroseconds / 1e6).clamp(0.0, .1);
    previous = elapsed;
    // Critically damped motion keeps the type still at the end of a sweep.
    // The liquid wake can keep moving after the plane has settled.
    const rate = 23.0;
    final falloff = math.exp(-rate * dt);
    final offset = tilt - target;
    final impulse = velocity + offset * rate;
    tilt = target + (offset + impulse * dt) * falloff;
    velocity = (velocity - impulse * (rate * dt)) * falloff;
    power += (goal - power) * (1 - math.exp(-17 * dt));
    lean = Offset.lerp(lean, leverage * goal, 1 - math.exp(-14 * dt))!;
    final distance = (pointer ?? light) - light;
    light += distance * (1 - math.exp(-38 * dt));

    // A moving fingertip leaves disturbances behind in the material. Their
    // centers stay put when the pointer changes direction or exits the card.
    sinceDrop = math.min(.16, sinceDrop + dt);
    final travel = (light - (lastDrop ?? light)).distance;
    final emit =
        goal > .35 && sinceDrop >= .085 && (lastDrop == null || travel > 12);
    if (emit || waves.isNotEmpty) {
      waves = [
        if (emit)
          (
            center: light,
            age: 0.0,
            amplitude: lastDrop == null
                ? .32
                : (travel / sinceDrop / 850).clamp(.12, 1.0),
          ),
        for (final wave in waves.take(emit ? 3 : 4))
          if (wave.age + dt < .62)
            (
              center: wave.center,
              age: wave.age + dt,
              amplitude: wave.amplitude,
            ),
      ];
    }
    if (emit) {
      sinceDrop = 0;
      lastDrop = light;
    } else if (goal < .01) {
      lastDrop = null;
    }
    if ((tilt - target).distance < .001 &&
        velocity.distance < .01 &&
        (power - goal).abs() < .001 &&
        (lean - leverage * goal).distance < .001 &&
        distance.distance < .05 &&
        waves.isEmpty) {
      tilt = target;
      velocity = Offset.zero;
      power = goal;
      lean = leverage * goal;
      light = pointer ?? light;
      ticker.stop();
    }
    tiltSignal.value = tilt;
    lightSignal.value = (position: _origin() + light, power: power);
    frame.value++;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final size = MediaQuery.sizeOf(context);
    if (size != _viewport) {
      _viewport = size;
      waves = const [];
      lastDrop = null;
      _refreshPointer();
    }
  }

  Size? _viewport;

  void _refreshPointer() {
    if (widget.pointer.value == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _track();
    });
  }

  @override
  void didUpdateWidget(Glass oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.pointer != widget.pointer) {
      oldWidget.pointer.removeListener(_track);
      widget.pointer.addListener(_track);
    }
    if (oldWidget.scroll != widget.scroll) {
      oldWidget.scroll.removeListener(_track);
      widget.scroll.addListener(_track);
    }
    if (widget.motion && !oldWidget.motion) _refreshPointer();
    if (!widget.motion) {
      ticker.stop();
      tiltSignal.value = tilt = target = velocity = Offset.zero;
      power = goal = 0;
      lightSignal.value = (position: Offset.zero, power: 0);
      light = lean = leverage = Offset.zero;
      waves = const [];
      lastDrop = null;
      sinceDrop = 1;
      pointer = null;
    }
  }

  @override
  void dispose() {
    widget.pointer.removeListener(_track);
    widget.scroll.removeListener(_track);
    ticker.dispose();
    frame.dispose();
    tiltSignal.dispose();
    lightSignal.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final viewport = MediaQuery.sizeOf(context);
    final colors = Theme.of(context).colorScheme;
    final radius = viewport.width < 580 ? 30.0 : 42.0;
    // One perspective and one pivot for the glass, type, sculpture and hit
    // tests. Cache the layout while the spring updates the whole plane.
    return AnimatedBuilder(
      animation: frame,
      child: RepaintBoundary(child: widget.builder(tiltSignal, lightSignal)),
      builder: (_, content) {
        final ax = -tilt.dy * .052 - lean.dy * .075;
        final ay = tilt.dx * .062 + lean.dx * .065;
        final shift = Offset(tilt.dx * 5, tilt.dy * 3 - power * 4);
        Widget pane(Scene? scene, double opacity) => CustomPaint(
          key: ObjectKey(scene),
          painter: _Pane(
            scene,
            viewport,
            radius,
            Offset(ax, ay),
            light - shift,
            power,
            waves,
            () => _origin() + shift,
            widget.scroll,
            opacity: opacity,
          ),
        );
        return Transform(
          key: const ValueKey('glass-plane'),
          alignment: Alignment.center,
          transform: Matrix4.translationValues(shift.dx, shift.dy, 0)
            ..multiply(
              Matrix4.identity()
                ..setEntry(3, 2, ax == 0 && ay == 0 ? 0 : .00042)
                ..rotateX(ax)
                ..rotateY(ay),
            ),
          child: Stack(
            key: widget.planeKey,
            children: [
              Positioned.fill(
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(radius),
                      boxShadow: [
                        BoxShadow(
                          color: colors.onPrimary.withValues(alpha: .39),
                          blurRadius: 45 + 12 * power,
                          offset: Offset(
                            -tilt.dx * 12 - lean.dx * 9,
                            22 + 8 * power - tilt.dy * 10 - lean.dy * 8,
                          ),
                        ),
                      ],
                    ),
                    child: _blendGlass(widget.scene, widget.layers, pane),
                  ),
                ),
              ),
              content!,
            ],
          ),
        );
      },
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
    this.waves,
    this.origin,
    ScrollController scroll, {
    this.lens = false,
    required this.opacity,
  }) : super(repaint: Listenable.merge([scroll, if (!lens) scene?.frame]));
  final bool lens;
  final double opacity;
  final Scene? scene;
  final Size viewport;
  final double radius;
  final Offset angles;
  final Offset pointer;
  final double power;
  final List<_Wave> waves;
  final Offset Function() origin;

  @override
  void paint(Canvas canvas, Size size) {
    final shader = lens ? scene?.lens : scene?.shader;
    if (shader == null) {
      final rect = RRect.fromRectAndRadius(
        Offset.zero & size,
        Radius.circular(radius),
      );
      canvas.drawRRect(
        rect,
        Paint()
          ..color = const Color(0xDF172854).withValues(alpha: .875 * opacity),
      );
      canvas.drawRRect(
        rect,
        Paint()
          ..style = PaintingStyle.stroke
          ..color = Colors.white60.withValues(alpha: .6 * opacity),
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
      for (final wave in waves) ...[
        wave.center.dx,
        wave.center.dy,
        wave.age,
        wave.amplitude,
      ],
      for (var i = waves.length; i < 4; i++) ...[0.0, 0.0, 0.0, 0.0],
      ink.r,
      ink.g,
      ink.b,
      scene!.landscape.shore,
      scene!.landscape.index.toDouble(),
      scene!.frame.value?.time ?? 0.0,
      lens ? 1.0 : 0.0,
      opacity,
    ];
    for (var i = 0; i < params.length; i++) {
      shader.setFloat(i, params[i]);
    }
    canvas.drawRect(Offset.zero & size, Paint()..shader = shader);
  }

  @override
  bool shouldRepaint(_Pane old) =>
      opacity != old.opacity ||
      scene != old.scene ||
      viewport != old.viewport ||
      power != old.power ||
      pointer != old.pointer ||
      waves != old.waves ||
      angles != old.angles ||
      radius != old.radius;
}
