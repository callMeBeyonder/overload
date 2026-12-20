import 'package:flutter/material.dart';
import '../../core/phosphor_icons.dart';

import '../../core/format.dart';
import '../../core/haptics.dart';
import '../../core/theme.dart';
import '../../domain/models.dart';
import 'tactile.dart';

/// MacroFactor-inspired effort language: red near failure, amber in the
/// middle, green when plenty of reps are left, blue at the easiest end.
Color rirColor(int rir) {
  switch (rir.clamp(0, 6)) {
    case 0:
      return const Color(0xFFEF4444);
    case 1:
      return const Color(0xFFF97316);
    case 2:
      return const Color(0xFFF59E0B);
    case 3:
      return const Color(0xFFFACC15);
    case 4:
      return const Color(0xFF22C55E);
    case 5:
      return const Color(0xFF16A34A);
    default:
      return const Color(0xFF3B82F6);
  }
}

Color rirForeground(int rir) {
  final color = rirColor(rir);
  return ThemeData.estimateBrightnessForColor(color) == Brightness.dark
      ? const Color(0xFFFFFFFF)
      : const Color(0xFF1C1917);
}

/// Tactile Iron panel used by the workout and explanation surfaces.
///
/// Raised charcoal surface, crisp 1px outlineVariant border and radius 12 —
/// the `.panel` depth treatment of the concept.
BoxDecoration calmCardDecoration(
  ThemeData theme, {
  Color? color,
  double radius = 12,
}) {
  final scheme = theme.colorScheme;
  return BoxDecoration(
    color: color ?? scheme.surface,
    border: Border.all(color: scheme.outlineVariant, width: 1),
    borderRadius: BorderRadius.circular(radius),
    boxShadow: theme.brightness == Brightness.dark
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

Color adjustmentAmber(ThemeData theme) {
  return theme.brightness == Brightness.dark
      ? const Color(0xFFFBBF24)
      : const Color(0xFFB45309);
}

String equipmentNote(EquipmentType equipment) {
  switch (equipment) {
    case EquipmentType.barbell:
      return 'Barbell weight counts plates only. The bar is ignored.';
    case EquipmentType.dumbbell:
      return 'Dumbbell weight is per hand.';
    case EquipmentType.machine:
      return 'Machine weight is the load shown on the stack.';
    case EquipmentType.cable:
      return 'Cable weight is the load shown on the stack.';
    case EquipmentType.bodyweight:
      return 'Bodyweight — added load uses 2.5 kg steps; pure bodyweight progresses reps and effort.';
  }
}

String weightCaption(EquipmentType equipment) {
  switch (equipment) {
    case EquipmentType.barbell:
      return 'plates only';
    case EquipmentType.dumbbell:
      return 'per hand';
    case EquipmentType.machine:
    case EquipmentType.cable:
      return 'stack';
    case EquipmentType.bodyweight:
      return 'added weight';
  }
}

String weightUnit(EquipmentType equipment) {
  switch (equipment) {
    case EquipmentType.barbell:
      return 'kg';
    case EquipmentType.dumbbell:
      return 'kg/hand';
    case EquipmentType.machine:
    case EquipmentType.cable:
      return 'kg';
    case EquipmentType.bodyweight:
      return 'kg added';
  }
}

/// "30 kg × 10 @ 2 RIR", "BW × 8 @ 3 RIR", etc.
String loadSummaryFor(
  EquipmentType equipment,
  double? weight,
  int reps,
  int rir,
) {
  final load = switch (equipment) {
    EquipmentType.barbell =>
      weight == null
          ? 'Set weight'
          : weight <= 0
          ? 'Empty bar'
          : '${formatWeight(weight)} kg',
    EquipmentType.dumbbell =>
      weight == null
          ? 'Set weight'
          : weight <= 0
          ? 'BW'
          : '${formatWeight(weight)} kg/hand',
    EquipmentType.machine || EquipmentType.cable =>
      weight == null ? 'Set weight' : '${formatWeight(weight)} kg',
    EquipmentType.bodyweight =>
      (weight ?? 0) <= 0 ? 'BW' : '+${formatWeight(weight)} kg',
  };
  return '$load × $reps @ $rir RIR';
}

class RirDot extends StatelessWidget {
  const RirDot({super.key, required this.rir, this.size = 28});

  final int rir;
  final double size;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final tokens = theme.extension<OverloadTokens>();
    final clamped = rir.clamp(0, 6);
    final color = tokens?.rirColors[clamped] ?? rirColor(rir);
    final alpha = theme.brightness == Brightness.dark ? 0.22 : 0.16;
    return Semantics(
      label: 'RIR $rir',
      excludeSemantics: true,
      child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: color.withValues(alpha: alpha),
          borderRadius: BorderRadius.circular(6),
          border: Border.all(
            color: color.withValues(alpha: 0.55),
            width: size < 20 ? 1 : 1.5,
          ),
        ),
        child: Text(
          '$rir',
          style: theme.textTheme.labelLarge?.copyWith(
            color: scheme.onSurface,
            fontSize: size * 0.4 < 9 ? 9 : size * 0.4,
            fontWeight: FontWeight.w700,
            height: 1,
          ),
        ),
      ),
    );
  }
}

/// A labelled effort badge. Unlike [RirDot] this spells out "RIR", so it can
/// sit next to a load without being read as part of the weight.
class RirBadge extends StatelessWidget {
  const RirBadge({super.key, required this.rir, this.compact = false});

  final int rir;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final tokens = theme.extension<OverloadTokens>();
    final clamped = rir.clamp(0, 6);
    final color = tokens?.rirColors[clamped] ?? rirColor(rir);
    final alpha = theme.brightness == Brightness.dark ? 0.22 : 0.14;
    return Semantics(
      label: 'RIR $rir, $rir ${rir == 1 ? 'rep' : 'reps'} in reserve',
      excludeSemantics: true,
      child: Container(
        padding: EdgeInsets.symmetric(
          horizontal: compact ? 6 : 9,
          vertical: compact ? 2 : 5,
        ),
        decoration: BoxDecoration(
          color: color.withValues(alpha: alpha),
          border: Border.all(color: color.withValues(alpha: 0.6), width: 1),
          borderRadius: BorderRadius.circular(4),
        ),
        child: Text(
          'RIR $rir',
          style: TextStyle(
            fontFamily: AppTheme.monoFontFamily,
            color: scheme.onSurface,
            fontSize: compact ? 10.5 : 12,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.2,
            height: 1.15,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ),
    );
  }
}

class RirSelector extends StatelessWidget {
  const RirSelector({
    super.key,
    required this.selected,
    required this.onChanged,
    this.compact = false,
    this.targetRir,
  });

  final int selected;
  final ValueChanged<int> onChanged;
  final bool compact;

  /// The prescribed effort, marked with a small indicator on its cell.
  final int? targetRir;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final tokens = theme.extension<OverloadTokens>();
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final radius = BorderRadius.circular(6);
    final neutralFill = tokens?.well ?? scheme.surfaceContainerLowest;

    Widget cell(int rir) {
      final semantic = tokens?.rirColors[rir.clamp(0, 6)] ?? rirColor(rir);
      final isSelected = rir == selected;
      final isTarget = targetRir != null && rir == targetRir;
      // Heatbar key: solid effort colour when selected (`.rir-key.sel`),
      // recessed well otherwise; the target key carries a mint dot.
      final foreground = isSelected
          ? (ThemeData.estimateBrightnessForColor(semantic) == Brightness.dark
                ? const Color(0xFFFFFFFF)
                : const Color(0xFF14100B))
          : scheme.onSurfaceVariant;
      return Semantics(
        button: true,
        selected: isSelected,
        label: '$rir reps in reserve',
        child: Material(
          color: Colors.transparent,
          borderRadius: radius,
          child: InkWell(
            borderRadius: radius,
            onTap: () {
              Haptics.tap();
              onChanged(rir);
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2),
              child: PressableScale(
                child: AnimatedContainer(
                  duration: reduceMotion ? Duration.zero : AppMotion.fast,
                  curve: AppMotion.standard,
                  height: compact ? 44 : 48,
                  decoration: BoxDecoration(
                    color: isSelected ? semantic : neutralFill,
                    border: Border.all(
                      color: isSelected
                          ? scheme.onSurface
                          : scheme.outlineVariant,
                      width: 1,
                    ),
                    borderRadius: radius,
                  ),
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      Text(
                        '$rir',
                        style: TextStyle(
                          fontFamily: AppTheme.monoFontFamily,
                          fontWeight: FontWeight.w800,
                          fontSize: compact ? 13 : 14,
                          color: foreground,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                      if (isTarget)
                        Positioned(
                          bottom: 4,
                          left: 0,
                          right: 0,
                          child: Center(
                            child: Container(
                              width: 5,
                              height: 5,
                              decoration: BoxDecoration(
                                color: scheme.secondary,
                                shape: BoxShape.circle,
                              ),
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

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth >= 308) {
          return Row(
            children: [
              for (var rir = 0; rir <= 6; rir++) Expanded(child: cell(rir)),
            ],
          );
        }
        return Column(
          children: [
            Row(
              children: [
                for (var rir = 0; rir <= 3; rir++) Expanded(child: cell(rir)),
              ],
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                for (var rir = 4; rir <= 6; rir++) Expanded(child: cell(rir)),
                const Expanded(child: SizedBox.shrink()),
              ],
            ),
          ],
        );
      },
    );
  }
}

class StepButton extends StatelessWidget {
  const StepButton({
    super.key,
    required this.icon,
    required this.onPressed,
    this.tooltip,
  });

  final IconData icon;
  final VoidCallback? onPressed;
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final tokens = theme.extension<OverloadTokens>();
    final enabled = onPressed != null;
    // Pad key (`.pad-btn`): a rectangular keycap with a 2px bottom edge.
    final button = Opacity(
      opacity: enabled ? 1 : 0.45,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: enabled
              ? () {
                  Haptics.tap();
                  onPressed!();
                }
              : null,
          child: Container(
            width: 48,
            height: 48,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: tokens?.keycap ?? scheme.surfaceContainer,
              borderRadius: BorderRadius.circular(8),
              border: Border(
                left: BorderSide(
                  color: tokens?.keycapBorder ?? scheme.outlineVariant,
                ),
                right: BorderSide(
                  color: tokens?.keycapBorder ?? scheme.outlineVariant,
                ),
                top: BorderSide(
                  color: tokens?.keycapBorder ?? scheme.outlineVariant,
                ),
                bottom: BorderSide(
                  color: tokens?.keycapBorder ?? scheme.outlineVariant,
                  width: 2,
                ),
              ),
            ),
            child: Icon(icon, size: 20, color: scheme.onSurface),
          ),
        ),
      ),
    );
    return Semantics(
      button: true,
      enabled: enabled,
      label: tooltip,
      excludeSemantics: true,
      child: tooltip == null
          ? button
          : Tooltip(message: tooltip!, child: button),
    );
  }
}

class StepperRow extends StatelessWidget {
  const StepperRow({
    super.key,
    required this.label,
    required this.caption,
    required this.value,
    required this.onStepDown,
    required this.onStepUp,
    this.unit,
    this.canStepDown = true,
    this.canStepUp = true,
  });

  final String label;
  final String caption;
  final String value;
  final String? unit;
  final VoidCallback onStepDown;
  final VoidCallback onStepUp;
  final bool canStepDown;
  final bool canStepUp;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 11),
      child: Row(
        children: [
          SizedBox(
            width: 74,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: theme.textTheme.labelSmall?.copyWith(
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.3,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  caption,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                    fontSize: 10,
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                StepButton(
                  icon: PhosphorIconsRegular.minus,
                  tooltip: 'Decrease $label',
                  onPressed: canStepDown ? onStepDown : null,
                ),
                SizedBox(
                  width: 104,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(
                            text: value,
                            style: theme.textTheme.headlineSmall?.copyWith(
                              fontSize: 26,
                              fontWeight: FontWeight.w700,
                              letterSpacing: -0.8,
                            ),
                          ),
                          if (unit != null)
                            TextSpan(
                              text: ' $unit',
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: scheme.onSurfaceVariant,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
                StepButton(
                  icon: PhosphorIconsRegular.plus,
                  tooltip: 'Increase $label',
                  onPressed: canStepUp ? onStepUp : null,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
