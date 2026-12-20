import 'package:flutter/material.dart';
import '../../core/phosphor_icons.dart';

import '../../core/format.dart';
import '../../core/theme.dart';
import '../../domain/autoprogression.dart';
import '../../domain/models.dart';
import 'common.dart';
import 'exercise_animation.dart';
import 'focus_controls.dart';
import 'tactile.dart';

class FocusProgressRow extends StatelessWidget {
  const FocusProgressRow({
    super.key,
    required this.done,
    required this.total,
    this.elapsed,
  });

  final int done;
  final int total;
  final Duration? elapsed;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final ratio = total == 0 ? 0.0 : (done / total).clamp(0.0, 1.0);
    Widget bar() => ClipRRect(
      borderRadius: BorderRadius.circular(2),
      child: LinearProgressIndicator(
        value: ratio,
        minHeight: 3,
        backgroundColor: scheme.surfaceContainerHighest,
        color: scheme.secondary,
      ),
    );
    Widget animatedBar() => reduceMotion
        ? bar()
        : TweenAnimationBuilder<double>(
            tween: Tween<double>(end: ratio),
            duration: const Duration(milliseconds: 350),
            curve: Curves.easeOutCubic,
            builder: (context, value, _) => ClipRRect(
              borderRadius: BorderRadius.circular(2),
              child: LinearProgressIndicator(
                value: value,
                minHeight: 3,
                backgroundColor: scheme.surfaceContainerHighest,
                color: scheme.secondary,
              ),
            ),
          );
    if (elapsed != null) {
      return Column(
        children: [
          Row(
            children: [
              Icon(
                PhosphorIconsRegular.timer,
                size: 15,
                color: scheme.onSurfaceVariant,
              ),
              const SizedBox(width: 5),
              Text(
                formatClock(elapsed!),
                style: TextStyle(
                  fontFamily: AppTheme.monoFontFamily,
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.3,
                  color: scheme.onSurface,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              const Spacer(),
              Text(
                '$done/$total sets',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          animatedBar(),
        ],
      );
    }
    return Row(
      children: [
        Text(
          'SESSION',
          style: theme.textTheme.labelSmall?.copyWith(
            color: scheme.onSurfaceVariant,
            fontWeight: FontWeight.w800,
            letterSpacing: 1.1,
          ),
        ),
        const SizedBox(width: 9),
        Expanded(child: animatedBar()),
        const SizedBox(width: 9),
        Text(
          '$done/$total',
          style: theme.textTheme.labelSmall?.copyWith(
            fontWeight: FontWeight.w800,
            letterSpacing: 0,
          ),
        ),
      ],
    );
  }
}

class FocusHero extends StatelessWidget {
  const FocusHero({
    super.key,
    required this.equipment,
    required this.weight,
    required this.reps,
    required this.rir,
    required this.atMaxLoad,
    required this.onWhy,
    required this.onEditTarget,
    this.lastTimeLabel,
    this.deltaLabel,
    this.plateCue,
    this.hasWarnings = false,
    this.isPr = false,
  });

  final EquipmentType equipment;
  final double? weight;
  final int reps;
  final int rir;
  final bool atMaxLoad;
  final VoidCallback onWhy;
  final VoidCallback onEditTarget;
  final String? lastTimeLabel;
  final String? deltaLabel;
  final String? plateCue;
  final bool hasWarnings;
  final bool isPr;

  String get _weightText {
    if (equipment == EquipmentType.bodyweight) {
      final added = weight ?? 0;
      return added <= 0 ? 'BW' : '+${formatWeight(added)}';
    }
    return weight == null ? '—' : formatWeight(weight);
  }

  String get _unit {
    if (equipment == EquipmentType.bodyweight) {
      final added = weight ?? 0;
      return added <= 0 ? '' : 'kg added';
    }
    if (equipment == EquipmentType.dumbbell) return 'kg/hand';
    return 'kg';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final hasWeight = equipment == EquipmentType.bodyweight || weight != null;

    // Target deck (`.target-deck`): recessed well, mint auto-target kicker.
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 11, 14, 6),
      decoration: tactileWellDecoration(theme),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                'AUTO TARGET',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: scheme.secondary,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.9,
                ),
              ),
              const Spacer(),
              if (hasWarnings)
                InfoPill(
                  label: 'Check target',
                  icon: PhosphorIconsFill.sparkle,
                  color: adjustmentAmber(theme),
                ),
            ],
          ),
          const SizedBox(height: 5),
          if (!hasWeight) ...[
            Text(
              'Set starting weight',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.titleMedium,
            ),
            const SizedBox(height: 3),
            Text(
              'Enter it once. Overload remembers it and builds every later '
              'target from it.',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
                height: 1.4,
              ),
            ),
          ] else
            AnimatedSwitcher(
              duration: reduceMotion ? Duration.zero : AppMotion.base,
              switchInCurve: AppMotion.standard,
              switchOutCurve: AppMotion.exit,
              transitionBuilder: (child, animation) {
                return FadeTransition(opacity: animation, child: child);
              },
              child: FittedBox(
                key: ValueKey('$weight-$reps-$rir'),
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Text(
                      _unit.isEmpty
                          ? '$_weightText × $reps'
                          : '$_weightText $_unit × $reps',
                      style: TextStyle(
                        fontFamily: AppTheme.monoFontFamily,
                        fontSize: 21,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.4,
                        color: scheme.onSurface,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                    const SizedBox(width: 8),
                    RirBadge(rir: rir),
                    if (isPr) ...[
                      const SizedBox(width: 6),
                      Semantics(
                        label: 'Personal record',
                        excludeSemantics: true,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: scheme.primaryContainer,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                PhosphorIconsRegular.trophy,
                                size: 11,
                                color: scheme.onPrimaryContainer,
                              ),
                              const SizedBox(width: 3),
                              Text(
                                'PR',
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: scheme.onPrimaryContainer,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 0,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          if (lastTimeLabel != null) ...[
            const SizedBox(height: 6),
            Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 6,
              runSpacing: 4,
              children: [
                Icon(
                  PhosphorIconsRegular.clockCounterClockwise,
                  size: 13,
                  color: scheme.onSurfaceVariant,
                ),
                Text(
                  lastTimeLabel!,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0,
                  ),
                ),
                if (deltaLabel != null)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: scheme.primaryContainer,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      deltaLabel!,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: scheme.onPrimaryContainer,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0,
                      ),
                    ),
                  ),
              ],
            ),
          ],
          if (atMaxLoad) ...[
            const SizedBox(height: 8),
            InfoPill(
              label: 'MAX LOAD · PROGRESSING REPS',
              icon: PhosphorIconsRegular.trendUp,
              color: scheme.primary,
            ),
          ],
          if (plateCue != null) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                Icon(
                  PhosphorIconsRegular.barbell,
                  size: 13,
                  color: scheme.onSurfaceVariant,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    plateCue!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 0,
                    ),
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 4),
          Row(
            children: [
              Flexible(
                child: KeycapButton(
                  label: 'Why this target?',
                  variant: KeycapVariant.mint,
                  icon: PhosphorIconsFill.sparkle,
                  semanticLabel: 'Why this target?',
                  onPressed: onWhy,
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: KeycapButton(
                  label: 'Edit target',
                  semanticLabel: 'Edit target',
                  onPressed: onEditTarget,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Set pills (`.set-pills`): one compact pill per working set in a grid —
/// current set orange-edged, completed sets mint. Each pill carries the
/// load being logged (or prescribed), its RIR, and the same-index set from
/// last time as a muted sub-line. Replaces the old ruled table, which
/// repeated the same target on every row and pushed the effort/stepper
/// controls below the fold on multi-set exercises.
class FocusSetTable extends StatelessWidget {
  const FocusSetTable({
    super.key,
    required this.equipment,
    required this.sets,
    required this.currentSetId,
    required this.onSelect,
    this.currentWeight,
    this.currentReps,
    this.currentRir,
    this.previousSets = const <SetLog>[],
  });

  final EquipmentType equipment;
  final List<SetLog> sets;
  final int currentSetId;
  final ValueChanged<int> onSelect;
  final double? currentWeight;
  final int? currentReps;
  final int? currentRir;
  final List<SetLog> previousSets;

  String _load(double? weight, int reps) {
    final load = weight == null ? '—' : formatWeight(weight);
    return '$load × $reps';
  }

  @override
  Widget build(BuildContext context) {
    if (sets.isEmpty) return const SizedBox.shrink();
    // Up to three pills across (the concept's strip); four or more sets wrap
    // to two wider columns so the load text never truncates.
    final columns = sets.length <= 3 ? sets.length : 2;
    return LayoutBuilder(
      builder: (context, constraints) {
        final cellWidth = (constraints.maxWidth - (columns - 1) * 6) / columns;
        // GridView.count (not .builder): set counts are tiny, and eager
        // children keep every pill in the tree like the old table did.
        return GridView.count(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          crossAxisCount: columns,
          crossAxisSpacing: 6,
          mainAxisSpacing: 6,
          childAspectRatio: cellWidth / 76,
          children: [
            for (var index = 0; index < sets.length; index++)
              _SetPill(
                equipment: equipment,
                set: sets[index],
                isCurrent: sets[index].id == currentSetId,
                onTap: () => onSelect(sets[index].id),
                currentWeight: currentWeight,
                currentReps: currentReps,
                currentRir: currentRir,
                loadText: _load,
                previousSet: index < previousSets.length
                    ? previousSets[index]
                    : null,
              ),
          ],
        );
      },
    );
  }
}

class _SetPill extends StatelessWidget {
  const _SetPill({
    required this.equipment,
    required this.set,
    required this.isCurrent,
    required this.onTap,
    required this.currentWeight,
    required this.currentReps,
    required this.currentRir,
    required this.loadText,
    this.previousSet,
  });

  final EquipmentType equipment;
  final SetLog set;
  final bool isCurrent;
  final VoidCallback onTap;
  final double? currentWeight;
  final int? currentReps;
  final int? currentRir;
  final String Function(double? weight, int reps) loadText;
  final SetLog? previousSet;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final tokens = theme.extension<OverloadTokens>();
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final done = set.completed;
    final active = isCurrent && !done;
    final youWeight = done
        ? set.actualWeight ?? set.targetWeight
        : isCurrent
        ? currentWeight ?? set.targetWeight
        : null;
    final youReps = done
        ? set.actualReps ?? set.targetReps
        : isCurrent
        ? currentReps ?? set.targetReps
        : null;
    final rir = done
        ? set.actualRir ?? set.targetRir
        : isCurrent
        ? currentRir ?? set.targetRir
        : set.targetRir;
    final mainText = (done || isCurrent)
        ? '${loadText(youWeight, youReps ?? set.targetReps)} @$rir'
        : '${loadText(set.targetWeight, set.targetReps)} @${set.targetRir}';
    final stateLabel = done
        ? 'done'
        : active
        ? 'current'
        : 'upcoming';
    final microColor = done
        ? scheme.secondary
        : active
        ? scheme.primary
        : scheme.onSurfaceVariant;

    return Semantics(
      button: true,
      selected: isCurrent,
      label: 'Set ${set.setNumber}, $stateLabel, $mainText',
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(8),
          child: AnimatedContainer(
            duration: reduceMotion ? Duration.zero : AppMotion.fast,
            curve: AppMotion.standard,
            padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
            decoration: BoxDecoration(
              color: active
                  ? (tokens?.orangeDim ??
                        scheme.primaryContainer.withValues(alpha: 0.4))
                  : done
                  ? (tokens?.mintDim ?? Colors.transparent)
                  : scheme.surface,
              border: Border.all(
                color: active
                    ? scheme.primary
                    : done
                    ? scheme.secondary.withValues(alpha: 0.45)
                    : scheme.outlineVariant,
              ),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'SET ${set.setNumber}${done
                      ? ' · ✓'
                      : active
                      ? ' · NOW'
                      : ''}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: microColor,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.7,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  mainText,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: AppTheme.monoFontFamily,
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.2,
                    color: (done || active)
                        ? scheme.onSurface
                        : scheme.onSurfaceVariant,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  previousSet == null
                      ? 'no previous set'
                      : 'last ${loadText(previousSet!.actualWeight ?? previousSet!.targetWeight, previousSet!.actualReps ?? previousSet!.targetReps)}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                    fontWeight: FontWeight.w500,
                    fontSize: 10,
                    letterSpacing: 0,
                    fontFeatures: const [FontFeature.tabularFigures()],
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

class FocusSteppersCard extends StatelessWidget {
  const FocusSteppersCard({
    super.key,
    required this.equipment,
    required this.weightValue,
    required this.onWeightDown,
    required this.onWeightUp,
    required this.canWeightDown,
    required this.canWeightUp,
    required this.reps,
    required this.repMin,
    required this.repMax,
    required this.onRepsDown,
    required this.onRepsUp,
    this.weightStepLabel,
    this.repsLabel = 'Reps',
    this.leftWeight,
    this.rightWeight,
    this.onLeftChanged,
    this.onRightChanged,
    this.canLeftDown = true,
    this.canLeftUp = true,
    this.canRightDown = true,
    this.canRightUp = true,
  });

  final EquipmentType equipment;
  final String weightValue;

  /// e.g. 'STEP ±2.5 KG' — the ladder step at the current weight, when known.
  final String? weightStepLabel;
  final VoidCallback onWeightDown;
  final VoidCallback onWeightUp;
  final bool canWeightDown;
  final bool canWeightUp;
  final int reps;
  final int repMin;
  final int repMax;
  final VoidCallback onRepsDown;
  final VoidCallback onRepsUp;

  /// Label for the reps pod: 'Reps', 'Seconds' (duration) or 'Meters'
  /// (distance), depending on the exercise's metric type.
  final String repsLabel;

  /// Per-side loads for unilateral exercises. When either weight (or its
  /// changed callback) is non-null, the weight pod shows stacked Left/Right
  /// mini-steppers instead of the single weight stepper. Callbacks receive
  /// the requested new side weight; the caller snaps it to the owned-equipment
  /// ladder (the direction of the change is what matters).
  final double? leftWeight;
  final double? rightWeight;
  final ValueChanged<double>? onLeftChanged;
  final ValueChanged<double>? onRightChanged;
  final bool canLeftDown;
  final bool canLeftUp;
  final bool canRightDown;
  final bool canRightUp;

  bool get _isUnilateral =>
      leftWeight != null ||
      rightWeight != null ||
      onLeftChanged != null ||
      onRightChanged != null;

  Widget _sideStepperRow(
    BuildContext context, {
    required String label,
    required double? value,
    required ValueChanged<double>? onChanged,
    required bool canDownEnabled,
    required bool canUpEnabled,
  }) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final canDown =
        onChanged != null && canDownEnabled && value != null && value > 0;
    final canUp = onChanged != null && canUpEnabled;
    // Label left, value left-aligned beside it (matching the reps pod's
    // value alignment), step pads grouped at the right with clear gaps so
    // the value never touches a button on narrow pods.
    return Row(
      children: [
        SizedBox(
          width: 36,
          child: Text(
            label.toUpperCase(),
            style: theme.textTheme.labelSmall?.copyWith(
              color: scheme.onSurfaceVariant,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.8,
            ),
          ),
        ),
        Expanded(
          child: Text(
            value == null ? '—' : '${formatWeight(value)} kg',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontFamily: AppTheme.monoFontFamily,
              fontSize: 16,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.2,
              color: scheme.onSurface,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
        const SizedBox(width: 8),
        _MiniStepButton(
          icon: PhosphorIconsRegular.minus,
          tooltip: 'Decrease $label',
          onPressed: canDown ? () => onChanged(value - 2.5) : null,
        ),
        const SizedBox(width: 6),
        _MiniStepButton(
          icon: PhosphorIconsRegular.plus,
          tooltip: 'Increase $label',
          onPressed: canUp ? () => onChanged((value ?? 0) + 2.5) : null,
        ),
      ],
    );
  }

  Widget _unilateralWeightPod(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 10, 10, 10),
      decoration: tactilePanelDecoration(theme, radius: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                'WEIGHT',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.8,
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  weightInputLabel(equipment),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.end,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                    fontWeight: FontWeight.w600,
                    fontSize: 10,
                    letterSpacing: 0,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          _sideStepperRow(
            context,
            label: 'Left',
            value: leftWeight,
            onChanged: onLeftChanged,
            canDownEnabled: canLeftDown,
            canUpEnabled: canLeftUp,
          ),
          const SizedBox(height: 8),
          _sideStepperRow(
            context,
            label: 'Right',
            value: rightWeight,
            onChanged: onRightChanged,
            canDownEnabled: canRightDown,
            canUpEnabled: canRightUp,
          ),
          if (weightStepLabel != null) ...[
            const SizedBox(height: 6),
            Text(
              weightStepLabel!,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.labelSmall?.copyWith(
                color: scheme.onSurfaceVariant,
                fontWeight: FontWeight.w600,
                fontSize: 10,
                letterSpacing: 0,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    // Step grid (`.step-grid`): two tactile pods straight on the chassis.
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              'WHAT YOU DID',
              style: theme.textTheme.labelSmall?.copyWith(
                color: scheme.onSurfaceVariant,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.9,
              ),
            ),
            const Spacer(),
            Text(
              'TARGET $repMin–$repMax',
              style: theme.textTheme.labelSmall?.copyWith(
                color: scheme.onSurfaceVariant,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.4,
              ),
            ),
          ],
        ),
        const SizedBox(height: 9),
        Row(
          children: [
            Expanded(
              // The unilateral pod stacks two side steppers (label + value +
              // two pads per row), so it needs a wider share than the reps
              // pod or the side values truncate.
              flex: _isUnilateral ? 3 : 1,
              child: _isUnilateral
                  ? _unilateralWeightPod(context)
                  : _CompactStepper(
                      label: 'Weight',
                      caption: weightInputLabel(equipment),
                      subCaption: weightStepLabel,
                      value: weightValue,
                      unit: weightValue == '—' ? null : weightUnit(equipment),
                      onDown: onWeightDown,
                      onUp: onWeightUp,
                      canDown: canWeightDown,
                      canUp: canWeightUp,
                    ),
            ),
            const SizedBox(width: 6),
            Expanded(
              flex: _isUnilateral ? 2 : 1,
              child: _CompactStepper(
                label: repsLabel,
                // Short form: the card header already states the target
                // range, and the longer caption truncates in narrow pods.
                caption: '$repMin–$repMax',
                value: '$reps',
                onDown: onRepsDown,
                onUp: onRepsUp,
                canDown: reps > 1,
                canUp: reps < 50,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _CompactStepper extends StatelessWidget {
  const _CompactStepper({
    required this.label,
    required this.caption,
    required this.value,
    required this.onDown,
    required this.onUp,
    required this.canDown,
    required this.canUp,
    this.unit,
    this.subCaption,
  });

  final String label;
  final String caption;
  final String? subCaption;
  final String value;
  final String? unit;
  final VoidCallback onDown;
  final VoidCallback onUp;
  final bool canDown;
  final bool canUp;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final valueText = FittedBox(
      key: ValueKey('$value-$unit'),
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerLeft,
      child: Text.rich(
        TextSpan(
          children: [
            TextSpan(
              text: value,
              style: TextStyle(
                fontFamily: AppTheme.monoFontFamily,
                fontSize: 27,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.8,
                color: scheme.onSurface,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
            if (unit != null)
              TextSpan(
                text: ' $unit',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                  fontWeight: FontWeight.w700,
                  fontSize: 11,
                  letterSpacing: 0,
                ),
              ),
          ],
        ),
      ),
    );
    // Tactile pod (`.pod`): mono micro label, big mono value, full-width
    // pad buttons underneath.
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: tactilePanelDecoration(theme, radius: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  label.toUpperCase(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.8,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  caption,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.end,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                    fontWeight: FontWeight.w600,
                    fontSize: 10,
                    letterSpacing: 0,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          if (reduceMotion)
            valueText
          else
            AnimatedSwitcher(
              duration: AppMotion.fast,
              switchInCurve: AppMotion.standard,
              switchOutCurve: AppMotion.exit,
              transitionBuilder: (child, animation) => FadeTransition(
                opacity: animation,
                child: SlideTransition(
                  position: Tween<Offset>(
                    begin: const Offset(0, 0.16),
                    end: Offset.zero,
                  ).animate(animation),
                  child: child,
                ),
              ),
              child: valueText,
            ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: KeycapButton(
                  label: '',
                  icon: PhosphorIconsRegular.minus,
                  semanticLabel: 'Decrease $label',
                  onPressed: canDown ? onDown : null,
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: KeycapButton(
                  label: '',
                  icon: PhosphorIconsRegular.plus,
                  semanticLabel: 'Increase $label',
                  onPressed: canUp ? onUp : null,
                ),
              ),
            ],
          ),
          if (subCaption != null) ...[
            const SizedBox(height: 3),
            Text(
              subCaption!,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.labelSmall?.copyWith(
                color: scheme.onSurfaceVariant,
                fontWeight: FontWeight.w600,
                fontSize: 10,
                letterSpacing: 0,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _MiniStepButton extends StatelessWidget {
  const _MiniStepButton({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final tokens = theme.extension<OverloadTokens>();
    final enabled = onPressed != null;
    return Semantics(
      button: true,
      enabled: enabled,
      label: tooltip,
      excludeSemantics: true,
      child: Opacity(
        opacity: enabled ? 1 : 0.45,
        child: Tooltip(
          message: tooltip,
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(8),
              onTap: enabled ? onPressed : null,
              child: Container(
                width: 40,
                height: 40,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: tokens?.keycap ?? scheme.surfaceContainerHigh,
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
                child: Icon(icon, size: 17, color: scheme.onSurface),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class FocusEffortCard extends StatelessWidget {
  const FocusEffortCard({
    super.key,
    required this.rir,
    required this.targetRir,
    required this.onChanged,
  });

  final int rir;
  final int targetRir;
  final ValueChanged<int> onChanged;

  String get _note {
    final label = '$rir ${rir == 1 ? 'rep' : 'reps'} in reserve';
    if (rir < targetRir) {
      return '$label, harder than target. The next set may trim a rep.';
    }
    if (rir > targetRir) {
      return '$label, easier than target. The next set may add a rep.';
    }
    return '$label, right on target.';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final strong = '$rir ${rir == 1 ? 'rep' : 'reps'} in reserve';
    final rest = _note.substring(strong.length);
    final note = Text.rich(
      key: ValueKey(rir),
      TextSpan(
        children: [
          TextSpan(
            text: strong,
            style: const TextStyle(
              fontWeight: FontWeight.w800,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
          TextSpan(text: rest),
        ],
      ),
      style: theme.textTheme.bodySmall?.copyWith(
        color: scheme.onSurfaceVariant,
        height: 1.45,
      ),
    );
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 11),
      decoration: calmCardDecoration(theme),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                'EFFORT (RIR LEFT)',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.9,
                ),
              ),
              const Spacer(),
              Flexible(
                child: Text(
                  rir == targetRir
                      ? 'ON TARGET'
                      : rir < targetRir
                      ? 'HARDER THAN TARGET'
                      : 'EASIER THAN TARGET',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: scheme.secondary,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.5,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 9),
          RirSelector(
            selected: rir,
            targetRir: targetRir,
            onChanged: onChanged,
          ),
          const SizedBox(height: 8),
          if (reduceMotion)
            note
          else
            AnimatedSwitcher(
              duration: AppMotion.fast,
              switchInCurve: AppMotion.standard,
              switchOutCurve: AppMotion.exit,
              child: note,
            ),
        ],
      ),
    );
  }
}

class AdjustmentBanner extends StatelessWidget {
  const AdjustmentBanner({
    super.key,
    required this.adjustment,
    required this.onReview,
  });

  final AutoAdjustment adjustment;
  final VoidCallback onReview;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onReview,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.fromLTRB(12, 10, 10, 10),
          decoration: BoxDecoration(
            color: scheme.tertiaryContainer,
            border: Border.all(color: scheme.tertiary, width: 1),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 20,
                height: 20,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: scheme.tertiary,
                  shape: BoxShape.circle,
                ),
                child: Text(
                  '!',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: scheme.onTertiary,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0,
                  ),
                ),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      adjustment.headline,
                      style: theme.textTheme.bodySmall?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: scheme.onTertiaryContainer,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      adjustment.detail,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: scheme.onTertiaryContainer.withValues(
                          alpha: 0.85,
                        ),
                        height: 1.4,
                        letterSpacing: 0,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 4),
              Icon(
                PhosphorIconsRegular.caretRight,
                size: 18,
                color: scheme.tertiary,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class FocusRestView extends StatelessWidget {
  const FocusRestView({
    super.key,
    required this.exerciseName,
    required this.setNumber,
    required this.setTotal,
    required this.loggedSummary,
    required this.remaining,
    required this.total,
    required this.done,
    required this.setDots,
    required this.title,
    required this.subtitle,
    required this.nextSummary,
    required this.nextFooter,
    required this.onAddTime,
    required this.onSubtractTime,
    required this.onSkipRest,
    this.adjustment,
    this.onReviewAdjustment,
    this.nextLabel,
    this.nextExercise,
  });

  final String exerciseName;
  final int setNumber;
  final int setTotal;
  final String loggedSummary;
  final int remaining;
  final int total;
  final bool done;
  final List<bool> setDots;
  final String title;
  final String subtitle;
  final String? nextSummary;
  final String? nextFooter;
  final String? nextLabel;

  /// When the next set belongs to a different exercise, show its movement
  /// loop during rest so the lifter can preview the upcoming pattern.
  final Exercise? nextExercise;
  final AutoAdjustment? adjustment;
  final VoidCallback? onReviewAdjustment;
  final VoidCallback onAddTime;
  final VoidCallback onSubtractTime;
  final VoidCallback onSkipRest;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final tokens = theme.extension<OverloadTokens>();
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final ratio = total <= 0 ? 0.0 : (remaining / total).clamp(0.0, 1.0);
    final urgent = !done && remaining > 0 && remaining <= 10;
    final accent = done
        ? scheme.secondary
        : urgent
        ? (tokens?.warning ?? scheme.primary)
        : scheme.primary;
    final motionDuration = reduceMotion
        ? Duration.zero
        : const Duration(milliseconds: 240);
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 26),
      children: [
        if (adjustment != null && onReviewAdjustment != null) ...[
          AdjustmentBanner(
            adjustment: adjustment!,
            onReview: onReviewAdjustment!,
          ),
          const SizedBox(height: 12),
        ],
        // Rest card (`.rest-card`): orange-edged panel, large centered dial
        // with the mono clock inside; it shifts to the mint completion accent
        // with a soft glow when done and to warning in the final ten seconds.
        AnimatedContainer(
          duration: motionDuration,
          curve: Curves.easeOutCubic,
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
          decoration: BoxDecoration(
            color: scheme.surface,
            border: Border.all(color: accent, width: urgent || done ? 1.5 : 1),
            borderRadius: BorderRadius.circular(14),
            boxShadow: done || urgent
                ? [
                    BoxShadow(
                      color: accent.withValues(alpha: done ? 0.2 : 0.12),
                      blurRadius: done ? 22 : 14,
                      spreadRadius: done ? 1 : 0,
                    ),
                  ]
                : const [],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Text(
                'SET LOGGED · RECOVERY TIMER',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: accent,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.9,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                title,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.3,
                  height: 1.2,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                subtitle,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 14),
              Semantics(
                label: done
                    ? 'Rest complete'
                    : 'Rest timer, ${formatClock(Duration(seconds: remaining))} remaining',
                excludeSemantics: true,
                child: SizedBox(
                  width: 164,
                  height: 164,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      SizedBox.expand(
                        child: TweenAnimationBuilder<double>(
                          tween: Tween<double>(end: ratio),
                          duration: reduceMotion
                              ? Duration.zero
                              : const Duration(milliseconds: 1000),
                          curve: Curves.linear,
                          builder: (context, value, _) =>
                              CircularProgressIndicator(
                                value: value,
                                strokeWidth: 7,
                                strokeCap: StrokeCap.round,
                                backgroundColor: scheme.surfaceContainerHighest,
                                color: accent,
                              ),
                        ),
                      ),
                      Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _RollingClock(
                            text: formatClock(Duration(seconds: remaining)),
                            reduceMotion: reduceMotion,
                            style: TextStyle(
                              // Rest remaining is the one number that must
                              // be readable at arm's length.
                              fontFamily: AppTheme.monoFontFamily,
                              fontSize: 42,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -1.2,
                              height: 1,
                              color: accent,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                          const SizedBox(height: 4),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                done ? 'REST COMPLETE' : 'REST',
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: scheme.onSurfaceVariant,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 0.8,
                                ),
                              ),
                              if (setDots.isNotEmpty) ...[
                                const SizedBox(width: 10),
                                for (final complete in setDots)
                                  AnimatedContainer(
                                    duration: motionDuration,
                                    width: complete ? 12 : 6,
                                    height: 6,
                                    margin: const EdgeInsets.symmetric(
                                      horizontal: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: complete
                                          ? accent
                                          : scheme.outlineVariant,
                                      borderRadius: BorderRadius.circular(3),
                                    ),
                                  ),
                              ],
                            ],
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: OutlinedButton(
                onPressed: done ? null : onSubtractTime,
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(0, 48),
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                ),
                child: const Text('− 15 sec'),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: OutlinedButton(
                onPressed: done ? null : onAddTime,
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(0, 48),
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                ),
                child: const Text('+ 30 sec'),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: OutlinedButton(
                onPressed: onSkipRest,
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(0, 48),
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                ),
                child: const Text('Skip rest'),
              ),
            ),
          ],
        ),
        if (nextSummary != null) ...[
          const SizedBox(height: 18),
          Container(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 13),
            decoration: calmCardDecoration(theme),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        nextLabel ?? 'UP NEXT',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: scheme.primary,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1,
                        ),
                      ),
                    ),
                    const Spacer(),
                    Text(
                      'Auto target',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 0,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  nextSummary!,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: AppTheme.monoFontFamily,
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.3,
                    color: scheme.onSurface,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                if (nextFooter != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    nextFooter!,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 0,
                    ),
                  ),
                ],
                if (nextExercise != null) ...[
                  const SizedBox(height: 12),
                  ExerciseAnimation(exercise: nextExercise!, height: 118),
                ],
              ],
            ),
          ),
        ],
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
          decoration: tactileWellDecoration(theme, radius: 8),
          child: Row(
            children: [
              Container(
                width: 17,
                height: 17,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: scheme.secondary,
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Icon(
                  PhosphorIconsBold.check,
                  size: 11,
                  color: scheme.onSecondary,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Set $setNumber: $loggedSummary',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        Text(
          'The timer keeps running if the app sleeps.',
          textAlign: TextAlign.center,
          style: theme.textTheme.labelSmall?.copyWith(
            color: scheme.onSurfaceVariant,
            height: 1.4,
            letterSpacing: 0,
          ),
        ),
      ],
    );
  }
}

class FocusCompletionView extends StatefulWidget {
  const FocusCompletionView({
    super.key,
    required this.routineName,
    required this.done,
    required this.total,
    required this.elapsed,
    required this.volume,
    required this.onReview,
    this.prExerciseNames = const <String>[],
    this.muscleVolumeByGroup = const <String, double>{},
    this.targetInputs = const <({String name, String summary})>[],
  });

  final String? routineName;
  final int done;
  final int total;
  final Duration elapsed;
  final double volume;
  final VoidCallback onReview;
  final List<String> prExerciseNames;
  final Map<String, double> muscleVolumeByGroup;
  final List<({String name, String summary})> targetInputs;

  @override
  State<FocusCompletionView> createState() => _FocusCompletionViewState();
}

class _FocusCompletionViewState extends State<FocusCompletionView>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  bool _started = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 760),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.value = 1;
    } else if (!_started) {
      _started = true;
      _controller.forward();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final t = _controller.value;
        double reveal(
          double start,
          double end, [
          Curve curve = Curves.easeOutCubic,
        ]) {
          final local = ((t - start) / (end - start)).clamp(0.0, 1.0);
          return curve.transform(local);
        }

        Widget rise(Widget child, double start, double end, {double dy = 12}) {
          final v = reveal(start, end);
          return Opacity(
            opacity: v,
            child: Transform.translate(
              offset: Offset(0, dy * (1 - v)),
              child: child,
            ),
          );
        }

        final pop = reveal(0.0, 0.45, Curves.easeOutBack);
        final statsV = reveal(0.22, 0.7);
        return ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(18, 18, 18, 28),
          children: [
            Center(
              child: Opacity(
                opacity: reveal(0.0, 0.25),
                child: Transform.scale(
                  scale: 0.62 + 0.38 * pop,
                  child: Container(
                    width: 76,
                    height: 76,
                    decoration: BoxDecoration(
                      color: scheme.secondary,
                      borderRadius: BorderRadius.circular(14),
                      boxShadow: [
                        BoxShadow(
                          color: scheme.secondary.withValues(
                            alpha: 0.28 * reveal(0.1, 0.6),
                          ),
                          blurRadius: 24,
                          spreadRadius: 1,
                        ),
                      ],
                    ),
                    child: Icon(
                      PhosphorIconsRegular.check,
                      size: 42,
                      color: scheme.onSecondary,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 18),
            rise(
              Column(
                children: [
                  Text(
                    'Workout complete',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.headlineMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.9,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    widget.routineName ?? 'Workout',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
              0.12,
              0.55,
              dy: 10,
            ),
            const SizedBox(height: 20),
            Opacity(
              opacity: statsV,
              child: Transform.translate(
                offset: Offset(0, 12 * (1 - statsV)),
                child: Row(
                  children: [
                    Expanded(
                      child: StatTile(
                        label: 'Sets',
                        value: '${widget.done}/${widget.total}',
                        icon: PhosphorIconsRegular.listChecks,
                      ),
                    ),
                    const SizedBox(width: 7),
                    Expanded(
                      child: StatTile(
                        label: 'Volume',
                        value: formatVolume(widget.volume * reveal(0.22, 0.95)),
                        icon: PhosphorIconsRegular.chartBar,
                      ),
                    ),
                    const SizedBox(width: 7),
                    Expanded(
                      child: StatTile(
                        label: 'Time',
                        value: formatDuration(
                          Duration(
                            milliseconds:
                                (widget.elapsed.inMilliseconds *
                                        reveal(0.22, 0.95))
                                    .round(),
                          ),
                        ),
                        icon: PhosphorIconsRegular.timer,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            if (widget.prExerciseNames.isNotEmpty) ...[
              rise(
                Transform.scale(
                  scale: 0.96 + 0.04 * reveal(0.42, 0.82, Curves.easeOutBack),
                  child: _SessionPrCard(
                    prExerciseNames: widget.prExerciseNames,
                  ),
                ),
                0.4,
                0.8,
              ),
              const SizedBox(height: 12),
            ],
            if (widget.muscleVolumeByGroup.isNotEmpty) ...[
              rise(
                _MuscleVolumeCard(
                  muscleVolumeByGroup: widget.muscleVolumeByGroup,
                ),
                0.5,
                0.9,
              ),
              const SizedBox(height: 12),
            ],
            if (widget.targetInputs.isNotEmpty) ...[
              rise(
                _TargetInputsCard(targetInputs: widget.targetInputs),
                0.54,
                0.94,
              ),
              const SizedBox(height: 12),
            ],
            rise(
              Container(
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 13),
                decoration: calmCardDecoration(theme),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      PhosphorIconsFill.sparkle,
                      size: 17,
                      color: scheme.primary,
                    ),
                    const SizedBox(width: 9),
                    Expanded(
                      child: Text(
                        'Next targets are written from the sets you just '
                        'logged. Finish the workout to save them.',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                          height: 1.45,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              0.58,
              1.0,
              dy: 10,
            ),
            const SizedBox(height: 14),
            rise(
              OutlinedButton.icon(
                onPressed: widget.onReview,
                icon: const Icon(PhosphorIconsRegular.listBullets, size: 18),
                label: const Text('Review every set'),
              ),
              0.68,
              1.0,
              dy: 8,
            ),
          ],
        );
      },
    );
  }
}

class _SessionPrCard extends StatelessWidget {
  const _SessionPrCard({required this.prExerciseNames});

  final List<String> prExerciseNames;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 13),
      decoration: BoxDecoration(
        color: scheme.primaryContainer,
        border: Border.all(color: scheme.primary, width: 1),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                PhosphorIconsRegular.trophy,
                size: 16,
                color: scheme.onPrimaryContainer,
              ),
              const SizedBox(width: 6),
              Text(
                'New PRs',
                style: theme.textTheme.titleSmall?.copyWith(
                  color: scheme.onPrimaryContainer,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          for (var i = 0; i < prExerciseNames.length; i++) ...[
            Row(
              children: [
                Icon(
                  PhosphorIconsRegular.trophy,
                  size: 12,
                  color: scheme.onPrimaryContainer,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    prExerciseNames[i],
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: scheme.onPrimaryContainer,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 0,
                    ),
                  ),
                ),
              ],
            ),
            if (i < prExerciseNames.length - 1) const SizedBox(height: 5),
          ],
        ],
      ),
    );
  }
}

class _MuscleVolumeCard extends StatelessWidget {
  const _MuscleVolumeCard({required this.muscleVolumeByGroup});

  final Map<String, double> muscleVolumeByGroup;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final entries =
        muscleVolumeByGroup.entries.where((entry) => entry.value > 0).toList()
          ..sort((a, b) => b.value.compareTo(a.value));
    final top = entries.take(6).toList();
    if (top.isEmpty) return const SizedBox.shrink();
    final maxValue = top.first.value;
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 13),
      decoration: calmCardDecoration(theme),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Volume by muscle group',
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w600,
              letterSpacing: 0,
            ),
          ),
          const SizedBox(height: 10),
          for (var i = 0; i < top.length; i++) ...[
            Row(
              children: [
                SizedBox(
                  width: 96,
                  child: Text(
                    top[i].key,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 0,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(99),
                    child: LinearProgressIndicator(
                      value: maxValue <= 0
                          ? 0
                          : (top[i].value / maxValue).clamp(0.0, 1.0),
                      minHeight: 6,
                      backgroundColor: scheme.surfaceContainerHighest,
                      color: scheme.primary,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  formatVolume(top[i].value),
                  maxLines: 1,
                  style: theme.textTheme.labelSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
            if (i < top.length - 1) const SizedBox(height: 8),
          ],
        ],
      ),
    );
  }
}

class _TargetInputsCard extends StatelessWidget {
  const _TargetInputsCard({required this.targetInputs});

  final List<({String name, String summary})> targetInputs;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 13),
      decoration: calmCardDecoration(theme),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Drives your next targets',
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w600,
              letterSpacing: 0,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            'Best working set per exercise this session.',
            style: theme.textTheme.labelSmall?.copyWith(
              color: scheme.onSurfaceVariant,
              letterSpacing: 0,
            ),
          ),
          const SizedBox(height: 9),
          for (var i = 0; i < targetInputs.length; i++) ...[
            Row(
              children: [
                Expanded(
                  child: Text(
                    targetInputs[i].name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(
                      fontWeight: FontWeight.w600,
                      letterSpacing: 0,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Text(
                  targetInputs[i].summary,
                  maxLines: 1,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
            if (i < targetInputs.length - 1) const SizedBox(height: 7),
          ],
        ],
      ),
    );
  }
}

class ReviewBanner extends StatelessWidget {
  const ReviewBanner({super.key, required this.allDone, required this.onBack});

  final bool allDone;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Container(
      padding: const EdgeInsets.fromLTRB(11, 8, 6, 8),
      decoration: BoxDecoration(
        color: scheme.primary.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          Icon(PhosphorIconsRegular.eye, size: 15, color: scheme.primary),
          const SizedBox(width: 7),
          Expanded(
            child: Text(
              allDone
                  ? 'Reviewing a logged set from this workout.'
                  : 'Reviewing a logged set. Tap any set to log or edit.',
              style: theme.textTheme.labelSmall?.copyWith(
                color: scheme.onSurfaceVariant,
                fontWeight: FontWeight.w600,
                letterSpacing: 0,
              ),
            ),
          ),
          TextButton(
            onPressed: onBack,
            style: TextButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              minimumSize: const Size(0, 44),
              visualDensity: VisualDensity.compact,
            ),
            child: const Text('Back'),
          ),
        ],
      ),
    );
  }
}

/// Rest clock whose changed digits roll like an odometer instead of the
/// whole string sliding. Separators (":" and spaces) stay put.
class _RollingClock extends StatelessWidget {
  const _RollingClock({
    required this.text,
    required this.style,
    required this.reduceMotion,
  });

  final String text;
  final TextStyle style;
  final bool reduceMotion;

  @override
  Widget build(BuildContext context) {
    final duration = reduceMotion
        ? Duration.zero
        : const Duration(milliseconds: 180);
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < text.length; i++)
            if (text[i] == ':' || text[i] == ' ')
              Text(text[i], style: style)
            else
              AnimatedSwitcher(
                duration: duration,
                switchInCurve: Curves.easeOutCubic,
                switchOutCurve: Curves.easeInCubic,
                transitionBuilder: (child, animation) => ClipRect(
                  child: SlideTransition(
                    position: Tween<Offset>(
                      begin: const Offset(0, 0.8),
                      end: Offset.zero,
                    ).animate(animation),
                    child: FadeTransition(opacity: animation, child: child),
                  ),
                ),
                child: Text(
                  text[i],
                  key: ValueKey('$i-${text[i]}'),
                  style: style,
                ),
              ),
        ],
      ),
    );
  }
}
