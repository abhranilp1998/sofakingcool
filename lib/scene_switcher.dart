import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'glass.dart';
import 'landscape.dart';
import 'projects.dart';

/// The entire lens accepts a swipe. Arrow keys are scoped to the control so
/// they continue to rotate the sculpture when the sculpture has focus.
class SceneSwitcher extends StatefulWidget {
  const SceneSwitcher({
    super.key,
    required this.selection,
    required this.scene,
    required this.onStep,
    required this.motion,
    required this.scroll,
  });

  final Landscape selection;
  final Scene? scene;
  final ValueChanged<int> onStep;
  final bool motion;
  final ScrollController scroll;

  @override
  State<SceneSwitcher> createState() => _SceneSwitcherState();
}

class _SceneSwitcherState extends State<SceneSwitcher> {
  double _drag = 0;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final current = widget.selection;
    final duration = widget.motion
        ? const Duration(milliseconds: 320)
        : Duration.zero;
    final pending = widget.scene?.landscape != current;
    Widget arrow(int step) {
      return IconButton(
        tooltip: step < 0 ? 'Previous scene' : 'Next scene',
        onPressed: () => widget.onStep(step),
        style: ButtonStyle(
          fixedSize: const WidgetStatePropertyAll(Size.square(48)),
          foregroundColor: const WidgetStatePropertyAll(Colors.white),
          overlayColor: const WidgetStatePropertyAll(Colors.white12),
          side: focusBorder(context, Colors.transparent),
        ),
        icon: Icon(
          step < 0 ? Icons.chevron_left_rounded : Icons.chevron_right_rounded,
          size: 26,
        ),
      );
    }

    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.arrowLeft): () =>
            widget.onStep(-1),
        const SingleActivator(LogicalKeyboardKey.arrowRight): () =>
            widget.onStep(1),
      },
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onHorizontalDragStart: (_) => _drag = 0,
        onHorizontalDragUpdate: (event) => _drag += event.delta.dx,
        onHorizontalDragEnd: (event) {
          final velocity = event.primaryVelocity ?? 0;
          if (_drag.abs() >= 22 || velocity.abs() > 250) {
            widget.onStep((_drag.abs() >= 22 ? _drag : velocity) < 0 ? 1 : -1);
          }
        },
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(27),
            boxShadow: [
              BoxShadow(
                color: theme.colorScheme.onPrimary.withValues(alpha: .34),
                blurRadius: 22,
                offset: const Offset(0, 7),
              ),
            ],
          ),
          child: GlassLens(
            scene: widget.scene,
            scroll: widget.scroll,
            child: SizedBox(
              height: 54,
              width: 246,
              child: Row(
                children: [
                  arrow(-1),
                  Expanded(
                    child: Semantics(
                      label: 'Scene',
                      value:
                          '${current.title}, ${current.index + 1} of ${Landscape.values.length}',
                      liveRegion: true,
                      excludeSemantics: true,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Container(
                            width: 34,
                            height: 34,
                            clipBehavior: Clip.antiAlias,
                            decoration: const BoxDecoration(
                              shape: BoxShape.circle,
                            ),
                            foregroundDecoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(color: Colors.white54),
                            ),
                            child: pending
                                ? Center(
                                    child: widget.motion
                                        ? const CircularProgressIndicator(
                                            strokeWidth: 1.6,
                                          )
                                        : const Icon(Icons.landscape_outlined),
                                  )
                                : RawImage(
                                    image: widget.scene!.image,
                                    fit: BoxFit.cover,
                                    filterQuality: FilterQuality.medium,
                                  ),
                          ),
                          const SizedBox(width: 10),
                          Flexible(
                            child: SizedBox(
                              width: 90,
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: Text(
                                      current.title,
                                      maxLines: 1,
                                      textScaler: MediaQuery.textScalerOf(
                                        context,
                                      ).clamp(maxScaleFactor: 1.3),
                                      style: theme.textTheme.headlineMedium!
                                          .copyWith(
                                            fontSize: 16,
                                            height: 1.2,
                                            letterSpacing: -.25,
                                          ),
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      for (final value in Landscape.values)
                                        AnimatedContainer(
                                          duration: duration,
                                          curve: Curves.easeOutCubic,
                                          margin: const EdgeInsets.symmetric(
                                            horizontal: 2.5,
                                          ),
                                          width: value == current ? 17 : 4,
                                          height: 4,
                                          decoration: BoxDecoration(
                                            color: value == current
                                                ? Color(value.glint)
                                                : Colors.white54,
                                            borderRadius: BorderRadius.circular(
                                              4,
                                            ),
                                          ),
                                        ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  arrow(1),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
