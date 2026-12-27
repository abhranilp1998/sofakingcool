import 'package:material_ui/material_ui.dart';

/// A crop-independent waterline measured on each source image and a small
/// palette taken from its sky, deepest shadows and reflected light.
enum Landscape {
  lake(
    'Blue Hour',
    'blue-hour',
    .675,
    0xff101939,
    0xffdce7ff,
    0xffffca92,
    'Outfit',
    FontWeight.w600,
    'Inter',
  ),
  aurora(
    'Aurora',
    'aurora',
    .558,
    0xff072326,
    0xffbdfbe2,
    0xff9bfad0,
    'Raleway',
    FontWeight.w600,
    'Rubik',
  ),
  canyon(
    'Canyon',
    'canyon',
    .535,
    0xff31191e,
    0xffffdfc7,
    0xffffb37f,
    'Merriweather',
    FontWeight.w400,
    'Inter',
  ),
  harbour(
    'Harbour',
    'harbour',
    .554,
    0xff191931,
    0xffe7dfff,
    0xffffc4ef,
    'Libre Franklin',
    FontWeight.w700,
    'Rubik',
  );

  const Landscape(
    this.title,
    this.asset,
    this.shore,
    this.shadow,
    this.ice,
    this.glint,
    this.display,
    this.weight,
    this.body,
  );
  final String title;
  final String display;
  final FontWeight weight;
  final String body;
  final String asset;
  final double shore;
  final int shadow;
  final int ice;
  final int glint;

  Landscape step(int delta) => values[(index + delta) % values.length];

  static Landscape parse(String? value) =>
      values.firstWhere((item) => item.name == value, orElse: () => lake);

  ThemeData get theme {
    final base = Color(shadow);
    final primary = Color(ice);
    final surface = Color.lerp(base, primary, .065)!;
    final colors =
        ColorScheme.fromSeed(
          seedColor: primary,
          brightness: Brightness.dark,
        ).copyWith(
          primary: primary,
          onPrimary: base,
          secondary: Color(glint),
          surface: surface,
          onSurface: Colors.white,
          onSurfaceVariant: Color.lerp(primary, Colors.white, .64)!,
        );
    final theme = ThemeData(
      fontFamily: body,
      scaffoldBackgroundColor: base,
      colorScheme: colors,
      splashFactory: NoSplash.splashFactory,
    );
    return theme.copyWith(
      textTheme: theme.textTheme.copyWith(
        headlineMedium: theme.textTheme.headlineMedium!.copyWith(
          fontFamily: display,
          fontWeight: weight,
        ),
      ),
    );
  }
}
