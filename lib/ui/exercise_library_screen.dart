import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/phosphor_icons.dart';

import '../core/format.dart';
import '../core/haptics.dart';
import '../core/theme.dart';
import '../domain/models.dart';
import '../state/providers.dart';
import 'exercise_editor_screen.dart';
import 'widgets/bottom_insets.dart';
import 'widgets/common.dart';
import 'widgets/horizontal_edge_fade.dart';
import 'widgets/skeleton.dart';

class ExerciseLibraryScreen extends ConsumerStatefulWidget {
  const ExerciseLibraryScreen({super.key});

  @override
  ConsumerState<ExerciseLibraryScreen> createState() =>
      _ExerciseLibraryScreenState();
}

class _ExerciseLibraryScreenState extends ConsumerState<ExerciseLibraryScreen> {
  final TextEditingController _search = TextEditingController();
  String _query = '';
  bool _showArchived = false;
  EquipmentType? _equipmentFilter;
  String? _muscleFilter;

  final Map<String, GlobalKey> _filterTabKeys = <String, GlobalKey>{};

  String _filterTabKey(EquipmentType? filter) => filter?.name ?? 'all';

  void _scrollFilterTabIntoView(EquipmentType? filter) {
    final context = _filterTabKeys[_filterTabKey(filter)]?.currentContext;
    if (context == null) return;
    Scrollable.ensureVisible(
      context,
      alignment: 0.5,
      duration: const Duration(milliseconds: 200),
      curve: Curves.easeInOut,
    );
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _openEditor([Exercise? exercise]) async {
    await Navigator.of(context).push<int>(
      MaterialPageRoute(
        builder: (_) => ExerciseEditorScreen(exercise: exercise),
      ),
    );
    if (!mounted) return;
    ref.read(exerciseVersionProvider.notifier).bump();
  }

  Future<void> _toggleArchive(Exercise exercise) async {
    final archiving = !exercise.archived;
    try {
      await ref
          .read(repositoryProvider)
          .setExerciseArchived(exercise.id, archiving);
      if (!mounted) return;
      ref.read(exerciseVersionProvider.notifier).bump();
      showAppSnackBar(
        context,
        SnackBar(
          content: Text(
            archiving
                ? '${exercise.name} archived. Existing routines are unchanged.'
                : '${exercise.name} restored.',
          ),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      showErrorSnackBar(
        context,
        SnackBar(content: Text('Could not update exercise: $error')),
      );
    }
  }

  Future<void> _resetProgress(Exercise exercise) async {
    final confirmed = await confirmAction(
      context,
      title: 'Reset progression?',
      message:
          '${exercise.name} will start over from its starting weight on the '
          'next workout. Logged history and personal records are kept.',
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
      showErrorSnackBar(
        context,
        SnackBar(content: Text('Could not reset progression: $error')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final exercises = ref.watch(allExercisesProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Exercises'),
        actions: [
          IconButton(
            tooltip: _showArchived ? 'Hide archived' : 'Show archived',
            onPressed: () => setState(() => _showArchived = !_showArchived),
            icon: Icon(
              _showArchived
                  ? PhosphorIconsFill.archive
                  : PhosphorIconsRegular.archive,
            ),
          ),
          IconButton(
            tooltip: 'New exercise',
            onPressed: () => _openEditor(),
            icon: const Icon(PhosphorIconsRegular.plus),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 8),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48),
              child: TextField(
                controller: _search,
                decoration: const InputDecoration(
                  hintText: 'Search exercises',
                  prefixIcon: Icon(PhosphorIconsRegular.magnifyingGlass),
                ),
                onChanged: (value) => setState(() => _query = value),
              ),
            ),
          ),
          HorizontalEdgeFade(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Row(
                children: [
                  for (final filter in <EquipmentType?>[
                    null,
                    EquipmentType.barbell,
                    EquipmentType.dumbbell,
                    EquipmentType.bodyweight,
                    EquipmentType.machine,
                    EquipmentType.cable,
                  ]) ...[
                    ConstrainedBox(
                      key: _filterTabKeys.putIfAbsent(
                        _filterTabKey(filter),
                        () => GlobalKey(),
                      ),
                      constraints: const BoxConstraints(minHeight: 44),
                      child: ChoiceChip(
                        label: Text(
                          filter == null ? 'All' : equipmentLabel(filter),
                        ),
                        selected: _equipmentFilter == filter,
                        materialTapTargetSize: MaterialTapTargetSize.padded,
                        onSelected: (selected) {
                          Haptics.tap();
                          setState(
                            () => _equipmentFilter = selected ? filter : null,
                          );
                          WidgetsBinding.instance.addPostFrameCallback((_) {
                            _scrollFilterTabIntoView(selected ? filter : null);
                          });
                        },
                      ),
                    ),
                    const SizedBox(width: 8),
                  ],
                ],
              ),
            ),
          ),
          Expanded(
            child: exercises.when(
              loading: () => const ScreenSkeleton(header: false, rows: 7),
              error: (error, _) => ErrorState(
                error: error,
                onRetry: () => ref.invalidate(allExercisesProvider),
              ),
              data: (items) {
                final query = _query.trim().toLowerCase();
                final muscles =
                    items
                        .where(
                          (exercise) => _showArchived || !exercise.archived,
                        )
                        .map((exercise) => exercise.muscleGroup.trim())
                        .where((group) => group.isNotEmpty)
                        .toSet()
                        .toList()
                      ..sort();
                final activeMuscle =
                    _muscleFilter != null && muscles.contains(_muscleFilter)
                    ? _muscleFilter
                    : null;
                final filtered = items.where((exercise) {
                  if (!_showArchived && exercise.archived) return false;
                  if (_equipmentFilter != null &&
                      exercise.equipment != _equipmentFilter) {
                    return false;
                  }
                  if (activeMuscle != null &&
                      exercise.muscleGroup.trim() != activeMuscle) {
                    return false;
                  }
                  if (query.isEmpty) return true;
                  return exercise.name.toLowerCase().contains(query) ||
                      exercise.muscleGroup.toLowerCase().contains(query);
                }).toList();

                final Widget content;
                if (filtered.isEmpty) {
                  final noFilters =
                      query.isEmpty &&
                      _equipmentFilter == null &&
                      activeMuscle == null;
                  content = ListView(
                    padding: EdgeInsets.fromLTRB(
                      16,
                      6,
                      16,
                      BottomPadding.of(context, minimum: 28),
                    ),
                    children: [
                      EmptyState(
                        icon: noFilters
                            ? PhosphorIconsRegular.bookOpen
                            : PhosphorIconsRegular.magnifyingGlass,
                        title: noFilters
                            ? 'No exercises'
                            : 'No matching exercises',
                        message: noFilters
                            ? 'Add exercises once, then reuse them in any '
                                  'routine. Overload tracks progression per '
                                  'exercise.'
                            : 'Try a different search term or clear the '
                                  'filters.',
                        action: noFilters
                            ? FilledButton.icon(
                                onPressed: () => _openEditor(),
                                icon: const Icon(PhosphorIconsRegular.plus),
                                label: const Text('Create exercise'),
                              )
                            : OutlinedButton.icon(
                                onPressed: () {
                                  Haptics.tap();
                                  _search.clear();
                                  setState(() {
                                    _query = '';
                                    _equipmentFilter = null;
                                    _muscleFilter = null;
                                  });
                                },
                                style: OutlinedButton.styleFrom(
                                  minimumSize: const Size(44, 44),
                                ),
                                icon: const Icon(
                                  PhosphorIconsRegular.x,
                                  size: 16,
                                ),
                                label: const Text('Clear filters'),
                              ),
                      ),
                    ],
                  );
                } else {
                  content = RefreshIndicator(
                    onRefresh: () async {
                      Haptics.medium();
                      ref.invalidate(allExercisesProvider);
                      await ref.read(allExercisesProvider.future);
                    },
                    child: ListView.separated(
                      physics: const AlwaysScrollableScrollPhysics(),
                      keyboardDismissBehavior:
                          ScrollViewKeyboardDismissBehavior.onDrag,
                      padding: EdgeInsets.fromLTRB(
                        16,
                        6,
                        16,
                        BottomPadding.of(context, minimum: 28),
                      ),
                      itemCount: filtered.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 7),
                      itemBuilder: (context, index) {
                        final exercise = filtered[index];
                        final scheme = theme.colorScheme;
                        final startingWeight = exercise.startingWeight;
                        return Card(
                          clipBehavior: Clip.antiAlias,
                          child: InkWell(
                            onTap: () => _openEditor(exercise),
                            child: Padding(
                              padding: const EdgeInsets.fromLTRB(12, 12, 4, 12),
                              child: Row(
                                children: [
                                  Container(
                                    width: 42,
                                    height: 42,
                                    decoration: BoxDecoration(
                                      // Uniform keycap tile (was a random
                                      // muscle-group tint per exercise).
                                      color: exercise.archived
                                          ? scheme.surfaceContainerHighest
                                          : (theme
                                                    .extension<OverloadTokens>()
                                                    ?.keycap ??
                                                scheme.surfaceContainer),
                                      border: Border.all(
                                        color:
                                            theme
                                                .extension<OverloadTokens>()
                                                ?.keycapBorder ??
                                            scheme.outlineVariant,
                                      ),
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: EquipmentGlyph(
                                      equipment: exercise.equipment,
                                      size: 20,
                                      color: exercise.archived
                                          ? scheme.onSurfaceVariant
                                          : scheme.onSurface,
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            Flexible(
                                              child: Text(
                                                exercise.name,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: theme
                                                    .textTheme
                                                    .titleSmall
                                                    ?.copyWith(
                                                      fontWeight:
                                                          FontWeight.w700,
                                                      fontSize: 15,
                                                      color: exercise.archived
                                                          ? scheme
                                                                .onSurfaceVariant
                                                          : null,
                                                    ),
                                              ),
                                            ),
                                            if (exercise.archived) ...[
                                              const SizedBox(width: 6),
                                              const InfoPill(label: 'Archived'),
                                            ],
                                          ],
                                        ),
                                        const SizedBox(height: 3),
                                        Text(
                                          '${equipmentLabel(exercise.equipment)} · '
                                          '${setsRepsLabel(exercise.defaultSets, exercise.repMin, exercise.repMax)} · '
                                          'rest ${restLabel(exercise.restSeconds)}',
                                          style: theme.textTheme.bodySmall
                                              ?.copyWith(
                                                color: scheme.onSurfaceVariant,
                                              ),
                                        ),
                                        // Bodyweight exercises store a 0
                                        // starting weight; "Starting
                                        // Bodyweight" just repeats the
                                        // equipment word on the line above.
                                        if (startingWeight != null &&
                                            !(exercise.equipment ==
                                                    EquipmentType.bodyweight &&
                                                startingWeight == 0)) ...[
                                          const SizedBox(height: 2),
                                          Text(
                                            'Starting ${loadSummary(exercise, startingWeight)}',
                                            style: theme.textTheme.labelSmall
                                                ?.copyWith(
                                                  color:
                                                      scheme.onSurfaceVariant,
                                                  fontWeight: FontWeight.w600,
                                                ),
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                  PopupMenuButton<String>(
                                    tooltip: 'Exercise options',
                                    onOpened: () => FocusManager
                                        .instance
                                        .primaryFocus
                                        ?.unfocus(),
                                    onSelected: (value) {
                                      switch (value) {
                                        case 'edit':
                                          _openEditor(exercise);
                                        case 'archive':
                                          _toggleArchive(exercise);
                                        case 'reset':
                                          _resetProgress(exercise);
                                      }
                                    },
                                    itemBuilder: (context) => [
                                      const PopupMenuItem(
                                        value: 'edit',
                                        child: ListTile(
                                          contentPadding: EdgeInsets.zero,
                                          leading: Icon(
                                            PhosphorIconsRegular.pencilSimple,
                                          ),
                                          title: Text('Edit exercise'),
                                        ),
                                      ),
                                      PopupMenuItem(
                                        value: 'archive',
                                        child: ListTile(
                                          contentPadding: EdgeInsets.zero,
                                          leading: Icon(
                                            exercise.archived
                                                ? PhosphorIconsRegular.tray
                                                : PhosphorIconsRegular.archive,
                                          ),
                                          title: Text(
                                            exercise.archived
                                                ? 'Restore'
                                                : 'Archive',
                                          ),
                                        ),
                                      ),
                                      const PopupMenuItem(
                                        value: 'reset',
                                        child: ListTile(
                                          contentPadding: EdgeInsets.zero,
                                          leading: Icon(
                                            PhosphorIconsRegular
                                                .arrowCounterClockwise,
                                          ),
                                          title: Text('Reset progression'),
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  );
                }
                return Column(
                  children: [
                    if (muscles.length > 1)
                      SizedBox(
                        height: 46,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
                          itemCount: muscles.length + 1,
                          separatorBuilder: (_, _) => const SizedBox(width: 8),
                          itemBuilder: (context, index) {
                            final muscle = index == 0
                                ? null
                                : muscles[index - 1];
                            return ConstrainedBox(
                              constraints: const BoxConstraints(minHeight: 40),
                              child: ChoiceChip(
                                label: Text(muscle ?? 'All muscles'),
                                selected: activeMuscle == muscle,
                                visualDensity: VisualDensity.compact,
                                onSelected: (selected) {
                                  Haptics.tap();
                                  setState(
                                    () => _muscleFilter = selected
                                        ? muscle
                                        : null,
                                  );
                                },
                              ),
                            );
                          },
                        ),
                      ),
                    Expanded(child: content),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
