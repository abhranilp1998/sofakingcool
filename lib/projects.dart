import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/link.dart';

WidgetStateProperty<BorderSide> focusBorder(
  BuildContext context,
  Color idle, {
  bool filled = false,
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
      color: states.contains(WidgetState.hovered) ? Colors.white : idle,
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

Future<void> showProjects(BuildContext context) {
  final colors = Theme.of(context).colorScheme;
  return showDialog<void>(
    context: context,
    barrierColor: colors.onPrimary.withValues(alpha: .72),
    builder: (context) {
      final small = MediaQuery.sizeOf(context).width < 480;
      return Dialog(
        insetPadding: const EdgeInsets.all(16),
        backgroundColor: colors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(30),
          side: const BorderSide(color: Colors.white30),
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
                    IconButton(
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
                  ],
                ),
                const SizedBox(height: 22),
                for (final (name, description, path, icon) in projects)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Link(
                      target: LinkTarget.blank,
                      uri: Uri.https('abhranilp1998.github.io', '/$path/'),
                      builder: (context, follow) => OutlinedButton(
                        onPressed: follow,
                        style: ButtonStyle(
                          side: focusBorder(context, Colors.white24),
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
              ],
            ),
          ),
        ),
      );
    },
  );
}
