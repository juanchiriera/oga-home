import 'package:oga/design_system/motion.dart';
import 'package:oga/design_system/shape.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

/// Small common buttons: CornerFull at rest, CornerSmall (8) while pressed.
///
/// From M3 `buttons.md` pressed-shape table (XS/S → 8dp) and BaselineButton
/// `ContainerShapeRound` / `PressedContainerShape`. Shape morph is spatial;
/// Flutter has no spring physics (`platforms.md`), so the duration is the
/// expressive fast-spatial web fallback.
ButtonStyle _m3SmallButtonStyle({
  required TextStyle? textStyle,
  Color? foregroundColor,
  WidgetStateProperty<BorderSide?>? side,
  WidgetStateProperty<double?>? elevation,
  EdgeInsetsGeometry padding = const EdgeInsets.symmetric(horizontal: 16),
}) {
  return ButtonStyle(
    animationDuration: M3Motion.fastSpatialDuration,
    textStyle: WidgetStatePropertyAll(textStyle),
    foregroundColor: foregroundColor == null
        ? null
        : WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.disabled)) {
              // DisabledLabelTextOpacity 0.38. Color is resolved by the caller
              // via [foregroundColor]; disabled falls back inside the theme.
              return foregroundColor.withValues(alpha: 0.38);
            }
            return foregroundColor;
          }),
    elevation: elevation,
    side: side,
    iconSize: const WidgetStatePropertyAll(20),
    minimumSize: const WidgetStatePropertyAll(Size(48, 40)),
    padding: WidgetStatePropertyAll(padding),
    shape: WidgetStateProperty.resolveWith((states) {
      if (states.contains(WidgetState.pressed)) {
        return RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(M3Shape.small),
        );
      }
      return const StadiumBorder();
    }),
  );
}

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
  EmphasizedTextTheme lerp(
    ThemeExtension<EmphasizedTextTheme>? other,
    double t,
  ) {
    if (other is! EmphasizedTextTheme) return this;
    return EmphasizedTextTheme(
      textTheme: TextTheme.lerp(textTheme, other.textTheme, t),
    );
  }
}

/// Convenience accessor for [EmphasizedTextTheme].
///
/// Falls back to the baseline [ThemeData.textTheme] when the extension is
/// missing (e.g. tests that mount widgets without [craftrLightTheme]).
extension EmphasizedTextThemeContext on BuildContext {
  TextTheme get emphasizedTextTheme {
    final theme = Theme.of(this);
    return theme.extension<EmphasizedTextTheme>()?.textTheme ?? theme.textTheme;
  }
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

  // Filled text field: CornerExtraSmallTop + active indicator (1dp / 2dp focus).
  final filledEnabled = UnderlineInputBorder(
    borderRadius: M3Shape.filledTextField,
    borderSide: BorderSide(color: scheme.onSurfaceVariant, width: 1),
  );
  final filledFocused = UnderlineInputBorder(
    borderRadius: M3Shape.filledTextField,
    borderSide: BorderSide(color: scheme.primary, width: 2),
  );
  final filledError = UnderlineInputBorder(
    borderRadius: M3Shape.filledTextField,
    borderSide: BorderSide(color: scheme.error, width: 1),
  );
  final filledFocusedError = UnderlineInputBorder(
    borderRadius: M3Shape.filledTextField,
    borderSide: BorderSide(color: scheme.error, width: 2),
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
    dividerTheme: DividerThemeData(
      color: scheme.outlineVariant,
      thickness: 1,
      space: 1,
    ),
    dialogTheme: DialogThemeData(
      // Basic dialog: surfaceContainerHigh, elevation level 3, CornerExtraLarge.
      // Heading is headline small; supporting text is body medium on surface variant.
      backgroundColor: scheme.surfaceContainerHigh,
      elevation: 6,
      titleTextStyle: textTheme.headlineSmall?.copyWith(
        color: scheme.onSurface,
      ),
      contentTextStyle: textTheme.bodyMedium?.copyWith(
        color: scheme.onSurfaceVariant,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: M3Shape.all(M3Shape.extraLarge),
      ),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      // From M3 containment.md: container → surfaceContainerLow,
      // drag handle → onSurfaceVariant. Elevation level 1, top corners 28dp,
      // drag handle 32×4, max width 640 (SheetBottom + bottom-sheet page).
      backgroundColor: scheme.surfaceContainerLow,
      modalBackgroundColor: scheme.surfaceContainerLow,
      elevation: 1,
      modalElevation: 1,
      dragHandleColor: scheme.onSurfaceVariant,
      dragHandleSize: const Size(32, 4),
      constraints: const BoxConstraints(maxWidth: 640),
      shape: RoundedRectangleBorder(
        borderRadius: M3Shape.top(M3Shape.extraLarge),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      elevation: 6, // level 3
      backgroundColor: scheme.inverseSurface,
      contentTextStyle: textTheme.bodyMedium?.copyWith(
        color: scheme.onInverseSurface,
      ),
      actionTextColor: scheme.inversePrimary,
      shape: RoundedRectangleBorder(
        borderRadius: M3Shape.all(M3Shape.extraSmall),
      ),
    ),
    menuTheme: MenuThemeData(
      style: MenuStyle(
        backgroundColor: WidgetStatePropertyAll(scheme.surfaceContainer),
        elevation: const WidgetStatePropertyAll(3), // level 2
        shape: WidgetStatePropertyAll(
          RoundedRectangleBorder(borderRadius: M3Shape.all(M3Shape.extraSmall)),
        ),
      ),
    ),
    textTheme: textTheme,
    appBarTheme: AppBarTheme(
      // Navigation region stays surfaceContainer (color.md). bars.md: no drop
      // shadow on scroll — separation is the container fill, not elevation.
      // Small app bar headline is title large (baseline).
      backgroundColor: scheme.surfaceContainer,
      foregroundColor: scheme.onSurface,
      systemOverlayStyle: statusBarStyle,
      elevation: 0,
      scrolledUnderElevation: 0,
      surfaceTintColor: Colors.transparent,
      shadowColor: Colors.transparent,
      centerTitle: true,
      // My design decision (not in M3): 92dp for brand logo + page subtitle.
      toolbarHeight: 92,
      titleTextStyle: textTheme.titleLarge?.copyWith(color: scheme.onSurface),
    ),
    filledButtonTheme: FilledButtonThemeData(
      // Emphasized label large for primary actions. Foreground stays unset so
      // filled keeps onPrimary and tonal keeps onSecondaryContainer.
      // Horizontal 16dp: expressive small-button padding (24dp is retired).
      style: _m3SmallButtonStyle(textStyle: emphasized.labelLarge),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: _m3SmallButtonStyle(
        textStyle: textTheme.labelLarge,
        // Level 1 at rest/pressed/focused, level 2 on hover, level 0 disabled.
        elevation: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.disabled)) return 0;
          if (states.contains(WidgetState.hovered)) return 3;
          return 1;
        }),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      // buttons.md: outline variant stroke, on surface variant label.
      style: _m3SmallButtonStyle(
        textStyle: textTheme.labelLarge,
        foregroundColor: scheme.onSurfaceVariant,
        side: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.disabled)) {
            return BorderSide(color: scheme.onSurface.withValues(alpha: 0.12));
          }
          if (states.contains(WidgetState.focused)) {
            return BorderSide(color: scheme.primary);
          }
          return BorderSide(color: scheme.outlineVariant);
        }),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      // Text buttons keep 12dp horizontal padding (M3 text-button inset).
      style: _m3SmallButtonStyle(
        textStyle: textTheme.labelLarge,
        padding: const EdgeInsets.symmetric(horizontal: 12),
      ),
    ),
    iconButtonTheme: IconButtonThemeData(
      // Small icon button (default): CornerFull, pressed CornerSmall,
      // selected round CornerMedium. Icon size stays the 24dp default.
      style: ButtonStyle(
        animationDuration: M3Motion.fastSpatialDuration,
        shape: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.pressed)) {
            return RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(M3Shape.small),
            );
          }
          if (states.contains(WidgetState.selected)) {
            return RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(M3Shape.medium),
            );
          }
          return const StadiumBorder();
        }),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: scheme.surfaceContainerHighest,
      border: filledEnabled,
      enabledBorder: filledEnabled,
      focusedBorder: filledFocused,
      errorBorder: filledError,
      focusedErrorBorder: filledFocusedError,
      // Filled text field: 16dp horizontal without icons, 8dp vertical.
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
    ),
    cardTheme: CardThemeData(
      elevation: 0,
      // From M3 color.md: card → surfaceContainerLow.
      color: scheme.surfaceContainerLow,
      shape: RoundedRectangleBorder(borderRadius: M3Shape.all(M3Shape.medium)),
      clipBehavior: Clip.antiAlias,
    ),
    // Chips use Flutter's M3 per-variant defaults (8dp corners, 18dp icons,
    // outlineVariant stroke, secondaryContainer when selected). A single
    // ChipTheme label/padding would override those selected-state colors.
    navigationBarTheme: NavigationBarThemeData(
      // Flexible navigation bar container height (64). Tall variant is 80.
      height: 64,
      elevation: 3, // level 2
      backgroundColor: scheme.surfaceContainer,
      indicatorColor: scheme.secondaryContainer,
      indicatorShape: const StadiumBorder(), // CornerFull
      surfaceTintColor: Colors.transparent,
      labelTextStyle: WidgetStateProperty.resolveWith((states) {
        final selected = states.contains(WidgetState.selected);
        if (selected) {
          return emphasized.labelMedium?.copyWith(color: scheme.secondary);
        }
        return textTheme.labelMedium?.copyWith(color: scheme.onSurfaceVariant);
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
    navigationRailTheme: NavigationRailThemeData(
      backgroundColor: scheme.surfaceContainer,
      elevation: 0,
      // Collapsed width 96dp (NavigationRailCollapsed.ContainerWidth).
      minWidth: 96,
      // Expanded minimum 220dp (NavigationRailExpanded.ContainerWidthMinimum).
      minExtendedWidth: 220,
      indicatorColor: scheme.secondaryContainer,
      indicatorShape: const StadiumBorder(),
      selectedIconTheme: IconThemeData(
        size: 24,
        color: scheme.onSecondaryContainer,
      ),
      unselectedIconTheme: IconThemeData(
        size: 24,
        color: scheme.onSurfaceVariant,
      ),
      // Destination label is label medium; selected is emphasized (bold)
      // and secondary (expressive active-label update).
      selectedLabelTextStyle: emphasized.labelMedium?.copyWith(
        color: scheme.secondary,
      ),
      unselectedLabelTextStyle: textTheme.labelMedium?.copyWith(
        color: scheme.onSurfaceVariant,
      ),
    ),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      // Default color style: primary container / on primary container.
      // onPrimaryContainer on this brand container is above 4.5:1.
      backgroundColor: scheme.primaryContainer,
      foregroundColor: scheme.onPrimaryContainer,
      elevation: 6, // level 3
      focusElevation: 6,
      highlightElevation: 6,
      hoverElevation: 8, // level 4
      iconSize: 24,
      shape: RoundedRectangleBorder(borderRadius: M3Shape.all(M3Shape.large)),
      // Small extended FAB (56dp, the recommended size): title medium,
      // 16dp leading/trailing, 8dp icon-label gap.
      extendedIconLabelSpacing: 8,
      extendedPadding: const EdgeInsetsDirectional.only(start: 16, end: 16),
      extendedTextStyle: emphasized.titleMedium?.copyWith(
        color: scheme.onPrimaryContainer,
      ),
    ),
  );
}
