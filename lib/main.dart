import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

import 'card_reflection.dart';
import 'glass.dart';
import 'glass_control.dart';
import 'glass_pointer.dart';
import 'knot.dart';
import 'projects.dart';
import 'landscape.dart';
import 'scene_preference.dart';
import 'scene_switcher.dart';
import 'sculpture.dart';
import 'water.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final initial = await ScenePreference.read(
    preview: kIsWeb ? Uri.base.queryParameters['scene'] : null,
  );
  runApp(Portfolio(landscape: initial));
}

class Portfolio extends StatelessWidget {
  const Portfolio({super.key, this.landscape = Landscape.lake});
  final Landscape landscape;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Abhranil Paul · SofaKingCool',
      theme: landscape.theme,
      home: Profile(landscape: landscape),
    );
  }
}

class Profile extends StatefulWidget {
  const Profile({
    super.key,
    this.landscape = Landscape.lake,
    this.load = Scene.load,
  });
  final Future<Scene> Function({required Landscape landscape}) load;
  final Landscape landscape;

  @override
  State<Profile> createState() => _ProfileState();
}

class _ProfileState extends State<Profile> with SingleTickerProviderStateMixin {
  late Landscape selected = widget.landscape;
  late ThemeData theme = widget.landscape.theme;
  ThemeData? _fromTheme;
  late Sculpture _start = Sculpture.forms[widget.landscape.index];
  late Sculpture _startType = _start;
  late Sculpture _settledType = _startType;
  late final Ticker _ticker = createTicker(_tick);
  final _fade = ValueNotifier(1.0);
  Duration _lastTick = Duration.zero;
  static const _duration = Duration(milliseconds: 1100);

  // The renderer can pause while uploading a photo, compiling a shader, or
  // resuming a background tab. Don't skip through the morph on the next frame.
  void _tick(Duration elapsed) {
    final dt = (elapsed - _lastTick).inMicroseconds.clamp(0, 50000);
    _lastTick = elapsed;
    final progress = _fade.value + dt / _duration.inMicroseconds;
    if (progress >= .999999) {
      _ticker.stop();
      _fade.value = 1;
    } else {
      _fade.value = progress;
    }
  }

  double get _progress => Curves.easeInOutSine.transform(_fade.value);
  Sculpture get _goal =>
      Sculpture.forms[(scene?.landscape ?? widget.landscape).index];
  Sculpture get _shape => _start.toward(_goal, _progress);
  // Dissolve font faces in a shorter window. Retarget the actual mixture
  // on interruption, just like the 3D surface, without blanking the copy.
  Sculpture get _type {
    // If an input lands during the brief dissolve, finish it immediately.
    // Otherwise the next transition would hold two faces for 420 ms.
    final settled = _startType.toward(
      _settledType,
      const Interval(0, .10, curve: Curves.easeOut).transform(_fade.value),
    );
    return settled.toward(
      _goal,
      const Interval(.38, .62, curve: Curves.easeInOut).transform(_fade.value),
    );
  }

  ThemeData get _currentTheme {
    final from = _fromTheme;
    if (from == null || _fade.value == 1) return theme;
    final base = _fade.value < .5 ? from : theme;
    return base.copyWith(
      colorScheme: ColorScheme.lerp(
        from.colorScheme,
        theme.colorScheme,
        _progress,
      ),
      scaffoldBackgroundColor: Color.lerp(
        from.scaffoldBackgroundColor,
        theme.scaffoldBackgroundColor,
        _progress,
      ),
    );
  }

  int _request = 0;
  final _cache = <Landscape, Scene>{};
  final _loading = <Landscape, Future<Scene>>{};

  Future<Scene> _decode(Landscape target) async {
    try {
      final next = await widget.load(landscape: target);
      if (mounted) {
        _cache[target] = next;
      } else {
        next.dispose();
      }
      return next;
    } finally {
      _loading.remove(target);
    }
  }

  Future<Scene> _requestScene(Landscape target) {
    final cached = _cache[target];
    if (cached != null) return Future.value(cached);
    return _loading.putIfAbsent(target, () => _decode(target));
  }

  Scene? scene;
  final scroll = ScrollController();
  final pointer = GlassPointer();
  final reflection = CardReflection();
  bool motion = true;

  @override
  void initState() {
    super.initState();
    _load(selected, persist: false);
  }

  Future<void> _load(Landscape target, {bool persist = true}) async {
    final id = ++_request;
    if (target != selected) setState(() => selected = target);
    Scene next;
    try {
      next = _cache[target] ?? await _requestScene(target);
    } catch (error) {
      if (!mounted || id != _request) return;
      debugPrint('Scene unavailable: $error');
      setState(() => selected = scene?.landscape ?? widget.landscape);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not load ${target.title}. Try again.')),
      );
      if (scene == null && target != widget.landscape) {
        await _load(widget.landscape, persist: false);
      }
      return;
    }
    // A late decode can be reused, but only the latest input may transition.
    if (!mounted || id != _request || next == scene) return;
    final animate =
        scene != null && motion && !MediaQuery.disableAnimationsOf(context);
    _start = _shape;
    _startType = _type;
    final weights = _startType.weights;
    _settledType = Sculpture.forms[weights.indexOf(weights.reduce(math.max))];
    _fromTheme = animate ? _currentTheme : null;
    next.sampleLandscapes(_cache);
    setState(() {
      // A cached scene may still hold the pose from its last visit.
      next.frame.value = scene?.frame.value;
      scene = next;
      theme = target.theme;
    });
    _ticker.stop();
    if (animate) {
      _lastTick = Duration.zero;
      _fade.value = 0;
      _ticker.start();
    } else {
      _fade.value = 1;
    }
    if (persist) unawaited(ScenePreference.save(target));
  }

  // Convert the current volume weights to source-over alpha. On rapid
  // switches this keeps even a partial third landscape in the glass and sky.
  List<SceneLayer> _layers(Sculpture form) {
    final weights = form.weights;
    var total = 0.0;
    final result = <SceneLayer>[];
    for (final entry in _cache.entries) {
      final weight = weights[entry.key.index];
      if (weight <= 0) continue;
      total += weight;
      result.add((scene: entry.value, opacity: weight / total));
    }
    return result;
  }

  void _reflect(KnotFrame frame) {
    scene?.reflect(frame);
    if (_fade.value < 1) {
      for (final cached in _cache.values) {
        if (cached != scene) cached.reflect(frame);
      }
    }
  }

  void _finishTransition() {
    _ticker.stop();
    _fade.value = 1;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // System animation preferences can change while a morph is underway.
    if (_fade.value < 1 && MediaQuery.disableAnimationsOf(context)) {
      _finishTransition();
    }
  }

  void _toggleMotion() {
    setState(() => motion = !motion);
    if (!motion) _finishTransition();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _fade.dispose();
    reflection.dispose();
    for (final item in _cache.values) {
      item.dispose();
    }
    pointer.dispose();
    scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final animate = motion && !MediaQuery.disableAnimationsOf(context);
    // Reveal the first page as one layer. Keep this outside the scene
    // animation so changing a landscape never replays the entrance.
    return TweenAnimationBuilder<double>(
      duration: const Duration(milliseconds: 420),
      curve: Curves.easeInOut,
      tween: Tween(begin: animate ? 0.0 : 1.0, end: 1.0),
      builder: (context, value, page) => ColoredBox(
        color: Color(widget.landscape.shadow),
        child: Opacity(
          key: const ValueKey('profile-entrance'),
          opacity: animate ? value : 1,
          alwaysIncludeSemantics: true,
          child: page,
        ),
      ),
      child: AnimatedBuilder(
        animation: _fade,
        builder: (context, _) => Theme(
          data: animate ? _currentTheme : theme,
          child: Builder(builder: _page),
        ),
      ),
    );
  }

  Widget _page(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final reduce = MediaQuery.disableAnimationsOf(context);
    final enabled = motion && !reduce;
    final size = MediaQuery.sizeOf(context);
    // Portrait tablets have room for a taller sculpture and a centered dial.
    final tablet =
        size.width >= 620 &&
        size.width < 960 &&
        size.height >= size.width * 1.16;
    final narrow = size.width < 620 || tablet;
    final type = enabled ? _type : _goal;
    final room = ((size.height - (narrow ? 600 : 490)) / (narrow ? 200 : 210))
        .clamp(0.0, 1.0);
    final gap = narrow ? 16.0 : 38.0;
    final short = !narrow && size.height < 410;
    final bar = short ? 48.0 : 54.0 + room * (narrow ? 30 : 50);
    const maxCardWidth = 848.0;
    final transitioning = enabled && _fade.value < 1;
    final form = enabled
        ? _shape
        : Sculpture.forms[(scene?.landscape ?? widget.landscape).index];
    final layers = transitioning ? _layers(form) : const <SceneLayer>[];
    final projection = scene?.project(size, layers, form);
    if (scene?.cardMirror != null && identical(type, _goal)) {
      reflection.prepare(
        size,
        MediaQuery.textScalerOf(context),
        Theme.of(context).textTheme.headlineMedium!.fontFamily,
        enabled,
      );
    }
    // Apply opacity during painting. Group opacity over a full-size image
    // and water would otherwise need an extra screen-sized compositing layer
    // per landscape, just when the GPU is also morphing the sculpture.
    Widget backdrop(Scene layer, double opacity) => RepaintBoundary(
      key: ObjectKey(layer),
      child: layer.water != null && enabled
          ? CustomPaint(
              painter: WaterPainter(
                layer,
                pointer,
                pass: WaterPass.surface,
                opacity: opacity,
              ),
            )
          : RawImage(
              image: layer.image,
              fit: BoxFit.cover,
              opacity: AlwaysStoppedAnimation(opacity),
              filterQuality: FilterQuality.medium,
            ),
    );
    return Scaffold(
      body: MouseRegion(
        onEnter: pointer.follow,
        onExit: pointer.leave,
        child: Listener(
          behavior: HitTestBehavior.opaque,
          onPointerHover: pointer.follow,
          onPointerDown: pointer.follow,
          onPointerMove: (event) {
            if ((Offset.zero & size).contains(event.position)) {
              pointer.follow(event);
            } else {
              pointer.leave(event);
            }
          },
          onPointerUp: pointer.release,
          onPointerCancel: pointer.leave,
          child: Stack(
            fit: StackFit.expand,
            children: [
              // Keep the foreground mounted when the number of photos changes.
              Stack(
                fit: StackFit.expand,
                children: [
                  if (layers.isEmpty && scene != null) backdrop(scene!, 1),
                  for (final layer in layers)
                    backdrop(layer.scene, layer.opacity),
                ],
              ),
              if (scene?.cardMirror != null ||
                  (scene?.mirror != null && enabled))
                IgnorePointer(
                  child: RepaintBoundary(
                    child: CustomPaint(
                      painter: WaterPainter(
                        scene!,
                        pointer,
                        pass: WaterPass.reflection,
                        projection: projection,
                        form: form,
                        card: reflection,
                        scroll: scroll,
                        layers: layers,
                        motion: enabled,
                        ink: type.weights.reduce(math.max),
                      ),
                    ),
                  ),
                ),
              DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      colors.onPrimary.withValues(alpha: .56),
                      Colors.transparent,
                      Colors.transparent,
                      colors.onPrimary.withValues(alpha: .67),
                    ],
                    stops: const [0, .21, .7, 1],
                  ),
                ),
              ),
              SafeArea(
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final width = constraints.maxWidth;
                    final dial = narrow
                        ? SceneDial.top
                        : SceneDial.forWidth(width);
                    // The card stays centered while there is enough margin. On
                    // short landscape screens, reserve room beside it so the
                    // dial doesn't push the actions below the fold.
                    final right = dial.vertical
                        ? math.max(132.0, (width - maxCardWidth) / 2)
                        : gap;
                    final left = dial.vertical
                        ? math.max(
                            width < 760 ? 16.0 : gap,
                            width - right - maxCardWidth,
                          )
                        : gap;
                    final cardWidth = math.min(
                      tablet
                          ? 552.0
                          : narrow
                          ? 454.0
                          : maxCardWidth,
                      width - left - right,
                    );
                    // Keep the dial together in tab order as it moves around the
                    // panel. Enter on the lens, then traverse the arc in order.
                    final selector = FocusTraversalOrder(
                      order: const NumericFocusOrder(0),
                      child: FocusTraversalGroup(
                        policy: WidgetOrderTraversalPolicy(),
                        child: SceneSwitcher(
                          dial: dial,
                          selection: selected,
                          previewScene: _requestScene,
                          scene: scene,
                          layers: layers,
                          motion: enabled,
                          scroll: scroll,
                          onStep: (delta) => _load(selected.step(delta)),
                        ),
                      ),
                    );
                    return SingleChildScrollView(
                      controller: scroll,
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          minHeight: constraints.maxHeight,
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            ConstrainedBox(
                              constraints: BoxConstraints(minHeight: bar),
                              child: Padding(
                                padding: EdgeInsets.symmetric(horizontal: gap),
                                child: Row(
                                  children: [
                                    Icon(
                                      Icons.waves_rounded,
                                      color: colors.primary,
                                      size: narrow ? 24 : 30,
                                    ),
                                    const SizedBox(width: 9),
                                    Expanded(
                                      child: Align(
                                        alignment: Alignment.centerLeft,
                                        child: _SceneTitle(
                                          title: 'SofaKingCool',
                                          type: type,
                                          style: Theme.of(context)
                                              .textTheme
                                              .headlineMedium!
                                              .copyWith(
                                                letterSpacing: -.68,
                                                fontSize: narrow ? 18 : 22,
                                              ),
                                        ),
                                      ),
                                    ),
                                    if (!reduce)
                                      _MotionButton(
                                        active: enabled,
                                        compact: narrow,
                                        onPressed: _toggleMotion,
                                      ),
                                  ],
                                ),
                              ),
                            ),
                            Padding(
                              padding: EdgeInsets.symmetric(
                                vertical: short ? 2 : 8 + room * 12,
                              ),
                              child: SizedBox(
                                width: double.infinity,
                                child: FocusTraversalGroup(
                                  policy: OrderedTraversalPolicy(),
                                  child: Stack(
                                    alignment: Alignment.center,
                                    clipBehavior: Clip.none,
                                    children: [
                                      Padding(
                                        padding: EdgeInsets.only(
                                          left: left,
                                          right: right,
                                          top: dial.topSpace,
                                        ),
                                        child: SizedBox(
                                          width: cardWidth,
                                          child: Glass(
                                            key: reflection.anchor,
                                            planeKey: reflection.plane,
                                            layers: layers,
                                            pointer: pointer,
                                            scene: scene,
                                            motion: enabled,
                                            scroll: scroll,
                                            builder: (tilt, light) => _Identity(
                                              tablet: tablet,
                                              cardWidth: cardWidth,
                                              reflection: reflection,
                                              light: light,
                                              onFrame: _reflect,
                                              projection: projection,
                                              form: form,
                                              narrow: narrow,
                                              room: room,
                                              type: type,
                                              tilt: tilt,
                                              motion: enabled,
                                              scene: scene,
                                            ),
                                          ),
                                        ),
                                      ),
                                      if (dial.vertical)
                                        Positioned(
                                          left: width - right - dial.overlap,
                                          top: 0,
                                          bottom: 0,
                                          child: Center(child: selector),
                                        )
                                      else
                                        Positioned(top: 0, child: selector),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                            SizedBox(
                              height: short ? 38 : bar,
                              child: enabled ? _Hint(narrow: narrow) : null,
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MotionButton extends StatelessWidget {
  const _MotionButton({
    required this.active,
    required this.compact,
    required this.onPressed,
  });
  final bool active;
  final bool compact;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Semantics(
      toggled: active,
      child: GlassControl(
        motion: active,
        child: TextButton(
          onPressed: onPressed,
          style: ButtonStyle(
            foregroundColor: const WidgetStatePropertyAll(Colors.white),
            side: focusBorder(context, Colors.transparent, highlight: !active),
            minimumSize: const WidgetStatePropertyAll(Size(48, 48)),
            padding: const WidgetStatePropertyAll(
              EdgeInsets.symmetric(horizontal: 10),
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (!compact || MediaQuery.textScalerOf(context).scale(14) <= 21)
                const Text(
                  'Motion',
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                  ),
                )
              else
                const Icon(
                  Icons.motion_photos_on_outlined,
                  semanticLabel: 'Motion',
                ),
              const SizedBox(width: 11),
              Container(
                width: 39,
                height: 23,
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(15),
                  color: active ? colors.primary : Colors.white30,
                ),
                alignment: active
                    ? Alignment.centerRight
                    : Alignment.centerLeft,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: active ? colors.onPrimary : Colors.white,
                  ),
                  child: const SizedBox.square(dimension: 17),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Hint extends StatelessWidget {
  const _Hint({required this.narrow});
  final bool narrow;

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.textScalerOf(context).scale(14) > 21) {
      return const SizedBox.shrink();
    }
    final colors = Theme.of(context).colorScheme;
    return Center(
      child: Wrap(
        alignment: WrapAlignment.center,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 9,
        children: [
          Icon(
            narrow ? Icons.touch_app_outlined : Icons.mouse_outlined,
            size: 18,
            color: colors.primary,
          ),
          Text(
            narrow ? 'Drag the sculpture to rotate' : 'Move anywhere to tilt the glass   ·   Drag the sculpture to rotate',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: 'Inter',
              fontSize: 14,
              color: colors.onSurfaceVariant,
              shadows: const [Shadow(blurRadius: 5, color: Colors.black)],
            ),
          ),
        ],
      ),
    );
  }
}

/// Paint aligned faces in a stable order. Fitting each separately avoids
/// interpolating glyph metrics or shifting the controls as the name changes.
class _SceneTitle extends StatelessWidget {
  const _SceneTitle({
    required this.title,
    required this.type,
    required this.style,
    this.alignment = Alignment.centerLeft,
  });
  final String title;
  final Sculpture type;
  final TextStyle style;
  final Alignment alignment;

  @override
  Widget build(BuildContext context) {
    final weights = type.weights;
    final color = style.color ?? Colors.white;
    return Semantics(
      label: title,
      excludeSemantics: true,
      child: Stack(
        alignment: alignment,
        children: [
          for (final item in Landscape.values)
            if (weights[item.index] > 0)
              FittedBox(
                key: ValueKey(item),
                fit: BoxFit.scaleDown,
                child: Text(
                  title,
                  style: style.copyWith(
                    fontFamily: item.display,
                    fontWeight: item.weight,
                    color: color.withValues(alpha: weights[item.index]),
                  ),
                ),
              ),
        ],
      ),
    );
  }
}

class _Identity extends StatelessWidget {
  const _Identity({
    required this.tablet,
    required this.cardWidth,
    required this.reflection,
    required this.narrow,
    required this.room,
    required this.type,
    required this.scene,
    required this.motion,
    required this.tilt,
    required this.light,
    required this.form,
    required this.onFrame,
    required this.projection,
  });
  final bool tablet;
  final double cardWidth;
  final CardReflection reflection;
  final Sculpture form;
  final ValueChanged<KnotFrame> onFrame;
  final KnotProjection? projection;
  final ValueListenable<Offset> tilt;
  final ValueListenable<GlassLight> light;
  final Scene? scene;
  final bool motion;
  final bool narrow;
  final double room;
  final Sculpture type;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final screen = MediaQuery.sizeOf(context);
    final scale = MediaQuery.textScalerOf(context);
    final widthFactor = cardWidth / 848;
    final inset = tablet
        ? 40.0
        : narrow
        ? 23.0
        : widthFactor * 56;
    final normalSize = tablet
        ? 54.0
        : narrow
        ? (34 + (screen.width - 320) * 8 / 70).clamp(34.0, 42.0)
        : 66.0 * widthFactor;
    // Leave enough room for the longest word when accessibility text is large.
    final headingSize = ((cardWidth - inset * 2) / (3.55 * scale.scale(1)))
        .clamp(18.0, normalSize)
        .toDouble();
    final showVertical = narrow || scale.scale(16) > 20;
    final centered = showVertical ? TextAlign.center : TextAlign.start;
    final artSize = tablet
        ? 206.0
        : showVertical
        ? 88.0 + room * 57
        : (242.0 + room * 34) * widthFactor;
    final visual = SizedBox.square(
      key: const ValueKey('sculpture'),
      dimension: artSize,
      child: Knot(
        shader: scene?.knot,
        onFrame: onFrame,
        form: form,
        sceneIndex: scene?.landscape.index ?? 0,
        projection: projection,
        motion: motion,
        tilt: tilt,
      ),
    );
    final alignment = showVertical ? Alignment.center : Alignment.centerLeft;
    final text = Theme.of(context).textTheme;
    final name = Semantics(
      header: true,
      child: _SceneTitle(
        title: 'Abhranil Paul',
        type: type,
        alignment: alignment,
        style: text.headlineMedium!.copyWith(
          fontSize: headingSize,
          height: 1.12,
          letterSpacing: -headingSize * .038,
          wordSpacing: headingSize * .075,
          color: Colors.white,
        ),
      ),
    );
    final rubik = (type.ribbon + type.orbits).clamp(0.0, 1.0);
    final copy = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: showVertical
          ? CrossAxisAlignment.center
          : CrossAxisAlignment.start,
      children: [
        Wrap(
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 9,
          children: [
            Icon(Icons.code_rounded, size: 21, color: colors.primary),
            Text(
              'CREATIVE DEVELOPER',
              style: text.labelLarge!.copyWith(
                fontFamily: 'Inter',
                fontSize: narrow ? 11.0 : 12.0,
                height: 1.4,
                letterSpacing: 2,
                fontWeight: FontWeight.w700,
                color: colors.primary,
              ),
              textAlign: centered,
            ),
          ],
        ),
        SizedBox(height: showVertical ? 9 : 9 + 11 * room),
        // Reserve the same line box even when a wider face scales down.
        SizedBox(
          height: scale.scale(headingSize) * 1.12,
          child: Align(
            alignment: alignment,
            child: motion ? _Glint(light: light, child: name) : name,
          ),
        ),
        SizedBox(height: showVertical ? 12 : 12 + 6 * room),
        // Measure both body faces, painting and exposing only the active
        // one. A single extra wrapped word must not move the buttons.
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 402),
          child: Stack(
            alignment: alignment,
            children: [
              for (final (family, weight) in [
                ('Inter', 1 - rubik),
                ('Rubik', rubik),
              ])
                ExcludeSemantics(
                  excluding: family == 'Rubik' ? rubik < .5 : rubik >= .5,
                  child: Text(
                    'I build apps for navigating cities, making music and exploring the night sky.',
                    textAlign: centered,
                    style: text.bodyMedium!.copyWith(
                      fontFamily: family,
                      fontSize: narrow && !tablet ? 15.5 : 18,
                      height: 1.5,
                      color: colors.onSurfaceVariant.withValues(alpha: weight),
                      letterSpacing: -.14,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
    return Padding(
      padding: EdgeInsets.symmetric(
        horizontal: inset,
        vertical: showVertical
            ? 18 + 16 * room
            : 19 + (widthFactor * 64 - 19) * room,
      ),
      child: Flex(
        direction: showVertical ? Axis.vertical : Axis.horizontal,
        verticalDirection: showVertical
            ? VerticalDirection.up
            : VerticalDirection.down,
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(
            flex: showVertical ? 0 : 1,
            fit: FlexFit.tight,
            child: ReflectionFace(
              card: reflection,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: showVertical
                    ? CrossAxisAlignment.center
                    : CrossAxisAlignment.start,
                children: [
                  copy,
                  SizedBox(height: showVertical ? 19 : 19 + 17 * room),
                  ProjectLauncher(motion: motion),
                ],
              ),
            ),
          ),
          SizedBox(width: widthFactor * 20, height: 12 + 11 * room),
          visual,
        ],
      ),
    );
  }
}

/// Only the light moves across the lettering. The glyphs inherit the exact
/// same projection as the other contents of the glass.
class _Glint extends StatelessWidget {
  const _Glint({required this.light, required this.child});
  final ValueListenable<GlassLight> light;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final base = Color.lerp(colors.primary, Colors.white, .68)!;
    return ValueListenableBuilder<GlassLight>(
      valueListenable: light,
      child: child,
      builder: (context, source, copy) => ShaderMask(
        blendMode: BlendMode.srcIn,
        shaderCallback: (bounds) {
          // Project the same light that the liquid shader sees onto the type.
          // A glancing reflection fades when the pointer leaves the lettering.
          final box = context.findRenderObject()! as RenderBox;
          final local = box.globalToLocal(source.position);
          final proximity = (1 - (local.dy - bounds.center.dy).abs() / 164)
              .clamp(0.0, 1.0);
          final power = source.power * Curves.easeInOut.transform(proximity);
          Color lit(Color color) => Color.lerp(base, color, power)!;
          const axis = Offset(109, 56);
          return ui.Gradient.linear(
            local - axis,
            local + axis,
            [
              base,
              lit(colors.primary),
              lit(Colors.white),
              lit(Color.lerp(colors.secondary, Colors.white, .22)!),
              base,
            ],
            const [0, .29, .5, .66, 1],
          );
        },
        child: copy,
      ),
    );
  }
}
