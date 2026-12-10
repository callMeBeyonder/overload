import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Overload's visual system: a precision gym instrument.
///
/// Crisp 1px-bordered cards on a neutral canvas, tighter radii, one green
/// signal colour reserved for the next action and active states, and Inter
/// for all type. Numbers keep tabular figures so timers and totals don't
/// shift as they change. Icons are vendored Phosphor glyphs.
class AppTheme {
  const AppTheme._();

  static const String fontFamily = 'Inter';

  static const Color _lightBackground = Color(0xFFF5F6F8);
  static const Color _lightSurface = Color(0xFFFFFFFF);
  static const Color _lightInk = Color(0xFF0D1015);
  // #5C6370 keeps small muted text above 4.5:1 on the page background, on
  // white cards and on the tinted fills.
  static const Color _lightMuted = Color(0xFF5A6270);
  static const Color _lightLine = Color(0xFFE2E5EB);
  static const Color _lightFill = Color(0xFFECEEF2);

  static const Color _darkBackground = Color(0xFF090B0E);
  static const Color _darkSurface = Color(0xFF11141A);
  static const Color _darkInk = Color(0xFFF3F5F8);
  static const Color _darkMuted = Color(0xFF949DAA);
  static const Color _darkLine = Color(0xFF232833);
  static const Color _darkFill = Color(0xFF1D222B);

  static ThemeData light() => _build(Brightness.light);

  static ThemeData dark() => _build(Brightness.dark);

  static ThemeData _build(Brightness brightness) {
    final isDark = brightness == Brightness.dark;
    final scheme = _scheme(brightness);
    final background = isDark ? _darkBackground : _lightBackground;
    final surface = isDark ? _darkSurface : _lightSurface;
    final line = isDark ? _darkLine : _lightLine;
    final fill = isDark ? _darkFill : _lightFill;
    final surfaceElevated = isDark ? const Color(0xFF181C24) : _lightSurface;
    final ink = isDark ? _darkInk : _lightInk;
    final muted = isDark ? _darkMuted : _lightMuted;
    final inverse = isDark ? _darkInk : _lightInk;
    final onInverse = isDark ? _darkBackground : _lightBackground;
    final textTheme = _textTheme(brightness);
    final cardShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(16),
      side: BorderSide(color: scheme.outlineVariant, width: 1),
    );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      extensions: [isDark ? OverloadTokens.dark : OverloadTokens.light],
      fontFamily: fontFamily,
      scaffoldBackgroundColor: background,
      canvasColor: background,
      cardColor: surface,
      dividerColor: line,
      visualDensity: VisualDensity.standard,
      splashFactory: InkRipple.splashFactory,
      textSelectionTheme: TextSelectionThemeData(
        selectionColor: scheme.primary.withValues(alpha: 0.30),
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
      iconTheme: IconThemeData(color: ink, size: 22),
      cardTheme: CardThemeData(
        elevation: 0,
        color: surface,
        surfaceTintColor: Colors.transparent,
        shadowColor: Colors.transparent,
        margin: EdgeInsets.zero,
        shape: cardShape,
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: background,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleSpacing: 20,
        systemOverlayStyle: isDark
            ? SystemUiOverlayStyle.light
            : SystemUiOverlayStyle.dark,
        titleTextStyle: _font(
          TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.2,
            color: ink,
          ),
        ),
        iconTheme: IconThemeData(color: ink, size: 22),
        actionsIconTheme: IconThemeData(color: ink, size: 22),
      ),
      navigationBarTheme: NavigationBarThemeData(
        height: 64,
        elevation: 0,
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
        // Green-tinted pill behind the selected destination; the shell clips
        // the bar into a floating rounded container.
        indicatorColor: scheme.primaryContainer,
        indicatorShape: const StadiumBorder(),
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return _font(
            TextStyle(
              fontSize: 12,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
              letterSpacing: 0,
              color: selected ? ink : muted,
            ),
          );
        }),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return IconThemeData(
            size: 24,
            color: selected ? scheme.onPrimaryContainer : muted,
          );
        }),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: fill,
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 15,
        ),
        hintStyle: _font(TextStyle(color: muted)),
        labelStyle: _font(TextStyle(color: muted, fontWeight: FontWeight.w500)),
        suffixStyle: _font(
          TextStyle(color: muted, fontWeight: FontWeight.w600),
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: line, width: 1),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: scheme.primary, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: scheme.error, width: 1.2),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: scheme.error, width: 1.5),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(48, 54),
          backgroundColor: scheme.primary,
          foregroundColor: scheme.onPrimary,
          disabledBackgroundColor: isDark
              ? const Color(0xFF1F2227)
              : const Color(0xFFE2E5EB),
          disabledForegroundColor: muted,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          textStyle: _font(
            const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w600,
              letterSpacing: -0.1,
            ),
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
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        extendedTextStyle: _font(
          const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(44, 48),
          foregroundColor: ink,
          side: BorderSide(color: scheme.outline, width: 1),
          backgroundColor: Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          textStyle: _font(
            const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: scheme.primary,
          minimumSize: const Size(44, 44),
          textStyle: _font(
            const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
          ),
        ),
      ),
      chipTheme: ChipThemeData(
        shape: const StadiumBorder(),
        side: BorderSide.none,
        backgroundColor: fill,
        selectedColor: scheme.primaryContainer,
        labelStyle: _font(
          TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: ink),
        ),
        secondaryLabelStyle: _font(
          TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: ink),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      ),
      dividerTheme: DividerThemeData(color: line, thickness: 1, space: 1),
      scrollbarTheme: ScrollbarThemeData(
        // Explicit thumb colour: the Android default derives from
        // highlightColor, which is a faint blue in this theme.
        thumbColor: WidgetStatePropertyAll(ink.withValues(alpha: 0.32)),
        thickness: const WidgetStatePropertyAll(4),
        radius: const Radius.circular(99),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: inverse,
        contentTextStyle: _font(
          TextStyle(color: onInverse, fontWeight: FontWeight.w600),
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      listTileTheme: ListTileThemeData(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        iconColor: muted,
        textColor: ink,
        titleTextStyle: _font(
          TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: ink),
        ),
        subtitleTextStyle: _font(
          TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: muted),
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: surfaceElevated,
        surfaceTintColor: Colors.transparent,
        modalBackgroundColor: surfaceElevated,
        modalBarrierColor: Colors.black.withValues(alpha: 0.45),
        showDragHandle: true,
        dragHandleColor: isDark
            ? const Color(0xFF313846)
            : const Color(0xFFCBD1DC),
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        titleTextStyle: _font(
          TextStyle(
            fontSize: 19,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.4,
            color: ink,
          ),
        ),
        contentTextStyle: _font(
          TextStyle(fontSize: 15, height: 1.45, color: muted),
        ),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: surface,
        surfaceTintColor: Colors.transparent,
        elevation: 6,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        textStyle: _font(
          TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: ink),
        ),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: scheme.primary,
        linearTrackColor: line,
        linearMinHeight: 6,
        borderRadius: BorderRadius.circular(99),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return scheme.onPrimary;
          }
          return isDark ? const Color(0xFF949DAA) : const Color(0xFFFFFFFF);
        }),
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return scheme.primary;
          }
          return isDark ? const Color(0xFF2A2E36) : const Color(0xFFD9DDE4);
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
          // Soft track with a raised white (or surface) segment for the
          // selection and no dividing borders.
          backgroundColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.selected)) {
              return surfaceElevated;
            }
            return fill;
          }),
          foregroundColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.selected)) {
              return ink;
            }
            return muted;
          }),
          side: const WidgetStatePropertyAll(BorderSide.none),
          shape: const WidgetStatePropertyAll(StadiumBorder()),
          textStyle: WidgetStatePropertyAll(
            _font(const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
          ),
        ),
      ),
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(
          color: inverse,
          borderRadius: BorderRadius.circular(10),
        ),
        textStyle: _font(
          TextStyle(
            color: onInverse,
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      splashColor: scheme.primary.withValues(alpha: 0.08),
      highlightColor: scheme.primary.withValues(alpha: 0.04),
    );
  }

  static TextStyle _font(TextStyle style) {
    return style.copyWith(fontFamily: fontFamily);
  }

  static ColorScheme _scheme(Brightness brightness) {
    if (brightness == Brightness.dark) {
      return const ColorScheme(
        brightness: Brightness.dark,
        primary: Color(0xFF34D399),
        onPrimary: Color(0xFF05291B),
        primaryContainer: Color(0xFF102B20),
        onPrimaryContainer: Color(0xFFA7F3D0),
        secondary: Color(0xFFF3F5F8),
        onSecondary: Color(0xFF090B0E),
        secondaryContainer: Color(0xFF1D222B),
        onSecondaryContainer: Color(0xFFF3F5F8),
        tertiary: Color(0xFF7CA4FF),
        onTertiary: Color(0xFF0A1D4A),
        tertiaryContainer: Color(0xFF172546),
        onTertiaryContainer: Color(0xFFC7D8FF),
        error: Color(0xFFFF6B61),
        onError: Color(0xFF3B0A07),
        errorContainer: Color(0xFF361515),
        onErrorContainer: Color(0xFFFFDAD5),
        surface: Color(0xFF11141A),
        onSurface: Color(0xFFF3F5F8),
        surfaceContainerLowest: Color(0xFF07080A),
        surfaceContainerLow: Color(0xFF0D1015),
        surfaceContainer: Color(0xFF1D222B),
        surfaceContainerHigh: Color(0xFF181C24),
        surfaceContainerHighest: Color(0xFF262C38),
        onSurfaceVariant: Color(0xFF949DAA),
        outline: Color(0xFF313846),
        outlineVariant: Color(0xFF232833),
        shadow: Color(0xFF000000),
        scrim: Color(0xFF000000),
        inverseSurface: Color(0xFFF3F5F8),
        onInverseSurface: Color(0xFF0D1015),
        inversePrimary: Color(0xFF0B7F48),
        surfaceTint: Colors.transparent,
      );
    }
    return const ColorScheme(
      brightness: Brightness.light,
      primary: Color(0xFF0B7F48),
      onPrimary: Color(0xFFFFFFFF),
      primaryContainer: Color(0xFFE3F6EC),
      onPrimaryContainer: Color(0xFF064E2B),
      secondary: Color(0xFF0D1015),
      onSecondary: Color(0xFFFFFFFF),
      secondaryContainer: Color(0xFFECEEF2),
      onSecondaryContainer: Color(0xFF0D1015),
      tertiary: Color(0xFF2456D6),
      onTertiary: Color(0xFFFFFFFF),
      tertiaryContainer: Color(0xFFE8EEFF),
      onTertiaryContainer: Color(0xFF17368A),
      error: Color(0xFFD92D20),
      onError: Color(0xFFFFFFFF),
      errorContainer: Color(0xFFFEE4E2),
      onErrorContainer: Color(0xFF7A1410),
      surface: Color(0xFFFFFFFF),
      onSurface: Color(0xFF0D1015),
      surfaceContainerLowest: Color(0xFFFFFFFF),
      surfaceContainerLow: Color(0xFFF7F8FA),
      surfaceContainer: Color(0xFFECEEF2),
      surfaceContainerHigh: Color(0xFFDFE3EA),
      surfaceContainerHighest: Color(0xFFD5DAE3),
      onSurfaceVariant: Color(0xFF5A6270),
      outline: Color(0xFFCBD1DC),
      outlineVariant: Color(0xFFE2E5EB),
      shadow: Color(0xFF000000),
      scrim: Color(0xFF000000),
      inverseSurface: Color(0xFF0D1015),
      onInverseSurface: Color(0xFFF5F6F8),
      inversePrimary: Color(0xFF34D399),
      surfaceTint: Colors.transparent,
    );
  }

  static TextTheme _textTheme(Brightness brightness) {
    final base = Typography.material2021().white;
    final ink = brightness == Brightness.dark ? _darkInk : _lightInk;
    final muted = brightness == Brightness.dark ? _darkMuted : _lightMuted;
    TextStyle style(
      double size,
      FontWeight weight, {
      double height = 1.2,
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

    return base.copyWith(
      displayLarge: style(
        38,
        FontWeight.w700,
        height: 1.05,
        letterSpacing: -0.8,
      ),
      displayMedium: style(
        30,
        FontWeight.w700,
        height: 1.1,
        letterSpacing: -0.6,
      ),
      displaySmall: style(
        26,
        FontWeight.w700,
        height: 1.15,
        letterSpacing: -0.5,
      ),
      headlineLarge: style(
        26,
        FontWeight.w700,
        height: 1.15,
        letterSpacing: -0.6,
      ),
      headlineMedium: style(
        20,
        FontWeight.w700,
        height: 1.2,
        letterSpacing: -0.3,
      ),
      headlineSmall: style(
        18,
        FontWeight.w700,
        height: 1.22,
        letterSpacing: -0.3,
      ),
      titleLarge: style(18, FontWeight.w700, height: 1.25, letterSpacing: -0.2),
      titleMedium: style(16, FontWeight.w600, height: 1.3, letterSpacing: -0.1),
      titleSmall: style(14, FontWeight.w600, height: 1.35),
      bodyLarge: style(15, FontWeight.w500, height: 1.4),
      bodyMedium: style(14, FontWeight.w400, height: 1.5),
      bodySmall: style(12.5, FontWeight.w500, height: 1.4, color: muted),
      labelLarge: style(14, FontWeight.w600, height: 1.2),
      labelMedium: style(12, FontWeight.w600, height: 1.2, letterSpacing: 0.1),
      labelSmall: style(
        11,
        FontWeight.w600,
        height: 1.15,
        letterSpacing: 0.4,
        color: muted,
      ),
    );
  }
}

/// Non-Material design tokens: elevated surfaces, fills, strong lines,
/// warning colours, and the RIR 0–6 semantic scale.
class OverloadTokens extends ThemeExtension<OverloadTokens> {
  const OverloadTokens({
    required this.surfaceElevated,
    required this.fill,
    required this.lineStrong,
    required this.warning,
    required this.warningContainer,
    required this.rirColors,
  });

  final Color surfaceElevated;
  final Color fill;
  final Color lineStrong;
  final Color warning;
  final Color warningContainer;
  final List<Color> rirColors;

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
    fill: Color(0xFFECEEF2),
    lineStrong: Color(0xFFCBD1DC),
    warning: Color(0xFFD97706),
    warningContainer: Color(0xFFFEF3C7),
    rirColors: _rirScale,
  );

  static const OverloadTokens dark = OverloadTokens(
    surfaceElevated: Color(0xFF181C24),
    fill: Color(0xFF1D222B),
    lineStrong: Color(0xFF313846),
    warning: Color(0xFFFBBF24),
    warningContainer: Color(0xFF2E230B),
    rirColors: _rirScale,
  );

  @override
  OverloadTokens copyWith({
    Color? surfaceElevated,
    Color? fill,
    Color? lineStrong,
    Color? warning,
    Color? warningContainer,
    List<Color>? rirColors,
  }) {
    return OverloadTokens(
      surfaceElevated: surfaceElevated ?? this.surfaceElevated,
      fill: fill ?? this.fill,
      lineStrong: lineStrong ?? this.lineStrong,
      warning: warning ?? this.warning,
      warningContainer: warningContainer ?? this.warningContainer,
      rirColors: rirColors ?? this.rirColors,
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
    );
  }
}
