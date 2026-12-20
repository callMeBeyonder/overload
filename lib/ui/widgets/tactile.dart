import 'package:flutter/material.dart';

import '../../core/haptics.dart';
import '../../core/theme.dart';
import 'plate_breakdown.dart';

/// Shared "Tactile Iron" hardware primitives ported from the HTML concept:
/// mono micro-labels, glowing LEDs, raised keycaps, the orange engage
/// button, inset wells and panels, and week LEDs. Screens compose these so
/// every surface speaks the same hardware language.

OverloadTokens _tokens(ThemeData theme) =>
    theme.extension<OverloadTokens>() ?? OverloadTokens.dark;

ColorScheme _scheme(ThemeData theme) => theme.colorScheme;

/// Panel decoration: raised charcoal surface, 1px border, radius 12, with a
/// faint top highlight so the panel reads as a machined plate.
BoxDecoration tactilePanelDecoration(
  ThemeData theme, {
  Color? color,
  double radius = 12,
}) {
  final scheme = _scheme(theme);
  final isDark = theme.brightness == Brightness.dark;
  return BoxDecoration(
    color: color ?? scheme.surface,
    border: Border.all(color: scheme.outlineVariant, width: 1),
    borderRadius: BorderRadius.circular(radius),
    boxShadow: isDark
        ? [
            BoxShadow(
              color: Colors.white.withValues(alpha: 0.04),
              blurRadius: 0,
              offset: const Offset(0, 1),
            ),
          ]
        : null,
  );
}

/// Inset well decoration: near-black recessed surface used for telemetry
/// cells, the block strip, target decks and inputs.
BoxDecoration tactileWellDecoration(
  ThemeData theme, {
  Color? color,
  double radius = 10,
}) {
  final scheme = _scheme(theme);
  return BoxDecoration(
    color: color ?? _tokens(theme).well,
    border: Border.all(color: scheme.outlineVariant, width: 1),
    borderRadius: BorderRadius.circular(radius),
  );
}

/// The mono uppercase micro-label (`.micro` in the concept).
class MicroLabel extends StatelessWidget {
  const MicroLabel(this.text, {super.key, this.color, this.textAlign});

  final String text;
  final Color? color;
  final TextAlign? textAlign;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Text(
      text.toUpperCase(),
      textAlign: textAlign,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: theme.textTheme.labelSmall?.copyWith(color: color),
    );
  }
}

/// Small glowing status LED (`.led`).
class LedDot extends StatelessWidget {
  const LedDot({super.key, this.color, this.dim = false, this.size = 7});

  final Color? color;
  final bool dim;
  final double size;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final effective = dim ? _tokens(theme).ledOff : (color ?? scheme.secondary);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: effective,
        shape: BoxShape.circle,
        boxShadow: dim
            ? null
            : [BoxShadow(color: effective, blurRadius: 8, spreadRadius: 0)],
      ),
    );
  }
}

enum KeycapVariant { normal, orange, mint }

/// Raised hardware keycap button (`.keycap`): keycap fill, 1px border with a
/// 2px bottom edge so it sits proud of the chassis, mono label.
class KeycapButton extends StatefulWidget {
  const KeycapButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.variant = KeycapVariant.normal,
    this.icon,
    this.semanticLabel,
  });

  final String label;
  final VoidCallback? onPressed;
  final KeycapVariant variant;
  final IconData? icon;
  final String? semanticLabel;

  @override
  State<KeycapButton> createState() => _KeycapButtonState();
}

class _KeycapButtonState extends State<KeycapButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = _scheme(theme);
    final tokens = _tokens(theme);
    final label = widget.label;
    final onPressed = widget.onPressed;
    final variant = widget.variant;
    final icon = widget.icon;
    final semanticLabel = widget.semanticLabel;
    final enabled = onPressed != null;
    final reduceMotion =
        MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    final pressed = _pressed && enabled && !reduceMotion;
    final duration = reduceMotion ? Duration.zero : AppMotion.fast;

    // Rounded corners require uniform border colours, so the proud 2px
    // bottom edge keeps the border colour and only gains width.
    final (Color fill, Color border, Color foreground) = switch (variant) {
      KeycapVariant.orange => (
        scheme.primary,
        tokens.primaryEdge,
        scheme.onPrimary,
      ),
      KeycapVariant.mint => (
        tokens.mintDim,
        scheme.secondary.withValues(alpha: 0.5),
        scheme.secondary,
      ),
      KeycapVariant.normal => (
        tokens.keycap,
        tokens.keycapBorder,
        scheme.onSurface,
      ),
    };

    return Semantics(
      button: true,
      enabled: enabled,
      label: semanticLabel ?? label,
      excludeSemantics: true,
      child: Tooltip(
        message: semanticLabel ?? label,
        child: Opacity(
          opacity: enabled ? 1 : 0.45,
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(8),
              onHighlightChanged: enabled
                  ? (value) {
                      if (_pressed != value) {
                        setState(() => _pressed = value);
                      }
                    }
                  : null,
              onTap: enabled
                  ? () {
                      Haptics.tap();
                      onPressed();
                    }
                  : null,
              child: AnimatedScale(
                scale: pressed ? 0.97 : 1,
                duration: duration,
                curve: AppMotion.standard,
                child: AnimatedContainer(
                  duration: duration,
                  curve: AppMotion.standard,
                  transform: Matrix4.translationValues(0, pressed ? 1.5 : 0, 0),
                  constraints: BoxConstraints(
                    minHeight: 44,
                    minWidth: label.isEmpty ? 44 : 0,
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: fill,
                    borderRadius: BorderRadius.circular(8),
                    border: Border(
                      left: BorderSide(color: border, width: 1),
                      right: BorderSide(color: border, width: 1),
                      top: BorderSide(color: border, width: 1),
                      bottom: BorderSide(color: border, width: pressed ? 1 : 2),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (icon != null) ...[
                        Icon(icon, size: 15, color: foreground),
                        if (label.isNotEmpty) const SizedBox(width: 6),
                      ],
                      if (label.isNotEmpty)
                        Flexible(
                          child: Text(
                            label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            softWrap: false,
                            style: TextStyle(
                              fontFamily: AppTheme.monoFontFamily,
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.5,
                              color: foreground,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The big orange primary action (`.engage-btn`): full-width, 48px tall,
/// darker 3px bottom edge like a chunky machine button.
class EngageButton extends StatefulWidget {
  const EngageButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.busy = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool busy;

  @override
  State<EngageButton> createState() => _EngageButtonState();
}

class _EngageButtonState extends State<EngageButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = _scheme(theme);
    final tokens = _tokens(theme);
    final label = widget.label;
    final onPressed = widget.onPressed;
    final icon = widget.icon;
    final busy = widget.busy;
    final enabled = onPressed != null && !busy;
    final reduceMotion =
        MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    final pressed = _pressed && enabled && !reduceMotion;
    final duration = reduceMotion ? Duration.zero : AppMotion.fast;
    return Semantics(
      button: true,
      enabled: enabled,
      label: label,
      excludeSemantics: true,
      child: Opacity(
        opacity: enabled ? 1 : 0.55,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(10),
            onHighlightChanged: enabled
                ? (value) {
                    if (_pressed != value) {
                      setState(() => _pressed = value);
                    }
                  }
                : null,
            onTap: enabled
                ? () {
                    Haptics.medium();
                    onPressed();
                  }
                : null,
            child: AnimatedScale(
              scale: pressed ? 0.985 : 1,
              duration: duration,
              curve: AppMotion.standard,
              child: AnimatedContainer(
                duration: duration,
                curve: AppMotion.standard,
                transform: Matrix4.translationValues(0, pressed ? 2 : 0, 0),
                width: double.infinity,
                height: 50,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: scheme.primary,
                  borderRadius: BorderRadius.circular(10),
                  border: Border(
                    left: BorderSide(color: tokens.primaryEdgeDeep, width: 1),
                    right: BorderSide(color: tokens.primaryEdgeDeep, width: 1),
                    top: BorderSide(color: tokens.primaryEdgeDeep, width: 1),
                    bottom: BorderSide(
                      color: tokens.primaryEdgeDeep,
                      width: pressed ? 1 : 3,
                    ),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (busy)
                      SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.4,
                          color: scheme.onPrimary,
                        ),
                      )
                    else if (icon != null)
                      Icon(icon, size: 18, color: scheme.onPrimary),
                    if (busy || icon != null) const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        softWrap: false,
                        style: TextStyle(
                          fontFamily: AppTheme.monoFontFamily,
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.6,
                          color: scheme.onPrimary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Raised panel surface (`.panel`).
class TactilePanel extends StatelessWidget {
  const TactilePanel({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(14),
    this.margin,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry? margin;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: margin,
      padding: padding,
      decoration: tactilePanelDecoration(Theme.of(context)),
      child: child,
    );
  }
}

/// Recessed well surface (`.well`).
class TactileWell extends StatelessWidget {
  const TactileWell({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(10),
    this.margin,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry? margin;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: margin,
      padding: padding,
      decoration: tactileWellDecoration(Theme.of(context), radius: 8),
      child: child,
    );
  }
}

/// In-body screen header (`.hdr-row`): mono kicker over a Space Grotesk
/// headline, with an optional trailing keycap action.
class ScreenHeader extends StatelessWidget {
  const ScreenHeader({
    super.key,
    required this.kicker,
    required this.title,
    this.action,
  });

  final String kicker;
  final String title;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              MicroLabel(kicker),
              const SizedBox(height: 4),
              Text(
                title,
                style: theme.textTheme.displaySmall?.copyWith(fontSize: 26),
              ),
            ],
          ),
        ),
        if (action != null) ...[const SizedBox(width: 10), action!],
      ],
    );
  }
}

/// Segmented well control (`.seg`): an inset well with keycap segments.
class TactileSegmented extends StatelessWidget {
  const TactileSegmented({
    super.key,
    required this.labels,
    required this.selectedIndex,
    required this.onChanged,
  });

  final List<String> labels;
  final int selectedIndex;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = _scheme(theme);
    final tokens = _tokens(theme);
    // Built on SegmentedButton so selection semantics (and widget tests
    // that look for it) keep working, dressed as the concept's `.seg`.
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: tactileWellDecoration(theme, radius: 8),
      child: SizedBox(
        width: double.infinity,
        child: SegmentedButton<String>(
          showSelectedIcon: false,
          style: ButtonStyle(
            minimumSize: const WidgetStatePropertyAll(Size.fromHeight(40)),
            backgroundColor: WidgetStateProperty.resolveWith((states) {
              return states.contains(WidgetState.selected)
                  ? tokens.keycap
                  : Colors.transparent;
            }),
            foregroundColor: WidgetStateProperty.resolveWith((states) {
              return states.contains(WidgetState.selected)
                  ? scheme.onSurface
                  : scheme.onSurfaceVariant;
            }),
            side: WidgetStateProperty.resolveWith((states) {
              return states.contains(WidgetState.selected)
                  ? BorderSide(color: tokens.keycapBorder)
                  : BorderSide.none;
            }),
            shape: const WidgetStatePropertyAll(
              RoundedRectangleBorder(
                borderRadius: BorderRadius.all(Radius.circular(6)),
              ),
            ),
            padding: const WidgetStatePropertyAll(
              EdgeInsets.symmetric(horizontal: 6),
            ),
          ),
          segments: [
            for (var i = 0; i < labels.length; i++)
              ButtonSegment<String>(
                value: '$i',
                label: Text(
                  labels[i],
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  softWrap: false,
                ),
              ),
          ],
          selected: {'$selectedIndex'},
          onSelectionChanged: (selection) {
            Haptics.tap();
            onChanged(int.parse(selection.first));
          },
        ),
      ),
    );
  }
}

/// Week progress LEDs (`.week-leds`): completed weeks glow orange, the
/// deload week is a dimmed amber segment.
class WeekLeds extends StatelessWidget {
  const WeekLeds({
    super.key,
    required this.lengthWeeks,
    required this.week,
    this.deloadWeek,
  });

  final int lengthWeeks;
  final int week;
  final int? deloadWeek;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = _scheme(theme);
    final tokens = _tokens(theme);
    return Semantics(
      label: 'Week $week of $lengthWeeks',
      excludeSemantics: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 1; i <= lengthWeeks; i++) ...[
            if (i > 1) const SizedBox(width: 4),
            Container(
              width: 16,
              height: 6,
              decoration: BoxDecoration(
                color: i == deloadWeek
                    ? tokens.warning.withValues(alpha: 0.55)
                    : i < week
                    ? scheme.primary
                    : i == week
                    ? scheme.primary
                    : tokens.fill,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Tiny plate rectangles (`.plate-dots`) previewing a per-side breakdown.
class PlateDots extends StatelessWidget {
  const PlateDots({super.key, required this.plates});

  /// Per-side plate denominations, largest first.
  final List<double> plates;

  @override
  Widget build(BuildContext context) {
    if (plates.isEmpty) return const SizedBox.shrink();
    return Semantics(
      label:
          'Plates ${plates.map((p) => p.toString()).join(' plus ')} per side',
      excludeSemantics: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < plates.length; i++) ...[
            if (i > 0) const SizedBox(width: 2),
            Container(
              width: 5,
              height: 10,
              decoration: BoxDecoration(
                color: plateColorsFor(plates[i]).$1,
                borderRadius: BorderRadius.circular(1),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Gives any tappable child the same press physics as the keycap buttons:
/// a quick scale-down while a pointer is held on it. It listens to raw
/// pointer events, so it never competes with the child's gesture arena
/// (InkWell, buttons, chips all keep working). Reduced motion disables it.
class PressableScale extends StatefulWidget {
  const PressableScale({super.key, required this.child, this.scale = 0.96});

  final Widget child;
  final double scale;

  @override
  State<PressableScale> createState() => _PressableScaleState();
}

class _PressableScaleState extends State<PressableScale> {
  bool _pressed = false;

  void _setPressed(bool value) {
    if (_pressed == value) return;
    setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    return Listener(
      onPointerDown: (_) => _setPressed(true),
      onPointerUp: (_) => _setPressed(false),
      onPointerCancel: (_) => _setPressed(false),
      child: AnimatedScale(
        scale: _pressed && !reduceMotion ? widget.scale : 1,
        duration: reduceMotion ? Duration.zero : AppMotion.fast,
        curve: AppMotion.standard,
        child: widget.child,
      ),
    );
  }
}
