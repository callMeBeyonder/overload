import 'package:flutter/material.dart';
import '../../core/phosphor_icons.dart';

import '../../core/format.dart';
import '../../domain/autoprogression.dart';
import '../../domain/models.dart';
import 'common.dart';
import 'focus_controls.dart';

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
    final ratio = total == 0 ? 0.0 : (done / total).clamp(0.0, 1.0);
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
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0,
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
          ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: LinearProgressIndicator(
              value: ratio,
              minHeight: 4,
              backgroundColor: scheme.surfaceContainerHighest,
            ),
          ),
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
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: LinearProgressIndicator(
              value: ratio,
              minHeight: 4,
              backgroundColor: scheme.surfaceContainerHighest,
            ),
          ),
        ),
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
    final hasWeight = equipment == EquipmentType.bodyweight || weight != null;

    return Container(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 4),
      decoration: calmCardDecoration(theme),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                'TODAY\'S TARGET',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: scheme.primary,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.8,
                ),
              ),
              const Spacer(),
              if (hasWarnings)
                InfoPill(
                  label: 'Check target',
                  icon: PhosphorIconsFill.sparkle,
                  color: adjustmentAmber(theme),
                )
              else
                Text(
                  'AUTO',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.8,
                  ),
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
              duration: const Duration(milliseconds: 180),
              switchInCurve: Curves.easeOutCubic,
              switchOutCurve: Curves.easeInCubic,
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
                      style: theme.textTheme.titleMedium?.copyWith(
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
          Wrap(
            spacing: 8,
            runSpacing: 4,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              TextButton.icon(
                onPressed: onWhy,
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  minimumSize: const Size(0, 44),
                  visualDensity: VisualDensity.compact,
                ),
                icon: const Icon(PhosphorIconsFill.sparkle, size: 14),
                label: const Text('Why this target?'),
              ),
              TextButton(
                onPressed: onEditTarget,
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  minimumSize: const Size(0, 44),
                  visualDensity: VisualDensity.compact,
                  foregroundColor: scheme.onSurfaceVariant,
                ),
                child: const Text('Edit target'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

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
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Container(
      decoration: calmCardDecoration(theme),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.fromLTRB(14, 7, 12, 6),
            decoration: BoxDecoration(color: scheme.surfaceContainerLow),
            child: Row(
              children: [
                SizedBox(
                  width: 30,
                  child: Text(
                    'SET',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.8,
                    ),
                  ),
                ),
                Expanded(
                  flex: 4,
                  child: Text(
                    'TARGET',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.8,
                    ),
                  ),
                ),
                Expanded(
                  flex: 3,
                  child: Text(
                    'YOU',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.8,
                    ),
                  ),
                ),
                SizedBox(
                  width: 34,
                  child: Text(
                    'RIR',
                    textAlign: TextAlign.right,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.8,
                    ),
                  ),
                ),
              ],
            ),
          ),
          for (var index = 0; index < sets.length; index++)
            _SetRow(
              equipment: equipment,
              set: sets[index],
              isCurrent: sets[index].id == currentSetId,
              showTopBorder: index > 0,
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
      ),
    );
  }
}

class _SetRow extends StatelessWidget {
  const _SetRow({
    required this.equipment,
    required this.set,
    required this.isCurrent,
    required this.showTopBorder,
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
  final bool showTopBorder;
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
    final youWeight = set.completed
        ? set.actualWeight ?? set.targetWeight
        : isCurrent
        ? currentWeight ?? set.targetWeight
        : null;
    final youReps = set.completed
        ? set.actualReps ?? set.targetReps
        : isCurrent
        ? currentReps ?? set.targetReps
        : null;
    final rir = set.completed
        ? set.actualRir ?? set.targetRir
        : isCurrent
        ? currentRir ?? set.targetRir
        : set.targetRir;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          curve: Curves.easeOutCubic,
          constraints: const BoxConstraints(minHeight: 44),
          padding: const EdgeInsets.fromLTRB(14, 6, 12, 6),
          decoration: BoxDecoration(
            color: isCurrent
                ? scheme.primaryContainer.withValues(alpha: 0.4)
                : Colors.transparent,
            border: Border(
              top: showTopBorder
                  ? BorderSide(color: scheme.outlineVariant)
                  : BorderSide.none,
              left: BorderSide(
                color: isCurrent ? scheme.primary : Colors.transparent,
                width: 3,
              ),
            ),
          ),
          child: Row(
            children: [
              SizedBox(
                width: 30,
                child: Container(
                  width: 21,
                  height: 21,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: set.completed
                        ? scheme.primary
                        : isCurrent
                        ? scheme.secondary
                        : scheme.surfaceContainer,
                    shape: BoxShape.circle,
                  ),
                  child: set.completed
                      ? Icon(
                          PhosphorIconsBold.check,
                          size: 13,
                          color: scheme.onPrimary,
                        )
                      : Text(
                          '${set.setNumber}',
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: isCurrent
                                ? scheme.onSecondary
                                : scheme.onSurfaceVariant,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0,
                          ),
                        ),
                ),
              ),
              Expanded(
                flex: 4,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      '${loadText(set.targetWeight, set.targetReps)} '
                      '@${set.targetRir}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 0,
                      ),
                    ),
                    const SizedBox(height: 1),
                    Text(
                      previousSet == null
                          ? '—'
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
              Expanded(
                flex: 3,
                child: Text(
                  set.completed || isCurrent
                      ? loadText(youWeight, youReps ?? set.targetReps)
                      : '—',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.2,
                    color: set.completed || isCurrent
                        ? scheme.onSurface
                        : scheme.onSurfaceVariant,
                  ),
                ),
              ),
              SizedBox(
                width: 34,
                child: Align(
                  alignment: Alignment.centerRight,
                  child: RirDot(rir: rir, size: 19),
                ),
              ),
            ],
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
  });

  final EquipmentType equipment;
  final String weightValue;

  /// e.g. '±2.5 kg' — the ladder step at the current weight, when known.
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
  }) {
    final theme = Theme.of(context);
    final canDown = onChanged != null && value != null && value > 0;
    final canUp = onChanged != null;
    return Row(
      children: [
        SizedBox(
          width: 38,
          child: Text(
            label,
            style: theme.textTheme.labelSmall?.copyWith(
              fontWeight: FontWeight.w800,
              letterSpacing: 0.8,
            ),
          ),
        ),
        _MiniStepButton(
          icon: PhosphorIconsRegular.minus,
          tooltip: 'Decrease $label',
          onPressed: canDown ? () => onChanged(value - 2.5) : null,
        ),
        Expanded(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value == null ? '—' : '${formatWeight(value)} kg',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
                letterSpacing: 0,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ),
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
      padding: const EdgeInsets.fromLTRB(6, 8, 6, 8),
      decoration: BoxDecoration(
        color: scheme.surfaceContainer,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                'Weight',
                style: theme.textTheme.labelSmall?.copyWith(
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
          const SizedBox(height: 5),
          _sideStepperRow(
            context,
            label: 'Left',
            value: leftWeight,
            onChanged: onLeftChanged,
          ),
          const SizedBox(height: 6),
          _sideStepperRow(
            context,
            label: 'Right',
            value: rightWeight,
            onChanged: onRightChanged,
          ),
          if (weightStepLabel != null) ...[
            const SizedBox(height: 3),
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
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: calmCardDecoration(theme),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                'WHAT YOU DID',
                style: theme.textTheme.labelSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1,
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
                child: _CompactStepper(
                  label: repsLabel,
                  caption: 'target $repMin–$repMax',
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
      ),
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
    return Container(
      padding: const EdgeInsets.fromLTRB(6, 8, 6, 8),
      decoration: BoxDecoration(
        color: scheme.surfaceContainer,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                label,
                style: theme.textTheme.labelSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.8,
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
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
          const SizedBox(height: 5),
          Row(
            children: [
              _MiniStepButton(
                icon: PhosphorIconsRegular.minus,
                tooltip: 'Decrease $label',
                onPressed: canDown ? onDown : null,
              ),
              Expanded(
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
                            letterSpacing: -0.5,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                        if (unit != null)
                          TextSpan(
                            text: ' $unit',
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                              fontWeight: FontWeight.w700,
                              fontSize: 9.5,
                              letterSpacing: 0,
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
              _MiniStepButton(
                icon: PhosphorIconsRegular.plus,
                tooltip: 'Increase $label',
                onPressed: canUp ? onUp : null,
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
    final scheme = Theme.of(context).colorScheme;
    return IconButton(
      tooltip: tooltip,
      onPressed: onPressed,
      style: IconButton.styleFrom(
        minimumSize: const Size(48, 48),
        maximumSize: const Size(48, 48),
        padding: EdgeInsets.zero,
        backgroundColor: scheme.surfaceContainerHigh,
        foregroundColor: scheme.onSurface,
        disabledBackgroundColor: scheme.surfaceContainerHigh.withValues(
          alpha: 0.5,
        ),
        disabledForegroundColor: scheme.onSurfaceVariant.withValues(
          alpha: 0.35,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      icon: Icon(icon, size: 20),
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
    final strong = '$rir ${rir == 1 ? 'rep' : 'reps'} in reserve';
    final rest = _note.substring(strong.length);
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 11),
      decoration: calmCardDecoration(theme),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                'EFFORT',
                style: theme.textTheme.labelSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1,
                ),
              ),
              const Spacer(),
              Text(
                'How many were left?',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0,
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
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 160),
            switchInCurve: Curves.easeOutCubic,
            switchOutCurve: Curves.easeInCubic,
            child: Text.rich(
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
            ),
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
  final AutoAdjustment? adjustment;
  final VoidCallback? onReviewAdjustment;
  final VoidCallback onAddTime;
  final VoidCallback onSubtractTime;
  final VoidCallback onSkipRest;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final ratio = total <= 0 ? 0.0 : (remaining / total).clamp(0.0, 1.0);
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
        Container(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
          decoration: calmCardDecoration(theme),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'SET $setNumber OF $setTotal COMPLETE',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.8,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                title,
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
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  SizedBox(
                    width: 44,
                    height: 44,
                    child: CircularProgressIndicator(
                      value: ratio,
                      strokeWidth: 4,
                      strokeCap: StrokeCap.round,
                      backgroundColor: scheme.surfaceContainerHighest,
                      color: scheme.primary,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          formatClock(Duration(seconds: remaining)),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.displaySmall?.copyWith(
                            // Rest remaining is the one number that must be
                            // readable at arm's length.
                            fontSize: 34,
                            fontWeight: FontWeight.w700,
                            letterSpacing: -0.5,
                            height: 1,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                        const SizedBox(height: 2),
                        Row(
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
                                Container(
                                  width: 6,
                                  height: 6,
                                  margin: const EdgeInsets.symmetric(
                                    horizontal: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: complete
                                        ? scheme.primary
                                        : scheme.outlineVariant,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                            ],
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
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
                    Text(
                      nextLabel ?? 'UP NEXT',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: scheme.primary,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1,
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
                  style: theme.textTheme.titleMedium,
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
              ],
            ),
          ),
        ],
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
          decoration: BoxDecoration(
            color: scheme.surfaceContainer,
            border: Border.all(color: scheme.outlineVariant, width: 1),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Row(
            children: [
              Container(
                width: 17,
                height: 17,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: scheme.primary,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  PhosphorIconsBold.check,
                  size: 11,
                  color: scheme.onPrimary,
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

class FocusCompletionView extends StatelessWidget {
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
  });

  final String? routineName;
  final int done;
  final int total;
  final Duration elapsed;
  final double volume;
  final VoidCallback onReview;
  final List<String> prExerciseNames;
  final Map<String, double> muscleVolumeByGroup;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 28),
      children: [
        Center(
          child: Container(
            width: 76,
            height: 76,
            decoration: BoxDecoration(
              color: scheme.secondary,
              borderRadius: BorderRadius.circular(22),
            ),
            child: Icon(
              PhosphorIconsRegular.check,
              size: 42,
              color: scheme.onSecondary,
            ),
          ),
        ),
        const SizedBox(height: 18),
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
          routineName ?? 'Workout',
          textAlign: TextAlign.center,
          style: theme.textTheme.bodySmall?.copyWith(
            color: scheme.onSurfaceVariant,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 20),
        Row(
          children: [
            Expanded(
              child: StatTile(
                label: 'Sets',
                value: '$done/$total',
                icon: PhosphorIconsRegular.listChecks,
              ),
            ),
            const SizedBox(width: 7),
            Expanded(
              child: StatTile(
                label: 'Volume',
                value: formatVolume(volume),
                icon: PhosphorIconsRegular.chartBar,
              ),
            ),
            const SizedBox(width: 7),
            Expanded(
              child: StatTile(
                label: 'Time',
                value: formatDuration(elapsed),
                icon: PhosphorIconsRegular.timer,
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        if (prExerciseNames.isNotEmpty) ...[
          _SessionPrCard(prExerciseNames: prExerciseNames),
          const SizedBox(height: 12),
        ],
        if (muscleVolumeByGroup.isNotEmpty) ...[
          _MuscleVolumeCard(muscleVolumeByGroup: muscleVolumeByGroup),
          const SizedBox(height: 12),
        ],
        Container(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 13),
          decoration: calmCardDecoration(theme),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(PhosphorIconsFill.sparkle, size: 17, color: scheme.primary),
              const SizedBox(width: 9),
              Expanded(
                child: Text(
                  'Next targets are written from the sets you just logged. '
                  'Finish the workout to save them.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                    height: 1.45,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        OutlinedButton.icon(
          onPressed: onReview,
          icon: const Icon(PhosphorIconsRegular.listBullets, size: 18),
          label: const Text('Review every set'),
        ),
      ],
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
