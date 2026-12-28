import 'dart:ui' show ImageFilter;

import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/link.dart';

import 'glass_control.dart';

WidgetStateProperty<BorderSide> focusBorder(
  BuildContext context,
  Color idle, {
  bool filled = false,
  bool highlight = true,
}) {
  final colors = Theme.of(context).colorScheme;
  return WidgetStateProperty.resolveWith((states) {
    if (states.contains(WidgetState.focused)) {
      return BorderSide(
        color: filled ? colors.onPrimary : colors.secondary,
        width: 3,
      );
    }
    return BorderSide(
      color: highlight && states.contains(WidgetState.hovered)
          ? Colors.white
          : idle,
      width: 1.2,
    );
  });
}

const projects = [
  (
    'Kal Route',
    'Compare journeys across Kolkata.',
    'kal-route',
    Icons.route_rounded,
  ),
  (
    'Moonwake',
    'Draw constellations and hear them play.',
    'moonwake-play',
    Icons.graphic_eq_rounded,
  ),
  (
    'Orbital Atlas',
    'Explore planets, stars and galaxies.',
    'Planetory',
    Icons.public_rounded,
  ),
];

Future<void> showProjects(BuildContext context, {required bool motion}) {
  final theme = Theme.of(context);
  final animate = motion && !MediaQuery.disableAnimationsOf(context);
  return showGeneralDialog<void>(
    context: context,
    barrierDismissible: true,
    barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
    barrierColor: theme.colorScheme.onPrimary.withValues(alpha: .43),
    transitionDuration: animate
        ? const Duration(milliseconds: 340)
        : Duration.zero,
    transitionBuilder: (context, animation, secondary, child) {
      // Defocus the profile before the first project labels become readable.
      // Keeping the filter outside the fade prevents double-exposed text.
      final blur =
          8 *
          const Interval(
            0,
            .60,
            curve: Curves.easeInOut,
          ).transform(animation.value);
      final fade = animation.drive(
        CurveTween(curve: const Interval(.20, 1, curve: Curves.easeInOut)),
      );
      final lift = Curves.easeInOutCubic.transform(animation.value);
      return BackdropFilter(
        filter: ImageFilter.blur(sigmaX: blur, sigmaY: blur),
        child: FadeTransition(
          key: const ValueKey('projects-fade'),
          opacity: fade,
          child: Transform.translate(
            offset: Offset(0, 14 * (1 - lift)),
            child: child,
          ),
        ),
      );
    },
    pageBuilder: (context, animation, secondary) => Theme(
      data: theme,
      child: SafeArea(child: _Projects(motion: animate)),
    ),
  );
}

class _Projects extends StatelessWidget {
  const _Projects({required this.motion});
  final bool motion;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final small = MediaQuery.sizeOf(context).width < 480;
    return Dialog(
      insetPadding: const EdgeInsets.all(16),
      insetAnimationDuration: Duration.zero,
      elevation: 0,
      clipBehavior: Clip.antiAlias,
      backgroundColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(30),
        side: const BorderSide(color: Colors.white38),
      ),
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Color.lerp(
                colors.surface,
                colors.primary,
                .10,
              )!.withValues(alpha: .84),
              colors.onPrimary.withValues(alpha: .92),
            ],
          ),
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 530),
          child: SingleChildScrollView(
            padding: EdgeInsets.all(small ? 14 : 28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Semantics(
                        header: true,
                        child: Text(
                          'Selected projects',
                          style: Theme.of(context).textTheme.headlineMedium!
                              .copyWith(
                                fontSize: small ? 23 : 30,
                                letterSpacing: -.8,
                              ),
                        ),
                      ),
                    ),
                    GlassControl(
                      motion: motion,
                      child: IconButton(
                        tooltip: 'Close',
                        onPressed: () => Navigator.pop(context),
                        style: ButtonStyle(
                          side: focusBorder(context, Colors.transparent),
                          backgroundColor: const WidgetStatePropertyAll(
                            Colors.white10,
                          ),
                        ),
                        icon: const Icon(Icons.close_rounded),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 22),
                for (final (name, description, path, icon) in projects)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Link(
                      target: LinkTarget.blank,
                      uri: Uri.https('abhranilp1998.github.io', '/$path/'),
                      builder: (context, follow) => GlassControl(
                        motion: motion,
                        radius: 18,
                        child: OutlinedButton(
                          onPressed: follow,
                          style: ButtonStyle(
                            side: focusBorder(
                              context,
                              Colors.white24,
                              highlight: !motion,
                            ),
                            overlayColor: motion
                                ? const WidgetStatePropertyAll(
                                    Colors.transparent,
                                  )
                                : null,
                            foregroundColor: const WidgetStatePropertyAll(
                              Colors.white,
                            ),
                            backgroundColor: WidgetStatePropertyAll(
                              colors.primary.withValues(alpha: .074),
                            ),
                            padding: WidgetStatePropertyAll(
                              EdgeInsets.all(small ? 14 : 20),
                            ),
                            shape: WidgetStatePropertyAll(
                              RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(18),
                              ),
                            ),
                          ),
                          child: Row(
                            children: [
                              if (!small) ...[
                                Icon(icon, color: colors.primary, size: 30),
                                const SizedBox(width: 18),
                              ],
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      name,
                                      style: const TextStyle(
                                        fontSize: 19,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      description,
                                      style: TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w400,
                                        height: 1.4,
                                        color: colors.onSurfaceVariant,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 6),
                              const Icon(Icons.north_east_rounded, size: 21),
                            ],
                          ),
                        ),
                      ),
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
