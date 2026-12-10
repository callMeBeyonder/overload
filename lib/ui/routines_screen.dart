import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/phosphor_icons.dart';

import '../core/format.dart';
import '../core/haptics.dart';
import '../core/theme.dart';
import '../domain/models.dart';
import '../state/providers.dart';
import 'active_workout_screen.dart';
import 'exercise_library_screen.dart';
import 'routine_editor_screen.dart';
import 'widgets/common.dart';
import 'widgets/focus_controls.dart';
import 'widgets/program_groups.dart';

/// Starts a workout for [routine], guarding against double-taps via
/// [starting] and applying state changes through [mutate] (the owning
/// State's setState). Shared by the routines list and program detail.
Future<void> _startRoutineFlow(
  BuildContext context,
  WidgetRef ref,
  Routine routine,
  Set<int> starting,
  void Function(VoidCallback) mutate,
) async {
  if (starting.contains(routine.id)) return;
  Haptics.medium();
  mutate(() => starting.add(routine.id));
  try {
    final repo = ref.read(repositoryProvider);
    final unfinished = await repo.getUnfinishedSession();
    if (!context.mounted) return;
    if (unfinished != null) {
      showAppSnackBar(
        context,
        const SnackBar(
          content: Text(
            'A workout is already in progress. Resume it from Today first.',
          ),
        ),
      );
      return;
    }
    final sessionId = await repo.startWorkout(routine.id);
    if (!context.mounted) return;
    final finished = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => ActiveWorkoutScreen(sessionId: sessionId),
      ),
    );
    if (!context.mounted) return;
    ref.read(workoutVersionProvider.notifier).bump();
    if (finished == true) {
      showAppSnackBar(
        context,
        const SnackBar(content: Text('Workout saved. Next targets are ready.')),
      );
    }
  } catch (error) {
    if (!context.mounted) return;
    showAppSnackBar(
      context,
      SnackBar(content: Text('Could not start workout: $error')),
    );
  } finally {
    mutate(() => starting.remove(routine.id));
  }
}

Future<void> _editRoutine(
  BuildContext context,
  WidgetRef ref,
  Routine routine,
) async {
  await Navigator.of(context).push(
    MaterialPageRoute(
      builder: (_) => RoutineEditorScreen(routineId: routine.id),
    ),
  );
  if (!context.mounted) return;
  ref.read(routineVersionProvider.notifier).bump();
}

class RoutinesScreen extends ConsumerStatefulWidget {
  const RoutinesScreen({super.key});

  @override
  ConsumerState<RoutinesScreen> createState() => _RoutinesScreenState();
}

class _RoutinesScreenState extends ConsumerState<RoutinesScreen> {
  final Set<int> _starting = {};
  final TextEditingController _searchController = TextEditingController();
  bool _programsOnly = false;
  String _query = '';
  String? _selectedFolder;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _createRoutine() async {
    Haptics.tap();
    final name = await promptText(
      context,
      title: 'New routine',
      hintText: 'e.g. Full Body A',
      confirmLabel: 'Create',
    );
    if (name == null || !mounted) return;
    try {
      final id = await ref.read(repositoryProvider).createRoutine(name);
      ref.read(routineVersionProvider.notifier).bump();
      if (!mounted) return;
      await Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => RoutineEditorScreen(routineId: id)),
      );
    } catch (error) {
      if (!mounted) return;
      showAppSnackBar(
        context,
        SnackBar(content: Text('Could not create routine: $error')),
      );
    }
  }

  Future<void> _startRoutine(Routine routine) =>
      _startRoutineFlow(context, ref, routine, _starting, (fn) {
        if (mounted) setState(fn);
      });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final routines = ref.watch(routinesProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Routines'),
        actions: [
          IconButton(
            tooltip: 'Exercise library',
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const ExerciseLibraryScreen()),
            ),
            icon: const Icon(PhosphorIconsRegular.bookOpen),
          ),
          const SizedBox(width: 4),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _createRoutine,
        icon: const Icon(PhosphorIconsRegular.plus),
        label: const Text('New routine'),
      ),
      body: routines.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => ErrorState(
          error: error,
          onRetry: () => ref.invalidate(routinesProvider),
        ),
        data: (items) {
          if (items.isEmpty) {
            return ListView(
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 100),
              children: [
                EmptyState(
                  icon: PhosphorIconsRegular.barbell,
                  title: 'No routines yet',
                  message:
                      'A routine is an ordered list of exercises with sets, rep '
                      'ranges and rest. Overload uses it to prescribe each '
                      'workout.',
                  action: FilledButton.icon(
                    onPressed: _createRoutine,
                    icon: const Icon(PhosphorIconsRegular.plus),
                    label: const Text('Create a routine'),
                  ),
                ),
              ],
            );
          }
          final grouped = groupRoutines(items);
          final hasPrograms = grouped.programs.isNotEmpty;
          final query = _query.trim().toLowerCase();
          final folders =
              grouped.personal
                  .map((routine) => routine.folder)
                  .whereType<String>()
                  .toSet()
                  .toList()
                ..sort();
          final selectedFolder =
              _selectedFolder != null && folders.contains(_selectedFolder)
              ? _selectedFolder
              : null;
          final visiblePersonal = [
            for (final routine in grouped.personal)
              if ((query.isEmpty ||
                      routine.name.toLowerCase().contains(query)) &&
                  (selectedFolder == null || routine.folder == selectedFolder))
                routine,
          ];
          final visiblePrograms = [
            for (final program in grouped.programs)
              if (query.isEmpty ||
                  program.displayName.toLowerCase().contains(query))
                program,
          ];
          return RefreshIndicator(
            onRefresh: () async {
              Haptics.medium();
              ref.invalidate(routinesProvider);
              await ref.read(routinesProvider.future);
            },
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 100),
              children: [
                ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 48),
                  child: TextField(
                    controller: _searchController,
                    textInputAction: TextInputAction.search,
                    autocorrect: false,
                    decoration: InputDecoration(
                      hintText: 'Search routines and programs',
                      prefixIcon: const Icon(
                        PhosphorIconsRegular.magnifyingGlass,
                      ),
                      suffixIcon: _query.isNotEmpty
                          ? IconButton(
                              tooltip: 'Clear search',
                              icon: const Icon(PhosphorIconsRegular.x),
                              onPressed: () {
                                _searchController.clear();
                                setState(() => _query = '');
                              },
                            )
                          : null,
                    ),
                    onChanged: (value) => setState(() => _query = value),
                  ),
                ),
                if (folders.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        for (final folder in <String?>[null, ...folders]) ...[
                          ConstrainedBox(
                            constraints: const BoxConstraints(minHeight: 44),
                            child: ChoiceChip(
                              label: Text(folder ?? 'All'),
                              selected: selectedFolder == folder,
                              selectedColor: theme.colorScheme.primaryContainer,
                              materialTapTargetSize:
                                  MaterialTapTargetSize.padded,
                              onSelected: (_) {
                                Haptics.tap();
                                setState(() => _selectedFolder = folder);
                              },
                            ),
                          ),
                          const SizedBox(width: 8),
                        ],
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                if (hasPrograms) ...[
                  Builder(
                    builder: (context) {
                      final scheme = theme.colorScheme;
                      final surfaceElevated =
                          theme.extension<OverloadTokens>()?.surfaceElevated ??
                          scheme.surfaceContainerHigh;
                      return SizedBox(
                        height: 44,
                        child: SegmentedButton<String>(
                          showSelectedIcon: false,
                          style: ButtonStyle(
                            minimumSize: const WidgetStatePropertyAll(
                              Size.fromHeight(44),
                            ),
                            backgroundColor: WidgetStateProperty.resolveWith((
                              states,
                            ) {
                              return states.contains(WidgetState.selected)
                                  ? surfaceElevated
                                  : scheme.surfaceContainer;
                            }),
                            foregroundColor: WidgetStateProperty.resolveWith((
                              states,
                            ) {
                              return states.contains(WidgetState.selected)
                                  ? scheme.onSurface
                                  : scheme.onSurfaceVariant;
                            }),
                            side: const WidgetStatePropertyAll(BorderSide.none),
                            shape: const WidgetStatePropertyAll(
                              StadiumBorder(),
                            ),
                          ),
                          segments: const [
                            ButtonSegment(
                              value: 'routines',
                              label: Text('Routines'),
                            ),
                            ButtonSegment(
                              value: 'programs',
                              label: Text('Programs'),
                            ),
                          ],
                          selected: {_programsOnly ? 'programs' : 'routines'},
                          onSelectionChanged: (selection) {
                            Haptics.tap();
                            setState(
                              () =>
                                  _programsOnly = selection.first == 'programs',
                            );
                          },
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: 16),
                ],
                if (!_programsOnly && visiblePersonal.isNotEmpty) ...[
                  _Panel(
                    title: 'Your routines',
                    trailing: '${visiblePersonal.length}',
                    rows: [
                      for (final routine in visiblePersonal)
                        _RoutineRow(
                          routine: routine,
                          starting: _starting.contains(routine.id),
                          onStart: () => _startRoutine(routine),
                          onTap: () => _editRoutine(context, ref, routine),
                        ),
                    ],
                  ),
                  const SizedBox(height: 16),
                ],
                if (visiblePrograms.isNotEmpty) ...[
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Programs',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleSmall,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Text(
                        '${visiblePrograms.fold<int>(0, (sum, p) => sum + p.days.length)} workouts',
                        style: theme.textTheme.bodySmall?.copyWith(
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  for (var i = 0; i < visiblePrograms.length; i++) ...[
                    if (i > 0) const SizedBox(height: 8),
                    Container(
                      decoration: calmCardDecoration(theme),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(16),
                        child: _ProgramRow(
                          program: visiblePrograms[i],
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => ProgramDetailScreen(
                                program: visiblePrograms[i],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
                const SizedBox(height: 14),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: Text(
                    'Routines rotate in the order shown on the Today screen. '
                    'Tap a program to open its days, or tap a routine to edit it.',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                      height: 1.45,
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

/// A titled panel of ruled rows on the standard bordered surface card.
class _Panel extends StatelessWidget {
  const _Panel({required this.title, required this.rows, this.trailing});

  final String title;
  final String? trailing;
  final List<Widget> rows;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final trailingLabel = trailing;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 13, 16, 4),
            child: Row(
              children: [
                Flexible(
                  child: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleSmall,
                  ),
                ),
                const SizedBox(width: 12),
                if (trailingLabel != null)
                  Text(
                    trailingLabel,
                    style: theme.textTheme.bodySmall?.copyWith(
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
              ],
            ),
          ),
          for (var i = 0; i < rows.length; i++) ...[
            if (i > 0)
              Container(
                height: 1,
                margin: const EdgeInsets.symmetric(horizontal: 16),
                color: theme.colorScheme.outlineVariant,
              ),
            rows[i],
          ],
          const SizedBox(height: 6),
        ],
      ),
    );
  }
}

class _RoutineRow extends ConsumerWidget {
  const _RoutineRow({
    required this.routine,
    required this.starting,
    required this.onStart,
    required this.onTap,
  });

  final Routine routine;
  final bool starting;
  final VoidCallback onStart;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final summary = ref.watch(routineSummariesProvider).value?[routine.id];
    final exerciseCount = summary?.exerciseCount;
    final setCount = summary?.totalSets;
    final firstExercises = summary?.exerciseNames.take(3);
    final isNext =
        ref.watch(todayProvider).value?.next?.routine.id == routine.id;

    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 13, 12, 13),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          routine.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                            fontSize: 15,
                          ),
                        ),
                      ),
                      if (isNext) ...[
                        const SizedBox(width: 7),
                        InfoPill(label: 'NEXT', color: scheme.primary),
                      ],
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    [
                      if (firstExercises != null && firstExercises.isNotEmpty)
                        firstExercises.join(' · '),
                      if (exerciseCount != null && setCount != null)
                        '$exerciseCount ex · $setCount sets',
                    ].join('  ·  '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            if (starting)
              const SizedBox(
                width: 48,
                height: 48,
                child: Padding(
                  padding: EdgeInsets.all(14),
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              )
            else
              IconButton(
                tooltip: 'Start ${routine.name}',
                onPressed: onStart,
                style: IconButton.styleFrom(
                  minimumSize: const Size(48, 48),
                  maximumSize: const Size(48, 48),
                  padding: EdgeInsets.zero,
                  backgroundColor: isNext
                      ? scheme.primaryContainer
                      : scheme.surfaceContainer,
                  foregroundColor: isNext
                      ? scheme.onPrimaryContainer
                      : scheme.onSurface,
                  shape: const CircleBorder(),
                ),
                icon: const Icon(PhosphorIconsFill.play, size: 20),
              ),
          ],
        ),
      ),
    );
  }
}

class _ProgramRow extends StatelessWidget {
  const _ProgramRow({required this.program, required this.onTap});

  final ProgramGroup program;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 13, 12, 13),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
              decoration: BoxDecoration(
                color: scheme.surfaceContainer,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                program.code,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: scheme.onSurface,
                  fontWeight: FontWeight.w700,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    program.displayName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                      fontSize: 15,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    [
                      program.daysPerWeekLabel,
                      if (program.meta.isNotEmpty) program.meta,
                    ].join(' · '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall,
                  ),
                ],
              ),
            ),
            Text(
              '${program.days.length} wo',
              style: theme.textTheme.bodySmall?.copyWith(
                fontWeight: FontWeight.w700,
                color: scheme.onSurface,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
            const SizedBox(width: 4),
            Icon(
              PhosphorIconsRegular.caretRight,
              size: 20,
              color: scheme.onSurfaceVariant,
            ),
          ],
        ),
      ),
    );
  }
}

/// One program's workout days (Week 1), grouped from routine names.
/// Tapping a day expands its exercises; ▶ starts it; Edit opens the editor.
class ProgramDetailScreen extends ConsumerStatefulWidget {
  const ProgramDetailScreen({super.key, required this.program});

  final ProgramGroup program;

  @override
  ConsumerState<ProgramDetailScreen> createState() =>
      _ProgramDetailScreenState();
}

class _ProgramDetailScreenState extends ConsumerState<ProgramDetailScreen> {
  final Set<int> _starting = {};
  int? _expandedId;

  @override
  void initState() {
    super.initState();
    if (widget.program.days.isNotEmpty) {
      _expandedId = widget.program.days.first.id;
    }
  }

  Future<void> _start(Routine routine) =>
      _startRoutineFlow(context, ref, routine, _starting, (fn) {
        if (mounted) setState(fn);
      });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final program = widget.program;

    return Scaffold(
      appBar: AppBar(title: Text(program.displayName)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
        children: [
          if (program.name.startsWith('JN ') || program.name.startsWith('FF '))
            Text(
              program.name.startsWith('FF ')
                  ? 'Fitness FAQ · Week 1'
                  : 'Jeff Nippard · Wave 1 · Week 1',
              style: theme.textTheme.labelSmall?.copyWith(
                color: scheme.primary,
                fontWeight: FontWeight.w600,
              ),
            ),
          const SizedBox(height: 6),
          Text(
            program.displayName,
            style: theme.textTheme.headlineMedium?.copyWith(
              fontWeight: FontWeight.w800,
              letterSpacing: -0.6,
              height: 1.15,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            '${program.daysPerWeekLabel} · ${program.days.length} workouts · Week 1',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 18),
          _Panel(
            title: 'Workouts',
            trailing: '${program.days.length}',
            rows: [
              for (final day in program.days)
                _DayRow(
                  routine: day,
                  expanded: day.id == _expandedId,
                  starting: _starting.contains(day.id),
                  onTap: () => setState(
                    () => _expandedId = _expandedId == day.id ? null : day.id,
                  ),
                  onStart: () => _start(day),
                  onEdit: () => _editRoutine(context, ref, day),
                ),
            ],
          ),
          const SizedBox(height: 14),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Text(
              'Week 1 starting workouts. Overload progresses each exercise '
              'from here — add load or reps as your sets improve. Tap ▶ to '
              'start a day now.',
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

class _DayRow extends ConsumerWidget {
  const _DayRow({
    required this.routine,
    required this.expanded,
    required this.starting,
    required this.onTap,
    required this.onStart,
    required this.onEdit,
  });

  final Routine routine;
  final bool expanded;
  final bool starting;
  final VoidCallback onTap;
  final VoidCallback onStart;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final detail = ref.watch(routineDetailProvider(routine.id));
    final label = programDayLabel(routine);
    final lower = label.toLowerCase();
    final tag = lower.startsWith('lower')
        ? 'LOWER'
        : lower.startsWith('upper')
        ? 'UPPER'
        : null;
    final tagBg = scheme.tertiaryContainer;
    final tagFg = scheme.onTertiaryContainer;

    return InkWell(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 13, 12, 13),
            child: Row(
              children: [
                if (tag != null) ...[
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: tagBg,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      tag,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: tagFg,
                        fontWeight: FontWeight.w800,
                        fontSize: 10,
                      ),
                    ),
                  ),
                  const SizedBox(width: 11),
                ],
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                          fontSize: 15,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        detail.value == null
                            ? 'Loading exercises…'
                            : '${detail.value!.exercises.length} exercises · ${detail.value!.totalSets} sets',
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                if (starting)
                  const SizedBox(
                    width: 48,
                    height: 48,
                    child: Padding(
                      padding: EdgeInsets.all(14),
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  )
                else
                  IconButton(
                    tooltip: 'Start $label',
                    onPressed: onStart,
                    style: IconButton.styleFrom(
                      minimumSize: const Size(48, 48),
                      maximumSize: const Size(48, 48),
                      padding: EdgeInsets.zero,
                      backgroundColor: scheme.surfaceContainer,
                      foregroundColor: scheme.onSurface,
                      shape: const CircleBorder(),
                    ),
                    icon: const Icon(PhosphorIconsFill.play, size: 20),
                  ),
              ],
            ),
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeInOut,
            alignment: Alignment.topCenter,
            child: !expanded
                ? const SizedBox.shrink()
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Container(
                        height: 1,
                        margin: const EdgeInsets.symmetric(horizontal: 16),
                        color: scheme.outlineVariant,
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 6, 16, 12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            if (detail.value == null)
                              const Padding(
                                padding: EdgeInsets.symmetric(vertical: 12),
                                child: Center(
                                  child: CircularProgressIndicator(),
                                ),
                              )
                            else
                              for (final item in detail.value!.exercises)
                                Padding(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 7,
                                  ),
                                  child: Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          item.exercise.name,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: theme.textTheme.bodyMedium
                                              ?.copyWith(
                                                fontWeight: FontWeight.w600,
                                              ),
                                        ),
                                      ),
                                      Text(
                                        item.repMin == item.repMax
                                            ? '${item.sets} × ${item.repMin}'
                                            : '${item.sets} × ${item.repMin}–${item.repMax}',
                                        style: theme.textTheme.bodyMedium
                                            ?.copyWith(
                                              fontWeight: FontWeight.w700,
                                              fontFeatures: const [
                                                FontFeature.tabularFigures(),
                                              ],
                                            ),
                                      ),
                                    ],
                                  ),
                                ),
                            Align(
                              alignment: Alignment.centerLeft,
                              child: TextButton.icon(
                                onPressed: onEdit,
                                icon: const Icon(
                                  PhosphorIconsRegular.pencilSimple,
                                  size: 17,
                                ),
                                label: const Text('Edit workout'),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}

/// A compact way to show routine details on other screens.
String routineSummary(RoutineDetail? detail) {
  if (detail == null) return '';
  return '${detail.exercises.length} exercises · ${detail.totalSets} sets';
}

/// Shared helper used by the routine editor to describe an exercise row.
String routineExerciseSummary(RoutineExerciseView view) {
  return '${setsRepsLabel(view.sets, view.repMin, view.repMax)} · '
      'rest ${restLabel(view.restSeconds)} · ${equipmentLabel(view.exercise.equipment)}';
}
