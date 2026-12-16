import 'package:flutter/material.dart';
import '../../core/phosphor_icons.dart';

import '../../core/format.dart';
import '../../core/haptics.dart';
import '../../domain/autoprogression.dart';
import '../../domain/equipment.dart';
import '../../core/theme.dart';
import '../../domain/models.dart';
import 'app_sheet.dart';
import 'bottom_insets.dart';
import 'focus_controls.dart';
import 'tactile.dart';

class TargetEdit {
  const TargetEdit({
    required this.weight,
    required this.reps,
    required this.rir,
  });

  final double? weight;
  final int reps;
  final int rir;
}

enum AdjustmentDecision { accept, override }

Future<double?> showStartingWeightSheet(
  BuildContext context, {
  required Exercise exercise,
  required EquipmentInventory inventory,
  double? initialWeight,
}) {
  Haptics.light();
  return Navigator.of(context).push<double>(
    Builder(
      builder: (sheetContext) => Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(sheetContext).bottom,
        ),
        child: _StartingWeightSheet(
          exercise: exercise,
          inventory: inventory,
          initialWeight: initialWeight,
        ),
      ),
    ).asAppSheetRoute<double>(),
  );
}

class _StartingWeightSheet extends StatefulWidget {
  const _StartingWeightSheet({
    required this.exercise,
    required this.inventory,
    this.initialWeight,
  });

  final Exercise exercise;
  final EquipmentInventory inventory;
  final double? initialWeight;

  @override
  State<_StartingWeightSheet> createState() => _StartingWeightSheetState();
}

class _StartingWeightSheetState extends State<_StartingWeightSheet> {
  late final TextEditingController _controller;
  double? _weight;

  @override
  void initState() {
    super.initState();
    _weight = widget.initialWeight;
    _controller = TextEditingController(
      text: _weight == null ? '' : formatWeight(_weight),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _sync(String raw) {
    final text = raw.trim().replaceAll(',', '.');
    final parsed = text.isEmpty ? null : double.tryParse(text);
    setState(() {
      _weight = parsed != null && parsed.isFinite && parsed >= 0
          ? parsed
          : null;
    });
  }

  double? _normalizedWeight() {
    final value = _weight;
    if (value == null) return null;
    return widget.inventory
        .ladderFor(widget.exercise.equipment)
        .normalizeLoad(value);
  }

  List<double> get _suggestions {
    final equipment = widget.exercise.equipment;
    if (equipment == EquipmentType.barbell) {
      final loads = widget.inventory.barbellLadder.loads;
      final preferred = <double>[20, 24, 30, 34, 40, 44, 49];
      final values = preferred
          .where((value) => loads.any((load) => (load - value).abs() < 0.001))
          .toList();
      return values.isEmpty ? loads.where((load) => load > 0).toList() : values;
    }
    if (equipment == EquipmentType.dumbbell) {
      return widget.inventory.dumbbellLadder.sizes;
    }
    return const [0, 2.5, 5, 10];
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final exercise = widget.exercise;
    final snapped = _normalizedWeight();
    final showsSnap =
        _weight != null &&
        snapped != null &&
        (snapped - _weight!).abs() >= 0.001;
    return SingleChildScrollView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      // Top padding clears the sheet's rounded top corners + orange edge
      // so header tiles don't clip under the border.
      padding: EdgeInsets.fromLTRB(20, 14, 20, 24 + bottomControlInset(context)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color:
                      theme.extension<OverloadTokens>()?.keycap ??
                      scheme.surfaceContainer,
                  border: Border.all(
                    color:
                        theme.extension<OverloadTokens>()?.keycapBorder ??
                        scheme.outlineVariant,
                  ),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(
                  PhosphorIconsRegular.barbell,
                  color: scheme.onSurface,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'ONE-TIME SETUP',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: scheme.primary,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.9,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Set a starting weight',
                      style: theme.textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      exercise.name,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Text(
            'Enter it once. Overload remembers it and builds every later '
            'target from the load you actually use.',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: scheme.onSurfaceVariant,
              height: 1.45,
            ),
          ),
          const SizedBox(height: 18),
          TextField(
            controller: _controller,
            autofocus: true,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            textInputAction: TextInputAction.done,
            onChanged: _sync,
            onSubmitted: (_) {
              final weight = _normalizedWeight();
              if (weight != null) {
                Haptics.success();
                Navigator.pop(context, weight);
              }
            },
            style: theme.textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.w800,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
            decoration: InputDecoration(
              labelText: weightCaption(exercise.equipment).toUpperCase(),
              suffixText: weightUnit(exercise.equipment),
              hintText: '0',
            ),
          ),
          if (showsSnap) ...[
            const SizedBox(height: 8),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  PhosphorIconsRegular.info,
                  size: 15,
                  color: scheme.primary,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'Will save as ${formatWeight(snapped)} '
                    '${weightUnit(exercise.equipment)} — the closest load you '
                    'own. Overload never rounds a starting weight up.',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: scheme.primary,
                      fontWeight: FontWeight.w600,
                      height: 1.4,
                    ),
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 14),
          Text(
            'COMMON LOADS',
            style: theme.textTheme.labelSmall?.copyWith(
              color: scheme.onSurfaceVariant,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.9,
            ),
          ),
          const SizedBox(height: 7),
          Wrap(
            spacing: 7,
            runSpacing: 7,
            children: [
              for (final value in _suggestions)
                // IntrinsicWidth: KeycapButton's centered container would
                // otherwise expand to the Wrap's full width per chip.
                IntrinsicWidth(
                  child: KeycapButton(
                    label: formatWeight(value),
                    semanticLabel: '${formatWeight(value)} kg',
                    onPressed: () {
                      _controller.text = formatWeight(value);
                      setState(() => _weight = value);
                    },
                  ),
                ),
            ],
          ),
          const SizedBox(height: 16),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: tactileWellDecoration(theme, radius: 8),
            child: Text(
              equipmentNote(exercise.equipment),
              style: theme.textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
          ),
          const SizedBox(height: 18),
          EngageButton(
            label: 'Use this starting weight',
            onPressed: _normalizedWeight() == null
                ? null
                : () {
                    final weight = _normalizedWeight();
                    if (weight == null) return;
                    Haptics.success();
                    Navigator.pop(context, weight);
                  },
          ),
        ],
      ),
    );
  }
}

Future<TargetEdit?> showTargetEditorSheet(
  BuildContext context, {
  required Exercise exercise,
  required EquipmentInventory inventory,
  required double? weight,
  required int reps,
  required int rir,
  int? repMin,
  int? repMax,
}) {
  Haptics.light();
  return Navigator.of(context).push<TargetEdit>(
    _TargetEditorSheet(
      exercise: exercise,
      inventory: inventory,
      initialWeight: weight,
      initialReps: reps,
      initialRir: rir,
      repMin: repMin,
      repMax: repMax,
    ).asAppSheetRoute<TargetEdit>(),
  );
}

class _TargetEditorSheet extends StatefulWidget {
  const _TargetEditorSheet({
    required this.exercise,
    required this.inventory,
    required this.initialWeight,
    required this.initialReps,
    required this.initialRir,
    this.repMin,
    this.repMax,
  });

  final Exercise exercise;
  final EquipmentInventory inventory;
  final double? initialWeight;
  final int initialReps;
  final int initialRir;
  final int? repMin;
  final int? repMax;

  @override
  State<_TargetEditorSheet> createState() => _TargetEditorSheetState();
}

class _TargetEditorSheetState extends State<_TargetEditorSheet> {
  late double? _weight;
  late int _reps;
  late int _rir;

  @override
  void initState() {
    super.initState();
    _weight = widget.initialWeight;
    _reps = widget.initialReps;
    _rir = widget.initialRir;
  }

  void _stepWeight(int direction) {
    final equipment = widget.exercise.equipment;
    if (equipment == EquipmentType.bodyweight) {
      final next = ((_weight ?? 0) + direction * 2.5).clamp(0.0, 200.0);
      setState(() => _weight = next.toDouble());
      return;
    }
    final ladder = widget.inventory.ladderFor(equipment);
    final current = _weight;
    if (current == null) {
      final first = direction > 0 ? ladder.nextLoad(0) : null;
      if (first != null) setState(() => _weight = first);
      return;
    }
    // Barbell previousLoad reaches 0 on its own; a dumbbell's lightest pair
    // has no lighter step (and 0 kg is not a loadable dumbbell).
    final next = direction > 0
        ? ladder.nextLoad(current)
        : ladder.previousLoad(current);
    if (next != null) setState(() => _weight = next);
  }

  bool get _canStepWeightUp {
    if (widget.exercise.equipment == EquipmentType.bodyweight) return true;
    final ladder = widget.inventory.ladderFor(widget.exercise.equipment);
    if (_weight == null) return ladder.nextLoad(0) != null;
    return ladder.nextLoad(_weight!) != null;
  }

  bool get _canStepWeightDown {
    if (widget.exercise.equipment == EquipmentType.bodyweight) {
      return (_weight ?? 0) > 0;
    }
    if (_weight == null) return false;
    return widget.inventory
            .ladderFor(widget.exercise.equipment)
            .previousLoad(_weight!) !=
        null;
  }

  double? _normalizedWeight() {
    final value = _weight;
    if (value == null) return null;
    return widget.inventory
        .ladderFor(widget.exercise.equipment)
        .normalizeLoad(value);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final exercise = widget.exercise;
    return SingleChildScrollView(
      // Top padding clears the sheet's rounded top corners + orange edge
      // so header tiles don't clip under the border.
      padding: EdgeInsets.fromLTRB(20, 14, 20, 24 + bottomControlInset(context)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            'Edit today\'s target',
            style: theme.textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            exercise.name,
            style: theme.textTheme.bodySmall?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            decoration: calmCardDecoration(theme),
            child: Column(
              children: [
                StepperRow(
                  label: 'Weight',
                  caption: weightCaption(exercise.equipment),
                  value: _weight == null ? '—' : formatWeight(_weight),
                  unit: _weight == null ? null : weightUnit(exercise.equipment),
                  onStepDown: () => _stepWeight(-1),
                  onStepUp: () => _stepWeight(1),
                  canStepDown: _canStepWeightDown,
                  canStepUp: _canStepWeightUp,
                ),
                Divider(height: 1, color: scheme.outlineVariant),
                StepperRow(
                  label: 'Reps',
                  caption:
                      '${widget.repMin ?? exercise.repMin}–'
                      '${widget.repMax ?? exercise.repMax} range',
                  value: '$_reps',
                  onStepDown: () => setState(() => _reps--),
                  onStepUp: () => setState(() => _reps++),
                  canStepDown: _reps > 1,
                  canStepUp: _reps < 50,
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
            decoration: calmCardDecoration(theme),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      'REPS IN RESERVE',
                      style: theme.textTheme.labelSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1,
                      ),
                    ),
                    const Spacer(),
                    Text(
                      'target effort',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                RirSelector(
                  selected: _rir,
                  compact: true,
                  onChanged: (value) => setState(() => _rir = value),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'The new weight fills the remaining sets of this exercise. Reps '
            'and RIR apply to this set only.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: scheme.onSurfaceVariant,
              height: 1.45,
            ),
          ),
          const SizedBox(height: 18),
          EngageButton(
            label: 'Save target',
            onPressed: () => Navigator.pop(
              context,
              TargetEdit(weight: _normalizedWeight(), reps: _reps, rir: _rir),
            ),
          ),
        ],
      ),
    );
  }
}

Future<AdjustmentDecision?> showAdjustmentSheet(
  BuildContext context, {
  required AutoAdjustment adjustment,
  required String exerciseName,
  required int repMin,
  required int repMax,
  required int nextSetNumber,
}) {
  Haptics.light();
  return Navigator.of(context).push<AdjustmentDecision>(
    Builder(
      builder: (sheetContext) {
        final maxHeight = MediaQuery.sizeOf(sheetContext).height * 0.88;
        return ConstrainedBox(
          constraints: BoxConstraints(maxHeight: maxHeight),
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(
              20,
              2,
              20,
              24 + bottomControlInset(sheetContext),
            ),
            child: _AdjustmentSheet(
              adjustment: adjustment,
              exerciseName: exerciseName,
              repMin: repMin,
              repMax: repMax,
              nextSetNumber: nextSetNumber,
            ),
          ),
        );
      },
    ).asAppSheetRoute<AdjustmentDecision>(),
  );
}

class _AdjustmentSheet extends StatelessWidget {
  const _AdjustmentSheet({
    required this.adjustment,
    required this.exerciseName,
    required this.repMin,
    required this.repMax,
    required this.nextSetNumber,
  });

  final AutoAdjustment adjustment;
  final String exerciseName;
  final int repMin;
  final int repMax;
  final int nextSetNumber;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Container(
              width: 34,
              height: 34,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: scheme.tertiaryContainer,
                shape: BoxShape.circle,
                border: Border.all(color: scheme.tertiary, width: 1),
              ),
              child: Text(
                '!',
                style: theme.textTheme.titleMedium?.copyWith(
                  color: scheme.tertiary,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    adjustment.headline,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  Text(
                    '$exerciseName · set $nextSetNumber',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: scheme.tertiaryContainer,
            border: Border.all(color: scheme.tertiary, width: 1),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text(
            adjustment.detail,
            style: theme.textTheme.bodySmall?.copyWith(
              color: scheme.onTertiaryContainer,
              height: 1.45,
            ),
          ),
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: _TargetBox(
                label: 'PLANNED',
                target: adjustment.original,
                muted: true,
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Icon(
                PhosphorIconsRegular.arrowRight,
                size: 18,
                color: scheme.onSurfaceVariant,
              ),
            ),
            Expanded(
              child: _TargetBox(
                label: 'SET $nextSetNumber NOW',
                target: adjustment.adjusted,
                muted: false,
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Text(
          'WHY THIS, NOT LESS WEIGHT?',
          style: theme.textTheme.labelSmall?.copyWith(
            fontWeight: FontWeight.w800,
            letterSpacing: 0.9,
          ),
        ),
        const SizedBox(height: 8),
        _ReasonLine(
          number: '1',
          title: 'The load is still productive.',
          detail: 'The weight stays inside your $repMin–$repMax working range.',
        ),
        _ReasonLine(
          number: '2',
          title: 'Fatigue is local, not global.',
          detail: adjustment.reason,
        ),
        _ReasonLine(
          number: '3',
          title: 'This is a one-set change.',
          detail:
              'Next week is recalculated from every set, not just this one.',
        ),
        const SizedBox(height: 10),
        Text(
          'Need the original? Keep it and log what actually happens. The '
          'engine learns either way.',
          style: theme.textTheme.bodySmall?.copyWith(
            color: scheme.onSurfaceVariant,
            height: 1.45,
          ),
        ),
        const SizedBox(height: 18),
        EngageButton(
          label:
              'Use ${_compactTarget(adjustment.adjusted)} for set $nextSetNumber',
          onPressed: () => Navigator.pop(context, AdjustmentDecision.accept),
        ),
        const SizedBox(height: 8),
        SizedBox(
          width: double.infinity,
          child: OutlinedButton(
            onPressed: () =>
                Navigator.pop(context, AdjustmentDecision.override),
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(48),
            ),
            child: Text(
              'Keep the original ${_compactTarget(adjustment.original)}',
            ),
          ),
        ),
      ],
    );
  }
}

class _TargetBox extends StatelessWidget {
  const _TargetBox({
    required this.label,
    required this.target,
    required this.muted,
  });

  final String label;
  final AutoSetTarget target;
  final bool muted;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 11, 12, 12),
      decoration: calmCardDecoration(
        theme,
        color: muted ? scheme.surfaceContainer : scheme.primaryContainer,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: theme.textTheme.labelSmall?.copyWith(
              color: muted
                  ? scheme.onSurfaceVariant
                  : scheme.onPrimaryContainer,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.6,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            '${target.weight == null ? '—' : formatWeight(target.weight)} × '
            '${target.reps}',
            style: TextStyle(
              fontFamily: AppTheme.monoFontFamily,
              fontSize: 19,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.3,
              color: scheme.onSurface,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          const SizedBox(height: 1),
          Text(
            '@ ${target.rir} RIR',
            style: theme.textTheme.labelSmall?.copyWith(
              color: scheme.onSurfaceVariant,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _ReasonLine extends StatelessWidget {
  const _ReasonLine({
    required this.number,
    required this.title,
    required this.detail,
  });

  final String number;
  final String title;
  final String detail;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 7),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 20,
            child: Text(
              number,
              style: theme.textTheme.labelSmall?.copyWith(
                color: scheme.onSurfaceVariant,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          Expanded(
            child: Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: title,
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                  TextSpan(text: ' $detail'),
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

String _compactTarget(AutoSetTarget target) {
  final weight = target.weight == null ? '—' : formatWeight(target.weight);
  return '$weight × ${target.reps}';
}
