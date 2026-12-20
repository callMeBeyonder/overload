import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Shared motion vocabulary for the Tactile Iron system. One place for
/// durations and curves so presses, selections, layout changes and
/// celebratory moments all feel like the same machine.
class AppMotion {
  const AppMotion._();

  /// Keycap press / immediate touch feedback.
  static const Duration fast = Duration(milliseconds: 120);

  /// Selection, toggle, small value changes.
  static const Duration base = Duration(milliseconds: 180);

  /// Layout changes, expansions, view transitions.
  static const Duration slow = Duration(milliseconds: 280);

  /// Entering screens and celebratory moments.
  static const Duration enter = Duration(milliseconds: 420);

  static const Curve standard = Curves.easeOutCubic;
  static const Curve exit = Curves.easeInCubic;
  static const Curve spring = Curves.easeOutBack;
}

/// Overload's Tactile Iron visual system.
///
/// A dark-first hardware interface: charcoal chassis, inset wells, raised
/// keycaps, mono telemetry labels, an orange primary signal and mint for
/// completed work. Space Grotesk handles large numbers and headings, Inter
/// handles reading copy, and JetBrains Mono handles labels, targets and
/// anything the lifter scans rather than reads.
class AppTheme {
  const AppTheme._();

  static const String fontFamily = 'Inter';
  static const String displayFontFamily = 'SpaceGrotesk';
  static const String monoFontFamily = 'JetBrainsMono';

  static const Color _darkBackground = Color(0xFF0D0E11);
  static const Color _darkSurface = Color(0xFF16181D);
  static const Color _darkInk = Color(0xFFF2F4F8);
  static const Color _darkMuted = Color(0xFF828A99);
  static const Color _darkLine = Color(0xFF2B303A);

  static const Color _lightBackground = Color(0xFFF2F0EB);
  static const Color _lightSurface = Color(0xFFFFFFFF);
  static const Color _lightInk = Color(0xFF101216);
  static const Color _lightMuted = Color(0xFF5E6674);
  static const Color _lightLine = Color(0xFFDCD7CE);
  static const Color _lightFill = Color(0xFFE9E6DF);

  static ThemeData light() => _build(Brightness.light);

  static ThemeData dark() => _build(Brightness.dark);

  static ThemeData _build(Brightness brightness) {
    final isDark = brightness == Brightness.dark;
    final scheme = _scheme(brightness);
    final background = isDark ? _darkBackground : _lightBackground;
    final surface = isDark ? _darkSurface : _lightSurface;
    final line = isDark ? _darkLine : _lightLine;
    final ink = isDark ? _darkInk : _lightInk;
    final muted = isDark ? _darkMuted : _lightMuted;
    final surfaceElevated = isDark
        ? const Color(0xFF1B1E25)
        : const Color(0xFFFFFFFF);
    final textTheme = _textTheme(brightness);
    final radius = BorderRadius.circular(12);

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      extensions: [isDark ? OverloadTokens.dark : OverloadTokens.light],
      fontFamily: fontFamily,
      scaffoldBackgroundColor: background,
      canvasColor: background,
      cardColor: surface,
      dividerColor: scheme.outlineVariant,
      visualDensity: VisualDensity.standard,
      splashFactory: InkRipple.splashFactory,
      textSelectionTheme: TextSelectionThemeData(
        selectionColor: scheme.primary.withValues(alpha: 0.28),
        selectionHandleColor: scheme.primary,
        cursorColor: scheme.primary,
      ),
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: FadeForwardsPageTransitionsBuilder(),
        },
      ),
      textTheme: textTheme,
      primaryTextTheme: textTheme,
      iconTheme: IconThemeData(color: ink, size: 21),
      cardTheme: CardThemeData(
        elevation: 0,
        color: surface,
        surfaceTintColor: Colors.transparent,
        shadowColor: Colors.transparent,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: BorderSide(color: scheme.outlineVariant, width: 1),
        ),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: background,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleSpacing: 18,
        systemOverlayStyle: isDark
            ? SystemUiOverlayStyle.light
            : SystemUiOverlayStyle.dark,
        titleTextStyle: TextStyle(
          fontFamily: displayFontFamily,
          fontSize: 20,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.5,
          color: ink,
        ),
        iconTheme: IconThemeData(color: ink, size: 20),
        actionsIconTheme: IconThemeData(color: ink, size: 20),
      ),
      navigationBarTheme: NavigationBarThemeData(
        height: 66,
        elevation: 0,
        backgroundColor: isDark ? const Color(0xFF16181D) : surface,
        surfaceTintColor: Colors.transparent,
        // Active keycap well with an ink label, per the concept's dock.
        indicatorColor: isDark
            ? const Color(0xFF20232B)
            : const Color(0xFFE9E6DF),
        indicatorShape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8),
          side: BorderSide(
            color: isDark ? const Color(0xFF343A46) : const Color(0xFFD1CCC3),
          ),
        ),
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return TextStyle(
            fontFamily: monoFontFamily,
            fontSize: 10,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.7,
            color: selected ? ink : muted,
          );
        }),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return IconThemeData(size: 21, color: selected ? ink : muted);
        }),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: isDark ? const Color(0xFF07080A) : const Color(0xFFF7F5F0),
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 14,
        ),
        hintStyle: textTheme.bodyMedium?.copyWith(color: muted),
        labelStyle: textTheme.labelMedium?.copyWith(color: muted),
        suffixStyle: textTheme.labelMedium?.copyWith(color: muted),
        prefixIconColor: muted,
        suffixIconColor: muted,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: BorderSide(color: line, width: 1),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: BorderSide(color: line, width: 1),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: BorderSide(color: scheme.primary, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: BorderSide(color: scheme.error, width: 1.2),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: BorderSide(color: scheme.error, width: 1.5),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(48, 50),
          backgroundColor: scheme.primary,
          foregroundColor: scheme.onPrimary,
          disabledBackgroundColor: isDark
              ? const Color(0xFF24272F)
              : const Color(0xFFE1DDD5),
          disabledForegroundColor: muted,
          elevation: 0,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
          textStyle: const TextStyle(
            fontFamily: monoFontFamily,
            fontSize: 12,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.55,
          ),
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: scheme.primary,
        foregroundColor: scheme.onPrimary,
        elevation: 0,
        focusElevation: 0,
        hoverElevation: 0,
        highlightElevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        extendedTextStyle: const TextStyle(
          fontFamily: monoFontFamily,
          fontSize: 12,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.4,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(44, 44),
          foregroundColor: ink,
          side: BorderSide(
            color: isDark ? const Color(0xFF353B48) : const Color(0xFFCFC9BE),
            width: 1,
          ),
          backgroundColor: isDark
              ? const Color(0xFF20232B)
              : const Color(0xFFF7F5F0),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          textStyle: const TextStyle(
            fontFamily: monoFontFamily,
            fontSize: 11,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.45,
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: scheme.primary,
          minimumSize: const Size(44, 44),
          textStyle: const TextStyle(
            fontFamily: monoFontFamily,
            fontSize: 11,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.35,
          ),
        ),
      ),
      chipTheme: ChipThemeData(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
        side: BorderSide.none,
        backgroundColor: isDark ? const Color(0xFF20232B) : _lightFill,
        // Selected chip = mint keycap treatment used across the app
        // (workout set-type chips, segmented wells), not an orange tint.
        selectedColor: scheme.secondaryContainer,
        labelStyle: TextStyle(
          fontFamily: monoFontFamily,
          fontSize: 10,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.35,
          color: ink,
        ),
        secondaryLabelStyle: TextStyle(
          fontFamily: monoFontFamily,
          fontSize: 10,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.35,
          color: scheme.onSecondaryContainer,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      ),
      dividerTheme: DividerThemeData(
        color: scheme.outlineVariant,
        thickness: 1,
        space: 1,
      ),
      scrollbarTheme: ScrollbarThemeData(
        thumbColor: WidgetStatePropertyAll(muted.withValues(alpha: 0.55)),
        thickness: const WidgetStatePropertyAll(4),
        radius: const Radius.circular(99),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: isDark
            ? const Color(0xFF262A34)
            : const Color(0xFF15171C),
        contentTextStyle: TextStyle(
          fontFamily: fontFamily,
          color: isDark ? _darkInk : const Color(0xFFF2F4F8),
          fontWeight: FontWeight.w500,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8),
          side: BorderSide(
            color: isDark ? const Color(0xFF3A404C) : Colors.transparent,
          ),
        ),
      ),
      listTileTheme: ListTileThemeData(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        iconColor: muted,
        textColor: ink,
        titleTextStyle: TextStyle(
          fontFamily: fontFamily,
          fontSize: 14,
          fontWeight: FontWeight.w600,
          color: ink,
        ),
        subtitleTextStyle: TextStyle(
          fontFamily: fontFamily,
          fontSize: 12,
          fontWeight: FontWeight.w500,
          color: muted,
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: surfaceElevated,
        surfaceTintColor: Colors.transparent,
        modalBackgroundColor: surfaceElevated,
        modalBarrierColor: Colors.black.withValues(alpha: 0.62),
        showDragHandle: true,
        dragHandleColor: isDark
            ? const Color(0xFF3A404C)
            : const Color(0xFFC9C3B8),
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: surfaceElevated,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: scheme.outlineVariant),
        ),
        titleTextStyle: TextStyle(
          fontFamily: displayFontFamily,
          fontSize: 20,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.4,
          color: ink,
        ),
        contentTextStyle: TextStyle(
          fontFamily: fontFamily,
          fontSize: 14,
          height: 1.45,
          color: muted,
        ),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: surfaceElevated,
        surfaceTintColor: Colors.transparent,
        elevation: 10,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: BorderSide(color: scheme.outlineVariant),
        ),
        textStyle: TextStyle(
          fontFamily: fontFamily,
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: ink,
        ),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: scheme.primary,
        linearTrackColor: scheme.outlineVariant,
        linearMinHeight: 4,
        borderRadius: BorderRadius.circular(99),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return scheme.onSecondary;
          }
          return isDark ? const Color(0xFF9BA3B2) : const Color(0xFFFFFFFF);
        }),
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return scheme.secondary;
          }
          return isDark ? const Color(0xFF2A2E36) : const Color(0xFFD9D4CA);
        }),
        trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
      ),
      sliderTheme: SliderThemeData(
        activeTrackColor: scheme.primary,
        inactiveTrackColor: line,
        thumbColor: scheme.primary,
        overlayColor: scheme.primary.withValues(alpha: 0.12),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          backgroundColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.selected)) {
              return isDark ? const Color(0xFF2B303B) : const Color(0xFFFFFFFF);
            }
            return isDark ? const Color(0xFF07080A) : const Color(0xFFE9E6DF);
          }),
          foregroundColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.selected)) {
              return ink;
            }
            return muted;
          }),
          side: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.selected)) {
              return BorderSide(
                color: isDark
                    ? const Color(0xFF3B424F)
                    : const Color(0xFFD1CCC3),
              );
            }
            return BorderSide.none;
          }),
          shape: WidgetStatePropertyAll(
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
          ),
          textStyle: WidgetStatePropertyAll(
            const TextStyle(
              fontFamily: monoFontFamily,
              fontSize: 10,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.4,
            ),
          ),
        ),
      ),
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFFF2F4F8) : const Color(0xFF15171C),
          borderRadius: BorderRadius.circular(6),
        ),
        textStyle: TextStyle(
          color: isDark ? const Color(0xFF0D0E11) : const Color(0xFFF2F4F8),
          fontFamily: monoFontFamily,
          fontSize: 10,
          fontWeight: FontWeight.w700,
        ),
      ),
      splashColor: scheme.primary.withValues(alpha: 0.10),
      highlightColor: scheme.primary.withValues(alpha: 0.05),
    );
  }

  static ColorScheme _scheme(Brightness brightness) {
    if (brightness == Brightness.dark) {
      return const ColorScheme(
        brightness: Brightness.dark,
        primary: Color(0xFFFF5522),
        onPrimary: Color(0xFF0B0B0D),
        primaryContainer: Color(0xFF3B1B11),
        onPrimaryContainer: Color(0xFFFFA184),
        secondary: Color(0xFF24E58C),
        onSecondary: Color(0xFF06140D),
        secondaryContainer: Color(0xFF0D2A1F),
        onSecondaryContainer: Color(0xFF8BFFC8),
        tertiary: Color(0xFF5EA2FF),
        onTertiary: Color(0xFF06142B),
        tertiaryContainer: Color(0xFF12233D),
        onTertiaryContainer: Color(0xFFC2DAFF),
        error: Color(0xFFFF4C4C),
        onError: Color(0xFF1A0505),
        errorContainer: Color(0xFF3A1010),
        onErrorContainer: Color(0xFFFFC9C7),
        surface: Color(0xFF16181D),
        onSurface: Color(0xFFF2F4F8),
        surfaceContainerLowest: Color(0xFF07080A),
        surfaceContainerLow: Color(0xFF101216),
        surfaceContainer: Color(0xFF1B1E25),
        surfaceContainerHigh: Color(0xFF20232B),
        surfaceContainerHighest: Color(0xFF262A34),
        onSurfaceVariant: Color(0xFF828A99),
        outline: Color(0xFF3A404C),
        outlineVariant: Color(0xFF2B303A),
        shadow: Color(0xFF000000),
        scrim: Color(0xFF000000),
        inverseSurface: Color(0xFFF2F4F8),
        onInverseSurface: Color(0xFF0D0E11),
        inversePrimary: Color(0xFFFF5522),
        surfaceTint: Colors.transparent,
      );
    }
    return const ColorScheme(
      brightness: Brightness.light,
      primary: Color(0xFFE94A1A),
      onPrimary: Color(0xFF140805),
      primaryContainer: Color(0xFFFFE1D6),
      onPrimaryContainer: Color(0xFF7A2208),
      secondary: Color(0xFF087A4D),
      onSecondary: Color(0xFFFFFFFF),
      secondaryContainer: Color(0xFFD7F5E7),
      onSecondaryContainer: Color(0xFF064E2B),
      tertiary: Color(0xFF2456D6),
      onTertiary: Color(0xFFFFFFFF),
      tertiaryContainer: Color(0xFFE8EEFF),
      onTertiaryContainer: Color(0xFF17368A),
      error: Color(0xFFD92D20),
      onError: Color(0xFFFFFFFF),
      errorContainer: Color(0xFFFEE4E2),
      onErrorContainer: Color(0xFF7A1410),
      surface: Color(0xFFFFFFFF),
      onSurface: Color(0xFF101216),
      surfaceContainerLowest: Color(0xFFFFFFFF),
      surfaceContainerLow: Color(0xFFF8F6F1),
      surfaceContainer: Color(0xFFEFECE5),
      surfaceContainerHigh: Color(0xFFE6E2DA),
      surfaceContainerHighest: Color(0xFFDCD7CE),
      onSurfaceVariant: Color(0xFF5E6674),
      outline: Color(0xFFB8B2A7),
      outlineVariant: Color(0xFFDCD7CE),
      shadow: Color(0xFF000000),
      scrim: Color(0xFF000000),
      inverseSurface: Color(0xFF15171C),
      onInverseSurface: Color(0xFFF2F4F8),
      inversePrimary: Color(0xFFFF5522),
      surfaceTint: Colors.transparent,
    );
  }

  static TextTheme _textTheme(Brightness brightness) {
    final base = brightness == Brightness.dark
        ? Typography.material2021().white
        : Typography.material2021().black;
    final ink = brightness == Brightness.dark ? _darkInk : _lightInk;
    final muted = brightness == Brightness.dark ? _darkMuted : _lightMuted;

    TextStyle display(
      double size,
      FontWeight weight, {
      double height = 1.05,
      double letterSpacing = -0.8,
      Color? color,
    }) {
      return TextStyle(
        fontFamily: displayFontFamily,
        fontSize: size,
        fontWeight: weight,
        height: height,
        letterSpacing: letterSpacing,
        color: color ?? ink,
        fontFeatures: const [FontFeature.tabularFigures()],
      );
    }

    TextStyle body(
      double size,
      FontWeight weight, {
      double height = 1.45,
      double letterSpacing = 0,
      Color? color,
    }) {
      return TextStyle(
        fontFamily: fontFamily,
        fontSize: size,
        fontWeight: weight,
        height: height,
        letterSpacing: letterSpacing,
        color: color ?? ink,
        fontFeatures: const [FontFeature.tabularFigures()],
      );
    }

    TextStyle mono(
      double size,
      FontWeight weight, {
      double height = 1.2,
      double letterSpacing = 0.4,
      Color? color,
    }) {
      return TextStyle(
        fontFamily: monoFontFamily,
        fontSize: size,
        fontWeight: weight,
        height: height,
        letterSpacing: letterSpacing,
        color: color ?? ink,
        fontFeatures: const [FontFeature.tabularFigures()],
      );
    }

    return base.copyWith(
      displayLarge: display(
        36,
        FontWeight.w700,
        height: 1.0,
        letterSpacing: -1.2,
      ),
      displayMedium: display(
        30,
        FontWeight.w700,
        height: 1.02,
        letterSpacing: -1.0,
      ),
      displaySmall: display(
        26,
        FontWeight.w700,
        height: 1.08,
        letterSpacing: -0.8,
      ),
      headlineLarge: display(
        24,
        FontWeight.w700,
        height: 1.12,
        letterSpacing: -0.7,
      ),
      headlineMedium: display(
        21,
        FontWeight.w700,
        height: 1.15,
        letterSpacing: -0.5,
      ),
      headlineSmall: display(
        18,
        FontWeight.w700,
        height: 1.2,
        letterSpacing: -0.4,
      ),
      titleLarge: display(
        18,
        FontWeight.w700,
        height: 1.22,
        letterSpacing: -0.35,
      ),
      titleMedium: body(15, FontWeight.w600, height: 1.3, letterSpacing: -0.05),
      titleSmall: body(13.5, FontWeight.w600, height: 1.35),
      bodyLarge: body(15, FontWeight.w500, height: 1.42),
      bodyMedium: body(14, FontWeight.w400, height: 1.5),
      bodySmall: body(12, FontWeight.w500, height: 1.4, color: muted),
      labelLarge: mono(12, FontWeight.w700, height: 1.2, letterSpacing: 0.5),
      labelMedium: mono(
        11,
        FontWeight.w700,
        height: 1.2,
        letterSpacing: 0.5,
      ),
      labelSmall: mono(
        10.5,
        FontWeight.w700,
        height: 1.2,
        letterSpacing: 0.55,
        color: muted,
      ),
    );
  }
}

/// Non-Material design tokens: elevated surfaces, fills, signal colours,
/// warning colours and the RIR 0–6 semantic scale.
class OverloadTokens extends ThemeExtension<OverloadTokens> {
  const OverloadTokens({
    required this.surfaceElevated,
    required this.fill,
    required this.lineStrong,
    required this.warning,
    required this.warningContainer,
    required this.rirColors,
    required this.success,
    required this.successContainer,
    required this.onSuccess,
    required this.keycap,
    required this.keycapBorder,
    required this.well,
    required this.chassis,
    required this.ledOff,
    required this.orangeDim,
    required this.mintDim,
    required this.primaryEdge,
    required this.primaryEdgeDeep,
  });

  final Color surfaceElevated;
  final Color fill;
  final Color lineStrong;
  final Color warning;
  final Color warningContainer;
  final List<Color> rirColors;
  final Color success;
  final Color successContainer;
  final Color onSuccess;
  final Color keycap;
  final Color keycapBorder;
  final Color well;
  final Color chassis;
  final Color ledOff;
  final Color orangeDim;
  final Color mintDim;

  /// Darker bottom edge for orange keycaps and the engage button. Lives on
  /// the theme so light mode gets its own machined edge instead of reusing
  /// dark-mode hex values.
  final Color primaryEdge;
  final Color primaryEdgeDeep;

  static const List<Color> _rirScale = [
    Color(0xFFEF4444),
    Color(0xFFF97316),
    Color(0xFFF59E0B),
    Color(0xFFFACC15),
    Color(0xFF22C55E),
    Color(0xFF16A34A),
    Color(0xFF3B82F6),
  ];

  static const OverloadTokens light = OverloadTokens(
    surfaceElevated: Color(0xFFFFFFFF),
    fill: Color(0xFFE9E6DF),
    lineStrong: Color(0xFFB8B2A7),
    warning: Color(0xFFB45309),
    warningContainer: Color(0xFFFEF3C7),
    rirColors: _rirScale,
    success: Color(0xFF087A4D),
    successContainer: Color(0xFFD7F5E7),
    onSuccess: Color(0xFFFFFFFF),
    keycap: Color(0xFFF7F5F0),
    keycapBorder: Color(0xFFCFC9BE),
    well: Color(0xFFE7E3DA),
    chassis: Color(0xFFF2F0EB),
    ledOff: Color(0xFFD1CCC3),
    orangeDim: Color(0xFFFFE1D6),
    mintDim: Color(0xFFD7F5E7),
    primaryEdge: Color(0xFFB53A12),
    primaryEdgeDeep: Color(0xFF9E300C),
  );

  static const OverloadTokens dark = OverloadTokens(
    surfaceElevated: Color(0xFF1B1E25),
    fill: Color(0xFF20232B),
    lineStrong: Color(0xFF3A404C),
    warning: Color(0xFFFFB224),
    warningContainer: Color(0xFF2E230B),
    rirColors: _rirScale,
    success: Color(0xFF24E58C),
    successContainer: Color(0xFF0D2A1F),
    onSuccess: Color(0xFF06140D),
    keycap: Color(0xFF20232B),
    keycapBorder: Color(0xFF353B48),
    well: Color(0xFF07080A),
    chassis: Color(0xFF0D0E11),
    ledOff: Color(0xFF2D323E),
    orangeDim: Color(0xFF2A1510),
    mintDim: Color(0xFF0D2A1F),
    primaryEdge: Color(0xFFC7370C),
    primaryEdgeDeep: Color(0xFFBD3208),
  );

  @override
  OverloadTokens copyWith({
    Color? surfaceElevated,
    Color? fill,
    Color? lineStrong,
    Color? warning,
    Color? warningContainer,
    List<Color>? rirColors,
    Color? success,
    Color? successContainer,
    Color? onSuccess,
    Color? keycap,
    Color? keycapBorder,
    Color? well,
    Color? chassis,
    Color? ledOff,
    Color? orangeDim,
    Color? mintDim,
    Color? primaryEdge,
    Color? primaryEdgeDeep,
  }) {
    return OverloadTokens(
      surfaceElevated: surfaceElevated ?? this.surfaceElevated,
      fill: fill ?? this.fill,
      lineStrong: lineStrong ?? this.lineStrong,
      warning: warning ?? this.warning,
      warningContainer: warningContainer ?? this.warningContainer,
      rirColors: rirColors ?? this.rirColors,
      success: success ?? this.success,
      successContainer: successContainer ?? this.successContainer,
      onSuccess: onSuccess ?? this.onSuccess,
      keycap: keycap ?? this.keycap,
      keycapBorder: keycapBorder ?? this.keycapBorder,
      well: well ?? this.well,
      chassis: chassis ?? this.chassis,
      ledOff: ledOff ?? this.ledOff,
      orangeDim: orangeDim ?? this.orangeDim,
      mintDim: mintDim ?? this.mintDim,
      primaryEdge: primaryEdge ?? this.primaryEdge,
      primaryEdgeDeep: primaryEdgeDeep ?? this.primaryEdgeDeep,
    );
  }

  @override
  ThemeExtension<OverloadTokens> lerp(
    covariant ThemeExtension<OverloadTokens>? other,
    double t,
  ) {
    if (other is! OverloadTokens) return this;
    return OverloadTokens(
      surfaceElevated: Color.lerp(surfaceElevated, other.surfaceElevated, t)!,
      fill: Color.lerp(fill, other.fill, t)!,
      lineStrong: Color.lerp(lineStrong, other.lineStrong, t)!,
      warning: Color.lerp(warning, other.warning, t)!,
      warningContainer: Color.lerp(
        warningContainer,
        other.warningContainer,
        t,
      )!,
      rirColors: rirColors,
      success: Color.lerp(success, other.success, t)!,
      successContainer: Color.lerp(
        successContainer,
        other.successContainer,
        t,
      )!,
      onSuccess: Color.lerp(onSuccess, other.onSuccess, t)!,
      keycap: Color.lerp(keycap, other.keycap, t)!,
      keycapBorder: Color.lerp(keycapBorder, other.keycapBorder, t)!,
      well: Color.lerp(well, other.well, t)!,
      chassis: Color.lerp(chassis, other.chassis, t)!,
      ledOff: Color.lerp(ledOff, other.ledOff, t)!,
      orangeDim: Color.lerp(orangeDim, other.orangeDim, t)!,
      mintDim: Color.lerp(mintDim, other.mintDim, t)!,
      primaryEdge: Color.lerp(primaryEdge, other.primaryEdge, t)!,
      primaryEdgeDeep: Color.lerp(primaryEdgeDeep, other.primaryEdgeDeep, t)!,
    );
  }
}
