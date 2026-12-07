import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

/// Emphasized type scale (M3 Expressive). Same sizes as [ThemeData.textTheme];
/// heavier weights / adjusted tracking for selection, actions, and headlines.
@immutable
class EmphasizedTextTheme extends ThemeExtension<EmphasizedTextTheme> {
  const EmphasizedTextTheme({required this.textTheme});

  final TextTheme textTheme;

  @override
  EmphasizedTextTheme copyWith({TextTheme? textTheme}) {
    return EmphasizedTextTheme(textTheme: textTheme ?? this.textTheme);
  }

  @override
  EmphasizedTextTheme lerp(ThemeExtension<EmphasizedTextTheme>? other, double t) {
    if (other is! EmphasizedTextTheme) return this;
    return EmphasizedTextTheme(
      textTheme: TextTheme.lerp(textTheme, other.textTheme, t),
    );
  }
}

/// Convenience accessor for [EmphasizedTextTheme].
extension EmphasizedTextThemeContext on BuildContext {
  TextTheme get emphasizedTextTheme =>
      Theme.of(this).extension<EmphasizedTextTheme>()!.textTheme;
}

/// Brand Sanctuary accents with a paler cream surface family.
ThemeData craftrLightTheme() {
  const scheme = ColorScheme(
    brightness: Brightness.light,
    primary: Color(0xFF0F4746),
    onPrimary: Color(0xFFFFFFFF),
    primaryContainer: Color(0xFF2C5F5D),
    onPrimaryContainer: Color(0xFFA3D7D4),
    secondary: Color(0xFF3A6847),
    onSecondary: Color(0xFFFFFFFF),
    secondaryContainer: Color(0xFFBCEFC5),
    onSecondaryContainer: Color(0xFF406E4D),
    tertiary: Color(0xFF553B12),
    onTertiary: Color(0xFFFFFFFF),
    tertiaryContainer: Color(0xFF6F5227),
    onTertiaryContainer: Color(0xFFEFC792),
    error: Color(0xFFBA1A1A),
    onError: Color(0xFFFFFFFF),
    errorContainer: Color(0xFFFFDAD6),
    onErrorContainer: Color(0xFF93000A),
    // Paler cream (was #FBFBE2 / #EFEFD7 / …).
    surface: Color(0xFFFEFDF6),
    onSurface: Color(0xFF1B1D0E),
    onSurfaceVariant: Color(0xFF404848),
    outline: Color(0xFF707978),
    outlineVariant: Color(0xFFBFC8C7),
    shadow: Color(0xFF1B1D0E),
    scrim: Color(0xFF1B1D0E),
    inverseSurface: Color(0xFF303221),
    onInverseSurface: Color(0xFFF2F2D9),
    inversePrimary: Color(0xFF9CD0CD),
    surfaceDim: Color(0xFFE6E6D6),
    surfaceBright: Color(0xFFFEFDF6),
    surfaceContainerLowest: Color(0xFFFFFFFF),
    surfaceContainerLow: Color(0xFFFAF9F0),
    surfaceContainer: Color(0xFFF5F4EA),
    surfaceContainerHigh: Color(0xFFF0EFE4),
    surfaceContainerHighest: Color(0xFFEBEADF),
  );
  return _buildTheme(scheme);
}

ThemeData craftrDarkTheme() {
  const scheme = ColorScheme(
    brightness: Brightness.dark,
    primary: Color(0xFF9CD0CD),
    onPrimary: Color(0xFF003736),
    primaryContainer: Color(0xFF194E4D),
    onPrimaryContainer: Color(0xFFB8ECE9),
    secondary: Color(0xFFA1D2AA),
    onSecondary: Color(0xFF06391C),
    secondaryContainer: Color(0xFF225031),
    onSecondaryContainer: Color(0xFFBCEFC5),
    tertiary: Color(0xFFE8C08C),
    onTertiary: Color(0xFF442B00),
    tertiaryContainer: Color(0xFF5D4219),
    onTertiaryContainer: Color(0xFFFFDDB3),
    error: Color(0xFFFFB4AB),
    onError: Color(0xFF690005),
    errorContainer: Color(0xFF93000A),
    onErrorContainer: Color(0xFFFFDAD6),
    surface: Color(0xFF13140A),
    onSurface: Color(0xFFE4E4CC),
    onSurfaceVariant: Color(0xFFBFC8C7),
    outline: Color(0xFF899392),
    outlineVariant: Color(0xFF404848),
    shadow: Color(0xFF000000),
    scrim: Color(0xFF000000),
    inverseSurface: Color(0xFFE4E4CC),
    onInverseSurface: Color(0xFF1B1D0E),
    inversePrimary: Color(0xFF0F4746),
    surfaceDim: Color(0xFF13140A),
    surfaceBright: Color(0xFF393A28),
    surfaceContainerLowest: Color(0xFF0E1006),
    surfaceContainerLow: Color(0xFF1B1D0E),
    surfaceContainer: Color(0xFF1F2112),
    surfaceContainerHigh: Color(0xFF292B1C),
    surfaceContainerHighest: Color(0xFF353626),
  );
  return _buildTheme(scheme);
}

TextStyle _jakarta({
  required double size,
  required double height,
  required double letterSpacing,
  required FontWeight weight,
  required Color color,
}) {
  return GoogleFonts.plusJakartaSans(
    fontSize: size,
    height: height / size,
    letterSpacing: letterSpacing,
    fontWeight: weight,
    color: color,
  );
}

/// M3 baseline type scale with Plus Jakarta Sans for brand and plain slots.
TextTheme craftrBaselineTextTheme(ColorScheme scheme) {
  final on = scheme.onSurface;
  return TextTheme(
    displayLarge: _jakarta(
      size: 57,
      height: 64,
      letterSpacing: -0.2,
      weight: FontWeight.w400,
      color: on,
    ),
    displayMedium: _jakarta(
      size: 45,
      height: 52,
      letterSpacing: 0,
      weight: FontWeight.w400,
      color: on,
    ),
    displaySmall: _jakarta(
      size: 36,
      height: 44,
      letterSpacing: 0,
      weight: FontWeight.w400,
      color: on,
    ),
    headlineLarge: _jakarta(
      size: 32,
      height: 40,
      letterSpacing: 0,
      weight: FontWeight.w400,
      color: on,
    ),
    headlineMedium: _jakarta(
      size: 28,
      height: 36,
      letterSpacing: 0,
      weight: FontWeight.w400,
      color: on,
    ),
    headlineSmall: _jakarta(
      size: 24,
      height: 32,
      letterSpacing: 0,
      weight: FontWeight.w400,
      color: on,
    ),
    titleLarge: _jakarta(
      size: 22,
      height: 28,
      letterSpacing: 0,
      weight: FontWeight.w400,
      color: on,
    ),
    titleMedium: _jakarta(
      size: 16,
      height: 24,
      letterSpacing: 0.2,
      weight: FontWeight.w500,
      color: on,
    ),
    titleSmall: _jakarta(
      size: 14,
      height: 20,
      letterSpacing: 0.1,
      weight: FontWeight.w500,
      color: on,
    ),
    bodyLarge: _jakarta(
      size: 16,
      height: 24,
      letterSpacing: 0.5,
      weight: FontWeight.w400,
      color: on,
    ),
    bodyMedium: _jakarta(
      size: 14,
      height: 20,
      letterSpacing: 0.2,
      weight: FontWeight.w400,
      color: on,
    ),
    bodySmall: _jakarta(
      size: 12,
      height: 16,
      letterSpacing: 0.4,
      weight: FontWeight.w400,
      color: on,
    ),
    labelLarge: _jakarta(
      size: 14,
      height: 20,
      letterSpacing: 0.1,
      weight: FontWeight.w500,
      color: on,
    ),
    labelMedium: _jakarta(
      size: 12,
      height: 16,
      letterSpacing: 0.5,
      weight: FontWeight.w500,
      color: on,
    ),
    labelSmall: _jakarta(
      size: 11,
      height: 16,
      letterSpacing: 0.5,
      weight: FontWeight.w500,
      color: on,
    ),
  );
}

/// M3 Emphasized type scale — same sizes, heavier weights / tracking tweaks.
TextTheme craftrEmphasizedTextTheme(ColorScheme scheme) {
  final on = scheme.onSurface;
  return TextTheme(
    displayLarge: _jakarta(
      size: 57,
      height: 64,
      letterSpacing: 0,
      weight: FontWeight.w500,
      color: on,
    ),
    displayMedium: _jakarta(
      size: 45,
      height: 52,
      letterSpacing: 0,
      weight: FontWeight.w500,
      color: on,
    ),
    displaySmall: _jakarta(
      size: 36,
      height: 44,
      letterSpacing: 0,
      weight: FontWeight.w500,
      color: on,
    ),
    headlineLarge: _jakarta(
      size: 32,
      height: 40,
      letterSpacing: 0,
      weight: FontWeight.w500,
      color: on,
    ),
    headlineMedium: _jakarta(
      size: 28,
      height: 36,
      letterSpacing: 0,
      weight: FontWeight.w500,
      color: on,
    ),
    headlineSmall: _jakarta(
      size: 24,
      height: 32,
      letterSpacing: 0,
      weight: FontWeight.w500,
      color: on,
    ),
    titleLarge: _jakarta(
      size: 22,
      height: 28,
      letterSpacing: 0,
      weight: FontWeight.w500,
      color: on,
    ),
    titleMedium: _jakarta(
      size: 16,
      height: 24,
      letterSpacing: 0.15,
      weight: FontWeight.w700,
      color: on,
    ),
    titleSmall: _jakarta(
      size: 14,
      height: 20,
      letterSpacing: 0.1,
      weight: FontWeight.w700,
      color: on,
    ),
    bodyLarge: _jakarta(
      size: 16,
      height: 24,
      letterSpacing: 0.15,
      weight: FontWeight.w500,
      color: on,
    ),
    bodyMedium: _jakarta(
      size: 14,
      height: 20,
      letterSpacing: 0.25,
      weight: FontWeight.w500,
      color: on,
    ),
    bodySmall: _jakarta(
      size: 12,
      height: 16,
      letterSpacing: 0.4,
      weight: FontWeight.w500,
      color: on,
    ),
    labelLarge: _jakarta(
      size: 14,
      height: 20,
      letterSpacing: 0.1,
      weight: FontWeight.w700,
      color: on,
    ),
    labelMedium: _jakarta(
      size: 12,
      height: 16,
      letterSpacing: 0.5,
      weight: FontWeight.w700,
      color: on,
    ),
    labelSmall: _jakarta(
      size: 11,
      height: 16,
      letterSpacing: 0.5,
      weight: FontWeight.w700,
      color: on,
    ),
  );
}

ThemeData _buildTheme(ColorScheme scheme) {
  final textTheme = craftrBaselineTextTheme(scheme);
  final emphasized = craftrEmphasizedTextTheme(scheme);
  // Body = surface; navigation chrome (app bar / nav bar) = surfaceContainer.
  final scaffoldSurface = scheme.surface;
  final statusBarStyle = scheme.brightness == Brightness.light
      ? const SystemUiOverlayStyle(
          statusBarColor: Colors.transparent,
          statusBarIconBrightness: Brightness.dark,
          statusBarBrightness: Brightness.light,
        )
      : const SystemUiOverlayStyle(
          statusBarColor: Colors.transparent,
          statusBarIconBrightness: Brightness.light,
          statusBarBrightness: Brightness.dark,
        );

  const filledFieldRadius = BorderRadius.only(
    topLeft: Radius.circular(4),
    topRight: Radius.circular(4),
  );

  return ThemeData(
    useMaterial3: true,
    brightness: scheme.brightness,
    colorScheme: scheme,
    scaffoldBackgroundColor: scaffoldSurface,
    canvasColor: scaffoldSurface,
    extensions: <ThemeExtension<dynamic>>[
      EmphasizedTextTheme(textTheme: emphasized),
    ],
    dialogTheme: DialogThemeData(
      backgroundColor: scheme.surfaceContainer,
      elevation: 6, // level 3
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: scheme.surfaceContainer,
      modalBackgroundColor: scheme.surfaceContainer,
      dragHandleColor: scheme.outline.withValues(alpha: 0.45),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
    ),
    textTheme: textTheme,
    appBarTheme: AppBarTheme(
      // Opaque nav region — no glass/blur. Slight lift when content scrolls under.
      backgroundColor: scheme.surfaceContainer,
      foregroundColor: scheme.onSurface,
      systemOverlayStyle: statusBarStyle,
      elevation: 0,
      scrolledUnderElevation: 3, // level 2
      surfaceTintColor: Colors.transparent,
      shadowColor: scheme.shadow.withValues(alpha: 0.18),
      centerTitle: true,
      toolbarHeight: 92,
      titleTextStyle: emphasized.titleLarge?.copyWith(
        color: scheme.onSurface,
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: scheme.surfaceContainerHighest,
      border: const OutlineInputBorder(
        borderRadius: filledFieldRadius,
        borderSide: BorderSide.none,
      ),
      enabledBorder: const OutlineInputBorder(
        borderRadius: filledFieldRadius,
        borderSide: BorderSide.none,
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: filledFieldRadius,
        borderSide: BorderSide(color: scheme.primary, width: 1.2),
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
    ),
    cardTheme: CardThemeData(
      elevation: 0,
      color: scheme.surfaceContainerHighest,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      clipBehavior: Clip.antiAlias,
    ),
    chipTheme: ChipThemeData(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      selectedColor: scheme.secondaryContainer,
      backgroundColor: scheme.surfaceContainer,
      labelStyle: textTheme.labelLarge?.copyWith(
        color: scheme.onSurfaceVariant,
      ),
      secondaryLabelStyle: emphasized.labelLarge?.copyWith(
        color: scheme.onSecondaryContainer,
      ),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
    ),
    navigationBarTheme: NavigationBarThemeData(
      height: 64,
      elevation: 3, // level 2
      backgroundColor: scheme.surfaceContainer,
      indicatorColor: scheme.secondaryContainer,
      indicatorShape: const StadiumBorder(),
      surfaceTintColor: Colors.transparent,
      labelTextStyle: WidgetStateProperty.resolveWith((states) {
        final selected = states.contains(WidgetState.selected);
        if (selected) {
          return emphasized.labelLarge?.copyWith(color: scheme.secondary);
        }
        return textTheme.labelLarge?.copyWith(
          color: scheme.onSurfaceVariant,
        );
      }),
      iconTheme: WidgetStateProperty.resolveWith((states) {
        final selected = states.contains(WidgetState.selected);
        return IconThemeData(
          size: 24,
          color: selected
              ? scheme.onSecondaryContainer
              : scheme.onSurfaceVariant,
        );
      }),
    ),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: scheme.primaryContainer,
      // Light: cream surface on dark container for readable labels/icons.
      foregroundColor: scheme.brightness == Brightness.light
          ? scheme.surface
          : scheme.onPrimaryContainer,
      elevation: 6, // level 3
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    ),
  );
}
