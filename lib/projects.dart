import 'dart:ui' show ImageFilter;

import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/link.dart';

import 'glass_control.dart';
import 'project_cover.dart';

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
    ProjectCover.route,
  ),
  (
    'Moonwake',
    'Draw constellations and hear them play.',
    'moonwake-play',
    ProjectCover.moonwake,
  ),
  (
    'Orbital Atlas',
    'Explore planets, stars and galaxies.',
    'Planetory',
    ProjectCover.atlas,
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
                for (final (name, description, path, cover) in projects)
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
                              if (!small ||
                                  MediaQuery.textScalerOf(context).scale(16) <=
                                      21) ...[
                                CustomPaint(
                                  size: Size.square(small ? 36 : 48),
                                  painter: CoverArt(cover),
                                ),
                                SizedBox(width: small ? 12 : 18),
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
                const SizedBox(height: 6),
                Align(
                  alignment: Alignment.center,
                  child: Link(
                    uri: Uri.https('github.com', '/abhranilp1998'),
                    target: LinkTarget.blank,
                    builder: (context, follow) => TextButton.icon(
                      onPressed: follow,
                      icon: const FaIcon(FontAwesomeIcons.github, size: 18),
                      label: const Text('GitHub profile  ↗'),
                      style: ButtonStyle(
                        minimumSize: const WidgetStatePropertyAll(Size(0, 48)),
                        side: focusBorder(
                          context,
                          Colors.transparent,
                          highlight: false,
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

/// One focus stop and one hit area. The three covers spread inside that area
/// so the pointer can cross a moving edge without retriggering the animation.
class ProjectLauncher extends StatefulWidget {
  const ProjectLauncher({super.key, required this.motion});
  final bool motion;

  @override
  State<ProjectLauncher> createState() => _ProjectLauncherState();
}

class _ProjectLauncherState extends State<ProjectLauncher> {
  bool _over = false;
  bool _focus = false;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final width = MediaQuery.sizeOf(context).width;
    final compact = width < 360;
    final largeType = MediaQuery.textScalerOf(context).scale(16) > 21;
    return GlassControl(
      key: const ValueKey('projects-control'),
      motion: widget.motion,
      radius: 16,
      child: TextButton(
        onHover: (value) => setState(() => _over = value),
        onFocusChange: (value) => setState(() => _focus = value),
        onPressed: () => showProjects(context, motion: widget.motion),
        style: ButtonStyle(
          padding: const WidgetStatePropertyAll(EdgeInsets.only(right: 14)),
          minimumSize: const WidgetStatePropertyAll(Size(0, 56)),
          shape: WidgetStatePropertyAll(
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          ),
          overlayColor: widget.motion
              ? const WidgetStatePropertyAll(Colors.transparent)
              : null,
          side: focusBorder(context, Colors.transparent, highlight: false),
        ),
        child: TweenAnimationBuilder<double>(
          duration: widget.motion
              ? const Duration(milliseconds: 320)
              : Duration.zero,
          curve: Curves.easeOutCubic,
          tween: Tween(end: widget.motion && (_over || _focus) ? 1 : 0),
          builder: (context, amount, _) => Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (!largeType)
                SizedBox(
                  key: const ValueKey('project-covers'),
                  width: compact ? 94 : 114,
                  height: 56,
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      for (final (i, project) in projects.indexed)
                        Positioned(
                          left:
                              (compact ? 25 : 32) +
                              (i - 1) * ((compact ? 18 : 23) + 5 * amount),
                          top:
                              (i == 1 ? 5.0 : 10.0) - (i == 1 ? 7 : 3) * amount,
                          child: Transform.rotate(
                            angle: (i - 1) * (.18 + .13 * amount),
                            child: CustomPaint(
                              size: Size.square(compact ? 34 : 40),
                              painter: CoverArt(project.$4),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              Flexible(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    border: Border(
                      bottom: BorderSide(
                        color: colors.primary.withValues(
                          alpha: .52 + .48 * amount,
                        ),
                      ),
                    ),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 5),
                    child: Text(
                      'View projects',
                      style: TextStyle(
                        color: colors.primary,
                        fontFamily: 'Inter',
                        fontWeight: FontWeight.w600,
                        fontSize: compact ? 14 : 16,
                        letterSpacing: -.2,
                        height: 1.35,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 9),
              Transform.translate(
                offset: Offset(5 * amount, 0),
                child: const Icon(Icons.arrow_forward_rounded, size: 22),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
