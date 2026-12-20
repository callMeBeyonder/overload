import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/phosphor_icons.dart';

import '../core/format.dart';
import '../core/haptics.dart';
import '../data/repository.dart';
import '../domain/equipment.dart';
import '../domain/exercise_motion.dart';
import '../domain/exercise_profile.dart';
import '../domain/models.dart';
import '../state/providers.dart';
import 'widgets/app_sheet.dart';
import 'widgets/common.dart';
import 'widgets/exercise_animation.dart';
import 'widgets/plate_breakdown.dart';
import 'widgets/tactile.dart';

class ExerciseEditorScreen extends ConsumerStatefulWidget {
  const ExerciseEditorScreen({super.key, this.exercise});

  final Exercise? exercise;

  @override
  ConsumerState<ExerciseEditorScreen> createState() =>
      _ExerciseEditorScreenState();
}

class _ExerciseEditorScreenState extends ConsumerState<ExerciseEditorScreen> {
  late final TextEditingController _name;
  late final TextEditingController _muscleGroup;
  late final TextEditingController _sets;
  late final TextEditingController _repMin;
  late final TextEditingController _repMax;
  late final TextEditingController _rest;
  late final TextEditingController _startingWeight;
  late final TextEditingController _notes;

  late EquipmentType _equipment;
  String? _profileKind;
  String? _motionOverride;
  late String _metricType;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final exercise = widget.exercise;
    _name = TextEditingController(text: exercise?.name ?? '');
    _muscleGroup = TextEditingController(
      text: exercise?.muscleGroup ?? 'Full body',
    );
    _sets = TextEditingController(text: '${exercise?.defaultSets ?? 3}');
    _repMin = TextEditingController(text: '${exercise?.repMin ?? 8}');
    _repMax = TextEditingController(text: '${exercise?.repMax ?? 12}');
    _rest = TextEditingController(
      text:
          '${exercise?.restSeconds ?? ref.read(settingsProvider).value?.defaultRestSeconds ?? 120}',
    );
    _startingWeight = TextEditingController(
      text: exercise?.startingWeight == null
          ? ''
          : formatWeight(exercise!.startingWeight),
    );
    _notes = TextEditingController(text: exercise?.notes ?? '');
    _equipment = exercise?.equipment ?? EquipmentType.barbell;
    _profileKind = exercise?.profileKind;
    _motionOverride = exercise?.motionOverride;
    _metricType = exercise?.metricType ?? MetricType.loadReps;
    // The movement preview follows the typed name / muscle group so a new
    // exercise shows its figure as soon as it can be recognised.
    _name.addListener(_onPreviewTextChanged);
    _muscleGroup.addListener(_onPreviewTextChanged);
  }

  void _onPreviewTextChanged() {
    if (mounted) setState(() {});
  }

  Future<void> _pickMotionTemplate() async {
    FocusManager.instance.primaryFocus?.unfocus();
    final selected = await Navigator.of(context).push<String>(
      _MotionTemplateSheet(selected: _motionOverride).asAppSheetRoute<String>(),
    );
    if (!mounted || selected == null) return;
    Haptics.tap();
    setState(() {
      _motionOverride = selected == 'auto' ? null : selected;
    });
  }

  @override
  void dispose() {
    _name.removeListener(_onPreviewTextChanged);
    _muscleGroup.removeListener(_onPreviewTextChanged);
    _name.dispose();
    _muscleGroup.dispose();
    _sets.dispose();
    _repMin.dispose();
    _repMax.dispose();
    _rest.dispose();
    _startingWeight.dispose();
    _notes.dispose();
    super.dispose();
  }

  double? _parseWeightText() {
    final text = _startingWeight.text.trim().replaceAll(',', '.');
    if (text.isEmpty) return null;
    final value = double.tryParse(text);
    if (value == null || !value.isFinite || value < 0) return null;
    return value;
  }

  double? _snapWeight(double value, EquipmentInventory inventory) {
    return inventory.ladderFor(_equipment).normalizeLoad(value);
  }

  Widget _buildStartingWeightHint(EquipmentInventory inventory) {
    final theme = Theme.of(context);
    final raw = _startingWeight.text.trim();
    final bodyStyle = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
      height: 1.4,
    );

    if (raw.isEmpty) {
      final hint = switch (_equipment) {
        EquipmentType.barbell =>
          'Optional. Plates only — bar weight is ignored. Leave blank to enter '
              'it during your first workout.',
        EquipmentType.dumbbell =>
          'Optional, per hand. Leave blank to enter it during your first '
              'workout.',
        EquipmentType.machine =>
          'Optional stack load shown on the machine. Leave blank to enter '
              'it during your first workout.',
        EquipmentType.cable =>
          'Optional stack load shown on the cable station. Leave blank to '
              'enter it during your first workout.',
        EquipmentType.bodyweight =>
          'Optional added weight, such as a weight belt. Leave blank or enter '
              '0 for pure bodyweight.',
      };
      return Text(hint, style: bodyStyle);
    }

    final value = _parseWeightText();
    if (value == null) {
      return Text(
        'Enter a number of kilograms, or leave the field blank.',
        style: bodyStyle?.copyWith(
          color: theme.colorScheme.error,
          fontWeight: FontWeight.w600,
        ),
      );
    }

    if (_equipment == EquipmentType.bodyweight && value <= 0) {
      return Text(
        'Pure bodyweight — progression will add reps.',
        style: bodyStyle,
      );
    }

    final snapped = _snapWeight(value, inventory);
    if (snapped == null) {
      // No achievable load at or below the entered weight (e.g. a dumbbell
      // entry lighter than the lightest owned pair): saving stores no
      // starting weight and the lifter picks a loadable one in-workout.
      final lightest = switch (_equipment) {
        EquipmentType.dumbbell when inventory.dumbbells.isNotEmpty =>
          inventory.dumbbells.first,
        _ => null,
      };
      return Text(
        lightest == null
            ? 'No loadable weight matches — leave blank and Overload will '
                  'prompt during your first workout.'
            : 'Below your lightest pair (${formatWeight(lightest)} kg). '
                  'Leave blank, or enter at least that much.',
        style: bodyStyle?.copyWith(color: theme.colorScheme.error),
      );
    }
    if ((snapped - value).abs() < 0.001) {
      return Text(
        'Loadable with your equipment. This is the only weight you set by '
        'hand — Overload takes over from the next workout.',
        style: bodyStyle,
      );
    }
    final unit = switch (_equipment) {
      EquipmentType.barbell => 'plates',
      EquipmentType.dumbbell => 'per hand',
      EquipmentType.machine || EquipmentType.cable => 'stack',
      EquipmentType.bodyweight => 'added',
    };
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(
          PhosphorIconsRegular.info,
          size: 15,
          color: theme.colorScheme.primary,
        ),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            'Will save as ${formatWeight(snapped)} kg $unit — the nearest '
            'achievable load. Your equipment decides the jumps.',
            style: bodyStyle?.copyWith(
              color: theme.colorScheme.primary,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }

  String? _validate() {
    if (_name.text.trim().isEmpty) return 'Give the exercise a name.';
    final sets = int.tryParse(_sets.text.trim());
    final repMin = int.tryParse(_repMin.text.trim());
    final repMax = int.tryParse(_repMax.text.trim());
    final rest = int.tryParse(_rest.text.trim());
    if (sets == null || sets < 1 || sets > 20) {
      return 'Sets must be between 1 and 20.';
    }
    if (repMin == null || repMin < 1 || repMin > 100) {
      return 'Rep minimum must be between 1 and 100.';
    }
    if (repMax == null || repMax < repMin || repMax > 100) {
      return 'Rep maximum must be at least the minimum.';
    }
    if (rest == null || rest < 0 || rest > 900) {
      return 'Rest must be between 0 and 900 seconds.';
    }
    final startingWeight = _parseWeightText();
    if (_startingWeight.text.trim().isNotEmpty && startingWeight == null) {
      return 'Starting weight must be a number of kilograms, or blank.';
    }
    if (startingWeight != null &&
        _equipment == EquipmentType.dumbbell &&
        startingWeight <= 0) {
      return 'Dumbbell starting weight must be above 0 kg per hand, or blank.';
    }
    if (startingWeight != null &&
        startingWeight > 0 &&
        _equipment == EquipmentType.dumbbell) {
      final inventory =
          ref.read(settingsProvider).value?.inventory ??
          EquipmentInventory.defaultInventory;
      if (_snapWeight(startingWeight, inventory) == null) {
        final lightest = inventory.dumbbells.isEmpty
            ? null
            : inventory.dumbbells.first;
        return lightest == null
            ? 'No dumbbell sizes are configured; leave starting weight blank.'
            : 'Enter at least your lightest pair (${formatWeight(lightest)} kg per hand), or blank.';
      }
    }
    return null;
  }

  Future<void> _save() async {
    if (_saving) return;
    final error = _validate();
    if (error != null) {
      setState(() => _error = error);
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });

    final inventory =
        ref.read(settingsProvider).value?.inventory ??
        EquipmentInventory.defaultInventory;
    final rawWeight = _parseWeightText();
    final startingWeight = rawWeight == null
        ? null
        : _snapWeight(rawWeight, inventory);
    final notes = _notes.text.trim();
    final draft = ExerciseDraft(
      name: _name.text.trim(),
      equipment: _equipment,
      muscleGroup: _muscleGroup.text.trim().isEmpty
          ? 'Full body'
          : _muscleGroup.text.trim(),
      defaultSets: int.parse(_sets.text.trim()),
      repMin: int.parse(_repMin.text.trim()),
      repMax: int.parse(_repMax.text.trim()),
      restSeconds: int.parse(_rest.text.trim()),
      startingWeight: startingWeight,
      notes: notes.isEmpty ? null : notes,
      profileKind: _profileKind,
      metricType: _metricType,
      motionOverride: _motionOverride,
    );

    try {
      final repo = ref.read(repositoryProvider);
      final int id;
      if (widget.exercise == null) {
        id = await repo.createExercise(draft);
      } else {
        await repo.updateExercise(widget.exercise!.id, draft);
        id = widget.exercise!.id;
      }
      if (!mounted) return;
      ref.read(exerciseVersionProvider.notifier).bump();
      Haptics.success();
      Navigator.of(context).pop(id);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = 'Could not save exercise: $error';
      });
    }
  }

  Future<void> _archive() async {
    final exercise = widget.exercise;
    if (exercise == null) return;
    final archived = !exercise.archived;
    if (archived) {
      FocusManager.instance.primaryFocus?.unfocus();
      final confirmed = await confirmAction(
        context,
        title: 'Archive exercise?',
        message:
            '${exercise.name} disappears from the exercise picker. '
            'Routines and logged history are unchanged.',
        confirmLabel: 'Archive',
      );
      if (!confirmed || !mounted) return;
    }
    try {
      await ref
          .read(repositoryProvider)
          .setExerciseArchived(exercise.id, archived);
      if (!mounted) return;
      ref.read(exerciseVersionProvider.notifier).bump();
      Navigator.of(context).pop(exercise.id);
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = 'Could not update exercise: $error');
    }
  }

  Future<void> _resetProgress() async {
    final exercise = widget.exercise;
    if (exercise == null) return;
    FocusManager.instance.primaryFocus?.unfocus();
    final confirmed = await confirmAction(
      context,
      title: 'Reset progression?',
      message:
          '${exercise.name} will start over from its starting weight. '
          'Logged history and personal records are kept.',
      confirmLabel: 'Reset',
    );
    if (!confirmed || !mounted) return;
    try {
      await ref.read(repositoryProvider).resetProgress(exercise.id);
      if (!mounted) return;
      ref.read(workoutVersionProvider.notifier).bump();
      showAppSnackBar(
        context,
        SnackBar(content: Text('${exercise.name} progression reset.')),
      );
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = 'Could not reset progression: $error');
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final inventory =
        ref.watch(settingsProvider).value?.inventory ??
        EquipmentInventory.defaultInventory;
    final editing = widget.exercise != null;

    return Scaffold(
      appBar: AppBar(
        title: Text(editing ? 'Edit exercise' : 'New exercise'),
        actions: [
          if (editing)
            PopupMenuButton<String>(
              tooltip: 'Exercise options',
              icon: const Icon(PhosphorIconsRegular.dotsThreeVertical),
              onOpened: () => FocusManager.instance.primaryFocus?.unfocus(),
              onSelected: (value) {
                if (value == 'archive') _archive();
                if (value == 'reset') _resetProgress();
              },
              itemBuilder: (context) => [
                PopupMenuItem(
                  value: 'archive',
                  child: ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(
                      widget.exercise!.archived
                          ? PhosphorIconsRegular.tray
                          : PhosphorIconsRegular.archive,
                    ),
                    title: Text(
                      widget.exercise!.archived ? 'Restore' : 'Archive',
                    ),
                  ),
                ),
                const PopupMenuItem(
                  value: 'reset',
                  child: ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(PhosphorIconsRegular.arrowCounterClockwise),
                    title: Text('Reset progression'),
                  ),
                ),
              ],
            ),
          const SizedBox(width: 4),
        ],
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: EngageButton(
            label: editing ? 'Save changes' : 'Create exercise',
            icon: PhosphorIconsRegular.check,
            busy: _saving,
            onPressed: _saving ? null : _save,
          ),
        ),
      ),
      body: ListView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: const EdgeInsets.fromLTRB(16, 6, 16, 28),
        children: [
          if (editing || _name.text.trim().isNotEmpty) ...[
            const SectionHeader(title: 'Movement'),
            Builder(
              builder: (context) {
                final kind = motionKindFor(
                  name: _name.text,
                  equipment: _equipment,
                  muscleGroup: _muscleGroup.text,
                  override: _motionOverride,
                );
                final muscle = _muscleGroup.text.trim();
                final caption = [
                  kind.isSideView ? 'Side view' : 'Front view',
                  kind.label,
                  if (muscle.isNotEmpty) muscle,
                ].join(' · ');
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ExerciseAnimation.preview(
                      name: _name.text,
                      equipment: _equipment,
                      muscleGroup: _muscleGroup.text,
                      motionOverride: _motionOverride,
                      height: 190,
                    ),
                    const SizedBox(height: 8),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: Row(
                        children: [
                          Icon(
                            PhosphorIconsRegular.eye,
                            size: 14,
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              caption,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.5,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 3),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: Text(
                        _motionOverride == null
                            ? 'Detected from the name. Tap to pause, hold for '
                                  '0.25× slow-mo, drag to scrub the rep.'
                            : 'Custom template. Tap to pause, hold for 0.25× '
                                  'slow-mo, drag to scrub the rep.',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                          height: 1.35,
                        ),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton.icon(
                        style: TextButton.styleFrom(
                          minimumSize: const Size(48, 44),
                          padding: const EdgeInsets.symmetric(horizontal: 6),
                        ),
                        onPressed: _pickMotionTemplate,
                        icon: const Icon(
                          PhosphorIconsRegular.slidersHorizontal,
                          size: 16,
                        ),
                        label: Text(
                          _motionOverride == null
                              ? 'Change template'
                              : 'Template: ${kind.label}',
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ],
          const SectionHeader(title: 'Basics'),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  TextField(
                    controller: _name,
                    textCapitalization: TextCapitalization.words,
                    textInputAction: TextInputAction.next,
                    decoration: const InputDecoration(
                      labelText: 'Exercise name',
                      hintText: 'e.g. Barbell row',
                    ),
                  ),
                  const SizedBox(height: 14),
                  DropdownButtonFormField<EquipmentType>(
                    initialValue: _equipment,
                    onTap: () => FocusManager.instance.primaryFocus?.unfocus(),
                    icon: Icon(
                      PhosphorIconsRegular.caretDown,
                      size: 20,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                    iconSize: 20,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                    decoration: const InputDecoration(labelText: 'Equipment'),
                    items: [
                      for (final equipment in EquipmentType.values)
                        DropdownMenuItem(
                          value: equipment,
                          child: Row(
                            children: [
                              EquipmentGlyph(
                                equipment: equipment,
                                size: 18,
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                              const SizedBox(width: 8),
                              Text(equipmentLabel(equipment)),
                            ],
                          ),
                        ),
                    ],
                    onChanged: (value) {
                      if (value == null || value == _equipment) return;
                      setState(() {
                        _equipment = value;
                        // Starting weights are equipment-specific (plates vs
                        // per-hand dumbbells). Clear the old value so a barbell
                        // load can never seed a dumbbell prescription.
                        _startingWeight.clear();
                        _error = null;
                      });
                    },
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: _muscleGroup,
                    textCapitalization: TextCapitalization.words,
                    textInputAction: TextInputAction.next,
                    decoration: const InputDecoration(
                      labelText: 'Muscle group',
                      hintText: 'Full body',
                    ),
                  ),
                  const SizedBox(height: 14),
                  DropdownButtonFormField<String?>(
                    initialValue: _profileKind,
                    onTap: () => FocusManager.instance.primaryFocus?.unfocus(),
                    icon: Icon(
                      PhosphorIconsRegular.caretDown,
                      size: 20,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                    iconSize: 20,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                    decoration: const InputDecoration(
                      labelText: 'Exercise type',
                    ),
                    items: [
                      const DropdownMenuItem<String?>(
                        value: null,
                        child: Text('Auto-detect from name'),
                      ),
                      for (final kind in ExerciseProfileKind.values)
                        if (kind != ExerciseProfileKind.auto)
                          DropdownMenuItem<String?>(
                            value: kind,
                            child: Text(ExerciseProfileKind.label(kind)),
                          ),
                    ],
                    onChanged: (value) => setState(() => _profileKind = value),
                  ),
                  // Explicit helper text below the field: as an
                  // InputDecoration helper it was ellipsizing mid-sentence.
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 6, 12, 0),
                    child: Text(
                      'How Overload tunes progression for this exercise. '
                      'Auto-detect guesses from the name; pin a type if '
                      'the guess is wrong.',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                        height: 1.4,
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      'Metric',
                      style: theme.textTheme.labelLarge?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  // Full-width like every other field in the card (the
                  // bare SegmentedButton shrink-wraps and floats).
                  SizedBox(
                    width: double.infinity,
                    child: SegmentedButton<String>(
                      showSelectedIcon: false,
                      segments: [
                        ButtonSegment(
                          value: MetricType.loadReps,
                          label: const Text('Load × Reps'),
                        ),
                        ButtonSegment(
                          value: MetricType.duration,
                          label: const Text('Duration'),
                        ),
                        ButtonSegment(
                          value: MetricType.distance,
                          label: const Text('Distance'),
                        ),
                      ],
                      selected: {_metricType},
                      onSelectionChanged: (selection) {
                        setState(() => _metricType = selection.first);
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SectionHeader(title: 'Default prescription'),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _sets,
                          keyboardType: TextInputType.number,
                          textInputAction: TextInputAction.next,
                          decoration: const InputDecoration(labelText: 'Sets'),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: TextField(
                          controller: _rest,
                          keyboardType: TextInputType.number,
                          textInputAction: TextInputAction.next,
                          decoration: const InputDecoration(
                            labelText: 'Rest (sec)',
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _repMin,
                          keyboardType: TextInputType.number,
                          textInputAction: TextInputAction.next,
                          decoration: const InputDecoration(
                            labelText: 'Rep min',
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: TextField(
                          controller: _repMax,
                          keyboardType: TextInputType.number,
                          textInputAction: TextInputAction.next,
                          decoration: const InputDecoration(
                            labelText: 'Rep max',
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'These defaults pre-fill new routines. Equal min and max '
                    'means fixed reps. Top of the range adds load; at equipment '
                    'max, reps keep climbing.',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                      height: 1.4,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SectionHeader(title: 'Starting weight'),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextField(
                    controller: _startingWeight,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    textInputAction: TextInputAction.done,
                    onSubmitted: (_) => _save(),
                    decoration: InputDecoration(
                      labelText: weightInputLabel(_equipment),
                      hintText: _equipment == EquipmentType.bodyweight
                          ? '0'
                          : 'e.g. 20',
                      suffixIcon: _startingWeight.text.isEmpty
                          ? null
                          : IconButton(
                              tooltip: 'Clear',
                              onPressed: () {
                                _startingWeight.clear();
                                setState(() {});
                              },
                              icon: const Icon(PhosphorIconsRegular.x),
                            ),
                    ),
                    onChanged: (_) => setState(() {}),
                  ),
                  const SizedBox(height: 10),
                  _buildStartingWeightHint(inventory),
                  if (_equipment == EquipmentType.barbell) ...[
                    Builder(
                      builder: (context) {
                        final value = _parseWeightText();
                        if (value == null || value <= 0) {
                          return const SizedBox.shrink();
                        }
                        final snapped = _snapWeight(value, inventory);
                        if (snapped == null || snapped <= 0) {
                          return const SizedBox.shrink();
                        }
                        final plates = inventory.barbellLadder.platesFor(
                          snapped,
                        );
                        if (plates == null || plates.isEmpty) {
                          return const SizedBox.shrink();
                        }
                        return Padding(
                          padding: const EdgeInsets.only(top: 12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              PlateStack(plates: plates, maxShown: 10),
                              const SizedBox(height: 6),
                              Text(
                                '${plates.map(formatWeight).join(' + ')} kg '
                                'per side',
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: theme.colorScheme.onSurfaceVariant,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 0.5,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ],
                ],
              ),
            ),
          ),
          const SectionHeader(title: 'Notes'),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: TextField(
                controller: _notes,
                minLines: 3,
                maxLines: 5,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  hintText: 'Setup cues, seat height, grip… (optional)',
                ),
              ),
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: theme.colorScheme.errorContainer,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                children: [
                  Icon(
                    PhosphorIconsRegular.warningCircle,
                    size: 18,
                    color: theme.colorScheme.onErrorContainer,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _error!,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onErrorContainer,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 12),
          Text(
            'Overload never asks for a target again. Starting weight is a '
            'one-time input — after that the progression engine chooses the '
            'load and reps.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
              height: 1.4,
            ),
          ),
        ],
      ),
    );
  }
}

/// Full list of animation templates, in a sheet. Returns the chosen
/// `ExerciseMotionKind` name, or `auto` to clear the override.
class _MotionTemplateSheet extends StatelessWidget {
  const _MotionTemplateSheet({required this.selected});

  final String? selected;

  Widget _chip(
    BuildContext context, {
    required String label,
    required bool active,
    required String value,
  }) {
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 48),
      child: ChoiceChip(
        label: Text(label),
        selected: active,
        onSelected: (_) {
          Haptics.tap();
          Navigator.of(context).pop(value);
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final kinds = ExerciseMotionKind.values;
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Movement template',
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Close',
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(PhosphorIconsRegular.x),
                ),
              ],
            ),
            Text(
              'The figure follows the exercise name by default. Pick a '
              'template when the name is ambiguous.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 12),
            ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.sizeOf(context).height * 0.55,
              ),
              child: SingleChildScrollView(
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _chip(
                      context,
                      label: 'Auto (detected)',
                      active: selected == null,
                      value: 'auto',
                    ),
                    for (final kind in kinds)
                      _chip(
                        context,
                        label: kind.label,
                        active: selected == kind.name,
                        value: kind.name,
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
