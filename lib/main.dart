import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart' show RenderRepaintBoundary;
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:material_ui/material_ui.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:url_launcher/link.dart';

import 'glass.dart';
import 'knot.dart';
import 'projects.dart';
import 'landscape.dart';
import 'scene_preference.dart';
import 'scene_switcher.dart';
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
  final _boundary = GlobalKey(debugLabel: 'Scene');
  late final _fade =
      AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 680),
        value: 1,
      )..addStatusListener((status) {
        if (status == AnimationStatus.completed && _outgoing != null) {
          setState(_clearSnapshot);
        }
      });
  late final _opacity = _fade
      .drive(CurveTween(curve: Curves.easeInOutCubic))
      .drive(Tween<double>(begin: 1, end: 0));
  ui.Image? _outgoing;
  int _request = 0;
  final _cache = <Landscape, Scene>{};

  Scene? scene;
  final scroll = ScrollController();
  final pointer = ValueNotifier<Offset?>(null);
  final panelKey = GlobalKey(debugLabel: 'Glass panel');
  bool motion = true;

  double _panelBottom() {
    final box = panelKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return 0;
    return box.localToGlobal(Offset(0, box.size.height)).dy;
  }

  @override
  void initState() {
    super.initState();
    _load(selected, persist: false);
  }

  void _clearSnapshot() {
    _outgoing?.dispose();
    _outgoing = null;
  }

  // Crossfade one composited frame. The new scene keeps the same live knot,
  // pointer, focus and scroll state without running two ray marchers at once.
  ui.Image? _capture() {
    if (scene == null || !motion || MediaQuery.disableAnimationsOf(context)) {
      return null;
    }
    final boundary =
        _boundary.currentContext?.findRenderObject() as RenderRepaintBoundary?;
    if (boundary == null || !boundary.hasSize) return null;
    try {
      return boundary.toImageSync(
        pixelRatio: MediaQuery.devicePixelRatioOf(context).clamp(1.0, 1.5),
      );
    } catch (error) {
      debugPrint('Scene snapshot unavailable: $error');
      return null;
    }
  }

  Future<void> _load(Landscape target, {bool persist = true}) async {
    final id = ++_request;
    if (target != selected) setState(() => selected = target);
    Scene next;
    try {
      next = _cache[target] ?? await widget.load(landscape: target);
    } catch (error) {
      if (!mounted || id != _request) return;
      debugPrint('Scene unavailable: $error');
      setState(() => selected = scene?.landscape ?? widget.landscape);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not load ${target.title}. Try again.')),
      );
      return;
    }
    // A slower download must never undo a later swipe or save a stale choice.
    if (!mounted || id != _request) {
      if (!_cache.containsValue(next)) next.dispose();
      return;
    }
    _cache[target] = next;
    if (next == scene) return;
    final snapshot = _capture();
    setState(() {
      _clearSnapshot();
      _outgoing = snapshot;
      // A cached scene may still hold the pose from its last visit.
      next.frame.value = scene?.frame.value;
      scene = next;
      theme = target.theme;
    });
    if (snapshot != null) _fade.forward(from: 0);
    if (persist) unawaited(ScenePreference.save(target));
  }

  void _toggleMotion() {
    setState(() => motion = !motion);
    if (!motion) _fade.value = 1;
  }

  @override
  void dispose() {
    _fade.dispose();
    _clearSnapshot();
    for (final item in _cache.values) {
      item.dispose();
    }
    pointer.dispose();
    scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: theme,
      child: Builder(builder: _page),
    );
  }

  Widget _page(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final reduce = MediaQuery.disableAnimationsOf(context);
    final enabled = motion && !reduce;
    final size = MediaQuery.sizeOf(context);
    final narrow = size.width < 620;
    final short = size.height < (narrow ? 720 : 620);
    final gap = narrow ? 16.0 : 38.0;
    final bar = short
        ? 54.0
        : narrow
        ? 84.0
        : 104.0;
    final selector = SceneSwitcher(
      selection: selected,
      scene: scene,
      motion: enabled,
      scroll: scroll,
      onStep: (delta) => _load(selected.step(delta)),
    );
    final separateRow =
        size.width < 750 || MediaQuery.textScalerOf(context).scale(14) > 21;
    return Scaffold(
      body: RepaintBoundary(
        key: _boundary,
        child: MouseRegion(
          onEnter: (event) => pointer.value = event.position,
          onExit: (_) => pointer.value = null,
          child: Listener(
            behavior: HitTestBehavior.opaque,
            onPointerHover: (event) => pointer.value = event.position,
            onPointerDown: (event) => pointer.value = event.position,
            onPointerMove: (event) =>
                pointer.value = (Offset.zero & size).contains(event.position)
                ? event.position
                : null,
            onPointerUp: (event) {
              if (event.kind != PointerDeviceKind.mouse) pointer.value = null;
            },
            onPointerCancel: (_) => pointer.value = null,
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (scene != null)
                  RawImage(
                    image: scene!.image,
                    fit: BoxFit.cover,
                    filterQuality: FilterQuality.medium,
                  ),
                if (scene?.water != null && enabled)
                  Positioned.fill(
                    child: IgnorePointer(
                      child: RepaintBoundary(
                        child: CustomPaint(
                          painter: WaterPainter(
                            scene!,
                            pointer,
                            panelBottom: narrow ? _panelBottom : null,
                          ),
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
                    builder: (context, constraints) => SingleChildScrollView(
                      controller: scroll,
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          minHeight: constraints.maxHeight,
                        ),
                        child: Padding(
                          padding: EdgeInsets.symmetric(horizontal: gap),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              ConstrainedBox(
                                constraints: BoxConstraints(minHeight: bar),
                                child: Stack(
                                  alignment: Alignment.center,
                                  children: [
                                    Row(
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
                                            child: FittedBox(
                                              fit: BoxFit.scaleDown,
                                              child: Text(
                                                'SofaKingCool',
                                                style: theme
                                                    .textTheme
                                                    .headlineMedium!
                                                    .copyWith(
                                                      letterSpacing: -.68,
                                                      fontSize: narrow
                                                          ? 18
                                                          : 22,
                                                    ),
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
                                    if (!separateRow) selector,
                                  ],
                                ),
                              ),
                              if (separateRow) selector,
                              Padding(
                                padding: EdgeInsets.symmetric(
                                  vertical: short ? 8 : 20,
                                ),
                                child: ConstrainedBox(
                                  constraints: BoxConstraints(
                                    maxWidth: narrow ? 454 : 848,
                                  ),
                                  child: Glass(
                                    key: panelKey,
                                    pointer: pointer,
                                    scene: scene,
                                    motion: enabled,
                                    scroll: scroll,
                                    builder: (tilt) => _Identity(
                                      narrow: narrow,
                                      short: short,
                                      tilt: tilt,
                                      motion: enabled,
                                      scene: scene,
                                    ),
                                  ),
                                ),
                              ),
                              SizedBox(
                                height: separateRow && !short ? bar - 20 : bar,
                                child: enabled ? _Hint(narrow: narrow) : null,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                if (_outgoing != null && enabled)
                  IgnorePointer(
                    child: FadeTransition(
                      opacity: _opacity,
                      child: RawImage(image: _outgoing, fit: BoxFit.fill),
                    ),
                  ),
              ],
            ),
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
      child: TextButton(
        onPressed: onPressed,
        style: ButtonStyle(
          foregroundColor: const WidgetStatePropertyAll(Colors.white),
          side: focusBorder(context, Colors.transparent),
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
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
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
              alignment: active ? Alignment.centerRight : Alignment.centerLeft,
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
            narrow ? 'Drag the knot to rotate' : 'Move anywhere to tilt the glass   ·   Drag the knot to rotate',
            textAlign: TextAlign.center,
            style: TextStyle(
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

class _Identity extends StatelessWidget {
  const _Identity({
    required this.narrow,
    required this.short,
    required this.scene,
    required this.motion,
    required this.tilt,
  });
  final ValueListenable<Offset> tilt;
  final Scene? scene;
  final bool motion;
  final bool narrow;
  final bool short;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final screen = MediaQuery.sizeOf(context);
    final scale = MediaQuery.textScalerOf(context);
    final widthFactor = (screen.width - 76).clamp(535.0, 848.0) / 848;
    final inset = narrow ? 23.0 : widthFactor * 56;
    final small = screen.width <= 370;
    final normalSize = narrow ? (small ? 34.0 : 42.0) : 66.0 * widthFactor;
    // Leave enough room for the longest word when accessibility text is large.
    final headingSize =
        ((screen.width - inset * 2 - (narrow ? 32 : 76)) /
                (3.55 * scale.scale(1)))
            .clamp(18.0, normalSize)
            .toDouble();
    final showVertical = narrow || scale.scale(16) > 20;
    final centered = showVertical ? TextAlign.center : TextAlign.start;
    final artSize = showVertical
        ? (short ? 88.0 : 145.0)
        : (short ? 242.0 : 276.0) * widthFactor;
    final visual = SizedBox.square(
      dimension: artSize,
      child: Knot(
        shader: scene?.knot,
        onFrame: scene?.reflect,
        shore: scene?.landscape.shore ?? 0,
        sceneIndex: scene?.landscape.index ?? 0,
        imageBounds: scene?.imageBounds(screen),
        motion: motion,
        tilt: tilt,
      ),
    );
    final intro = Column(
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
              style: TextStyle(
                fontSize: narrow ? 11.0 : 12.0,
                letterSpacing: 2,
                fontWeight: FontWeight.w700,
                color: colors.primary,
              ),
              textAlign: centered,
            ),
          ],
        ),
        SizedBox(height: showVertical || short ? 9 : 20),
        Semantics(
          header: true,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              'Abhranil Paul',
              textAlign: centered,
              style: Theme.of(context).textTheme.headlineMedium!.copyWith(
                fontSize: headingSize,
                height: 1.12,
                letterSpacing: -headingSize * .038,
                wordSpacing: headingSize * .075,
                color: Colors.white,
              ),
            ),
          ),
        ),
        SizedBox(height: showVertical || short ? 12 : 18),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 425),
          child: Text(
            'I build apps for navigating cities, making music and exploring the night sky.',
            textAlign: centered,
            style: TextStyle(
              fontSize: narrow ? 15.5 : 18,
              height: 1.5,
              color: colors.onSurfaceVariant,
              letterSpacing: -.14,
            ),
          ),
        ),
        SizedBox(height: showVertical || short ? 19 : 36),
        const _Actions(),
      ],
    );
    return Padding(
      padding: EdgeInsets.symmetric(
        horizontal: inset,
        vertical: showVertical
            ? (short ? 18 : 34)
            : short
            ? 19
            : widthFactor * 64,
      ),
      child: showVertical
          ? Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                visual,
                SizedBox(height: short ? 12 : 23),
                intro,
              ],
            )
          : Row(
              children: [
                Expanded(child: intro),
                SizedBox(width: widthFactor * 20),
                visual,
              ],
            ),
    );
  }
}

class _Actions extends StatelessWidget {
  const _Actions();
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final width = MediaQuery.sizeOf(context).width;
    final small = width < 780;
    final compact = width < 355;
    final style = ButtonStyle(
      minimumSize: const WidgetStatePropertyAll(Size(0, 56)),
      padding: WidgetStatePropertyAll(
        EdgeInsets.symmetric(
          horizontal: compact
              ? 8
              : small
              ? 15
              : 23,
          vertical: 14,
        ),
      ),
      visualDensity: VisualDensity.standard,
      shape: const WidgetStatePropertyAll(StadiumBorder()),
      textStyle: WidgetStatePropertyAll(
        Theme.of(context).textTheme.labelLarge!.copyWith(
          fontSize: compact ? 14 : 15,
          fontWeight: FontWeight.w600,
          letterSpacing: -.15,
        ),
      ),
      backgroundColor: WidgetStatePropertyAll(colors.primary),
      foregroundColor: WidgetStatePropertyAll(colors.onPrimary),
      overlayColor: WidgetStatePropertyAll(
        colors.onPrimary.withValues(alpha: .10),
      ),
      side: focusBorder(context, Colors.transparent, filled: true),
    );
    return Wrap(
      spacing: small ? 9 : 14,
      runSpacing: 12,
      alignment: WrapAlignment.center,
      children: [
        FilledButton.icon(
          style: style,
          iconAlignment: IconAlignment.end,
          icon: const Icon(Icons.arrow_forward_rounded, size: 20),
          label: const Text('View projects'),
          onPressed: () => showProjects(context),
        ),
        Link(
          uri: Uri.https('github.com', '/abhranilp1998'),
          target: LinkTarget.blank,
          builder: (context, follow) => OutlinedButton.icon(
            style: style.copyWith(
              backgroundColor: WidgetStatePropertyAll(
                colors.onPrimary.withValues(alpha: .32),
              ),
              foregroundColor: const WidgetStatePropertyAll(Colors.white),
              overlayColor: const WidgetStatePropertyAll(Colors.white12),
              side: focusBorder(context, Colors.white54),
            ),
            icon: const FaIcon(FontAwesomeIcons.github, size: 20),
            label: const Text('GitHub'),
            onPressed: follow,
          ),
        ),
      ],
    );
  }
}
