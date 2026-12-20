import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/phosphor_icons.dart';

import '../core/format.dart';
import '../core/haptics.dart';
import '../domain/models.dart';
import '../state/providers.dart';
import 'exercise_editor_screen.dart';
import 'widgets/app_sheet.dart';
import 'widgets/bottom_insets.dart';
import 'widgets/common.dart';
import 'widgets/focus_controls.dart';
import 'widgets/skeleton.dart';

class RoutineEditorScreen extends ConsumerWidget {
  const RoutineEditorScreen({super.key, required this.routineId});

  final int routineId;

  Future<void> _rename(
    BuildContext context,
    WidgetRef ref,
    Routine routine,
  ) async {
    final result = await showDialog<({String name, String folder})>(
      context: context,
      builder: (_) => _RenameRoutineDialog(routine: routine),
    );
    if (result == null || !context.mounted) return;
    try {
      final repo = ref.read(repositoryProvider);
      await repo.renameRoutine(routine.id, result.name);
      final trimmed = result.folder.trim();
      await repo.setRoutineFolder(routineId, trimmed.isEmpty ? null : trimmed);
      if (!context.mounted) return;
      ref.read(routineVersionProvider.notifier).bump();
    } catch (error) {
      if (!context.mounted) return;
      showErrorSnackBar(
        context,
        SnackBar(content: Text('Could not rename routine: $error')),
      );
    }
  }

  Future<void> _delete(
    BuildContext context,
    WidgetRef ref,
    Routine routine,
  ) async {
    final confirmed = await confirmAction(
      context,
      title: 'Delete routine?',
      message:
          '“${routine.name}” will be removed. Workout history and exercise '
          'progression are kept.',
      confirmLabel: 'Delete',
      destructive: true,
    );
    if (!confirmed || !context.mounted) return;
    try {
      await ref.read(repositoryProvider).deleteRoutine(routine.id);
      if (!context.mounted) return;
      ref.read(routineVersionProvider.notifier).bump();
      Navigator.of(context).pop();
    } catch (error) {
      if (!context.mounted) return;
      showErrorSnackBar(
        context,
        SnackBar(content: Text('Could not delete routine: $error')),
      );
    }
  }

  Future<void> _addExercise(BuildContext context, WidgetRef ref) async {
    final existingIds =
        ref
            .read(routineDetailProvider(routineId))
            .value
            ?.exercises
            .map((view) => view.exercise.id)
            .toSet() ??
        <int>{};
    Haptics.light();
    final exerciseId = await Navigator.of(context).push<int>(
      _ExercisePickerSheet(excludeIds: existingIds).asAppSheetRoute<int>(),
    );
    if (exerciseId == null || !context.mounted) return;
    try {
      await ref
          .read(repositoryProvider)
          .addExerciseToRoutine(routineId, exerciseId);
      if (!context.mounted) return;
      ref.read(routineVersionProvider.notifier).bump();
    } catch (error) {
      if (!context.mounted) return;
      showErrorSnackBar(
        context,
        SnackBar(content: Text('Could not add exercise: $error')),
      );
    }
  }

  Future<void> _editExercise(
    BuildContext context,
    WidgetRef ref,
    RoutineExerciseView view,
  ) async {
    Haptics.light();
    final result = await Navigator.of(context).push<_RoutineExerciseEdit>(
      _RoutineExerciseSheet(view: view).asAppSheetRoute<_RoutineExerciseEdit>(),
    );
    if (result == null || !context.mounted) return;
    try {
      await ref
          .read(repositoryProvider)
          .updateRoutineExercise(
            view.routineExercise.id,
            sets: result.sets,
            repMin: result.repMin,
            repMax: result.repMax,
            restSeconds: result.restSeconds,
            supersetGroup: view.routineExercise.supersetGroup,
            autoWarmups: result.autoWarmups,
          );
      if (!context.mounted) return;
      ref.read(routineVersionProvider.notifier).bump();
    } catch (error) {
      if (!context.mounted) return;
      showErrorSnackBar(
        context,
        SnackBar(content: Text('Could not update exercise: $error')),
      );
    }
  }

  Future<void> _toggleSuperset(
    BuildContext context,
    WidgetRef ref,
    List<RoutineExerciseView> exercises,
    RoutineExerciseView view,
  ) async {
    final group = view.routineExercise.supersetGroup;
    final List<RoutineExerciseView> targets;
    final int? newGroup;
    if (group != null) {
      targets = exercises
          .where(
            (item) =>
                item.routineExercise.id == view.routineExercise.id ||
                item.routineExercise.supersetGroup == group,
          )
          .toList();
      newGroup = null;
    } else {
      final index = exercises.indexWhere(
        (item) => item.routineExercise.id == view.routineExercise.id,
      );
      if (index < 0 || index >= exercises.length - 1) return;
      targets = [view, exercises[index + 1]];
      newGroup = view.routineExercise.id;
    }
    try {
      final repo = ref.read(repositoryProvider);
      for (final target in targets) {
        await repo.updateRoutineExercise(
          target.routineExercise.id,
          sets: target.sets,
          repMin: target.repMin,
          repMax: target.repMax,
          restSeconds: target.restSeconds,
          supersetGroup: newGroup,
        );
      }
      if (!context.mounted) return;
      Haptics.light();
      ref.read(routineVersionProvider.notifier).bump();
    } catch (error) {
      if (!context.mounted) return;
      showErrorSnackBar(
        context,
        SnackBar(content: Text('Could not update exercise: $error')),
      );
    }
  }

  Future<void> _adjustSets(
    BuildContext context,
    WidgetRef ref,
    RoutineExerciseView view,
    int delta,
  ) async {
    final next = (view.sets + delta).clamp(1, 20);
    if (next == view.sets) return;
    Haptics.tap();
    try {
      await ref
          .read(repositoryProvider)
          .updateRoutineExercise(
            view.routineExercise.id,
            sets: next,
            repMin: view.repMin,
            repMax: view.repMax,
            restSeconds: view.routineExercise.restSeconds,
            supersetGroup: view.routineExercise.supersetGroup,
            autoWarmups: view.routineExercise.autoWarmups,
          );
      if (!context.mounted) return;
      ref.read(routineVersionProvider.notifier).bump();
    } catch (error) {
      if (!context.mounted) return;
      showErrorSnackBar(
        context,
        SnackBar(content: Text('Could not update sets: $error')),
      );
    }
  }

  Future<void> _move(
    BuildContext context,
    WidgetRef ref,
    RoutineExerciseView view,
    int delta,
  ) async {
    // Selection click for reorder moves (drag and Move up/down alike).
    Haptics.tap();
    try {
      await ref
          .read(repositoryProvider)
          .moveRoutineExercise(routineId, view.routineExercise.id, delta);
      if (!context.mounted) return;
      ref.read(routineVersionProvider.notifier).bump();
    } catch (error) {
      if (!context.mounted) return;
      showErrorSnackBar(
        context,
        SnackBar(content: Text('Could not reorder exercise: $error')),
      );
    }
  }

  Future<void> _remove(
    BuildContext context,
    WidgetRef ref,
    RoutineExerciseView view,
  ) async {
    final confirmed = await confirmAction(
      context,
      title: 'Remove exercise?',
      message:
          '${view.exercise.name} will be removed from this routine. '
          'Logged history stays intact.',
      confirmLabel: 'Remove',
      destructive: true,
    );
    if (!confirmed || !context.mounted) return;
    try {
      await ref
          .read(repositoryProvider)
          .removeRoutineExercise(view.routineExercise.id);
      if (!context.mounted) return;
      ref.read(routineVersionProvider.notifier).bump();
    } catch (error) {
      if (!context.mounted) return;
      showErrorSnackBar(
        context,
        SnackBar(content: Text('Could not remove exercise: $error')),
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final detail = ref.watch(routineDetailProvider(routineId));

    return Scaffold(
      appBar: AppBar(
        title: Text(detail.value?.routine.name ?? 'Routine'),
        actions: [
          if (detail.value != null)
            PopupMenuButton<String>(
              tooltip: 'Routine options',
              onSelected: (value) {
                final routine = detail.value!.routine;
                if (value == 'rename') {
                  _rename(context, ref, routine);
                } else if (value == 'delete') {
                  _delete(context, ref, routine);
                }
              },
              itemBuilder: (context) => const [
                PopupMenuItem(
                  value: 'rename',
                  child: ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(PhosphorIconsRegular.pencilSimple),
                    title: Text('Rename routine'),
                  ),
                ),
                PopupMenuItem(
                  value: 'delete',
                  child: ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(PhosphorIconsRegular.trash),
                    title: Text('Delete routine'),
                  ),
                ),
              ],
            ),
          const SizedBox(width: 4),
        ],
      ),
      floatingActionButton: detail.value == null
          ? null
          : FloatingActionButton.extended(
              onPressed: () => _addExercise(context, ref),
              icon: const Icon(PhosphorIconsRegular.plus),
              label: const Text('Add exercise'),
            ),
      body: detail.when(
        loading: () => const ScreenSkeleton(header: false, rows: 4),
        error: (error, _) => ErrorState(
          error: error,
          onRetry: () => ref.invalidate(routineDetailProvider(routineId)),
        ),
        data: (data) {
          if (data == null) {
            return const EmptyState(
              icon: PhosphorIconsRegular.listBullets,
              title: 'Routine not found',
              message: 'This routine has been deleted.',
            );
          }
          return RefreshIndicator(
            onRefresh: () async {
              Haptics.medium();
              ref.invalidate(routineDetailProvider(routineId));
              await ref.read(routineDetailProvider(routineId).future);
            },
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: EdgeInsets.fromLTRB(
                16,
                6,
                16,
                BottomPadding.of(context, minimum: 100),
              ),
              children: [
                _RoutineSummaryCard(detail: data),
                const SizedBox(height: 12),
                Card(
                  child: SwitchListTile(
                    secondary: const Icon(PhosphorIconsRegular.arrowsLeftRight),
                    title: const Text('In rotation'),
                    subtitle: Text(
                      data.routine.inRotation
                          ? 'Today cycles through routines marked In rotation.'
                          : 'Today skips this routine when picking the next '
                                'workout. It can still be started manually.',
                    ),
                    value: data.routine.inRotation,
                    onChanged: (value) async {
                      Haptics.tap();
                      final routine = data.routine;
                      try {
                        await ref
                            .read(repositoryProvider)
                            .setRoutineInRotation(routine.id, value);
                        ref.invalidate(routineDetailProvider(routineId));
                        ref.invalidate(routinesProvider);
                        ref.invalidate(todayProvider);
                        if (!context.mounted) return;
                        showAppSnackBar(
                          context,
                          SnackBar(
                            content: Text(
                              value
                                  ? '${routine.name} back in rotation'
                                  : '${routine.name} removed from rotation',
                            ),
                          ),
                        );
                      } catch (error) {
                        if (!context.mounted) return;
                        showErrorSnackBar(
                          context,
                          SnackBar(
                            content: Text('Could not update rotation: $error'),
                          ),
                        );
                      }
                    },
                  ),
                ),
                const SizedBox(height: 12),
                if (data.exercises.isEmpty)
                  EmptyState(
                    icon: PhosphorIconsRegular.listPlus,
                    title: 'This routine is empty',
                    message:
                        'Add a few exercises. Each one gets its own sets, rep '
                        'range and rest timer.',
                    action: FilledButton.icon(
                      onPressed: () => _addExercise(context, ref),
                      icon: const Icon(PhosphorIconsRegular.plus),
                      label: const Text('Add exercise'),
                    ),
                  )
                else ...[
                  ReorderableListView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    buildDefaultDragHandles: false,
                    padding: EdgeInsets.zero,
                    itemCount: data.exercises.length,
                    onReorderItem: (oldIndex, newIndex) {
                      final delta = newIndex - oldIndex;
                      if (delta == 0) return;
                      _move(context, ref, data.exercises[oldIndex], delta);
                    },
                    itemBuilder: (context, index) {
                      final view = data.exercises[index];
                      return Padding(
                        key: ValueKey(view.routineExercise.id),
                        padding: EdgeInsets.only(
                          bottom: index == data.exercises.length - 1 ? 0 : 8,
                        ),
                        child: ReorderableDelayedDragStartListener(
                          index: index,
                          child: _RoutineExerciseCard(
                            index: index,
                            total: data.exercises.length,
                            view: view,
                            onTap: () => _editExercise(context, ref, view),
                            onMoveUp: index == 0
                                ? null
                                : () => _move(context, ref, view, -1),
                            onMoveDown: index == data.exercises.length - 1
                                ? null
                                : () => _move(context, ref, view, 1),
                            onRemove: () => _remove(context, ref, view),
                            onAdjustSets: (delta) =>
                                _adjustSets(context, ref, view, delta),
                            onToggleSuperset: () => _toggleSuperset(
                              context,
                              ref,
                              data.exercises,
                              view,
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Tap an exercise to change its sets, rep range or rest. '
                    'Drag the number handle to reorder, or use the menu to '
                    'remove it.',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                      height: 1.4,
                    ),
                  ),
                ],
              ],
            ),
          );
        },
      ),
    );
  }
}

class _RenameRoutineDialog extends StatefulWidget {
  const _RenameRoutineDialog({required this.routine});

  final Routine routine;

  @override
  State<_RenameRoutineDialog> createState() => _RenameRoutineDialogState();
}

class _RenameRoutineDialogState extends State<_RenameRoutineDialog> {
  late final TextEditingController _name;
  late final TextEditingController _folder;

  @override
  void initState() {
    super.initState();
    _name = TextEditingController(text: widget.routine.name);
    _folder = TextEditingController(text: widget.routine.folder ?? '');
  }

  @override
  void dispose() {
    _name.dispose();
    _folder.dispose();
    super.dispose();
  }

  void _submit() {
    final name = _name.text.trim();
    if (name.isEmpty) return;
    Haptics.tap();
    Navigator.pop(context, (name: name, folder: _folder.text.trim()));
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Rename routine'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _name,
            autofocus: true,
            textCapitalization: TextCapitalization.sentences,
            keyboardType: TextInputType.name,
            textInputAction: TextInputAction.next,
            decoration: const InputDecoration(hintText: 'Routine name'),
            onSubmitted: (_) => FocusScope.of(context).nextFocus(),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _folder,
            textCapitalization: TextCapitalization.sentences,
            keyboardType: TextInputType.name,
            autocorrect: false,
            textInputAction: TextInputAction.done,
            decoration: const InputDecoration(labelText: 'Folder (optional)'),
            onSubmitted: (_) => _submit(),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(onPressed: _submit, child: const Text('Save')),
      ],
    );
  }
}

class _RoutineSummaryCard extends StatelessWidget {
  const _RoutineSummaryCard({required this.detail});

  final RoutineDetail detail;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final exerciseCount = detail.exercises.length;
    final totalSets = detail.totalSets;
    final restSeconds = detail.exercises.fold<int>(
      0,
      (sum, item) => sum + (item.effectiveRestSeconds * item.sets),
    );
    final estimatedMinutes = totalSets == 0
        ? 0
        : ((totalSets * 45 + restSeconds) / 60).round();

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: calmCardDecoration(theme),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: scheme.surfaceContainerLowest,
              border: Border.all(color: scheme.outlineVariant),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(
              PhosphorIconsRegular.listBullets,
              color: scheme.onSurface,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '$exerciseCount exercises · $totalSets sets',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  totalSets == 0
                      ? 'Add exercises to shape this session.'
                      : 'About $estimatedMinutes min including rest',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                    fontWeight: FontWeight.w600,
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

class _RoutineExerciseCard extends StatelessWidget {
  const _RoutineExerciseCard({
    required this.index,
    required this.total,
    required this.view,
    required this.onTap,
    required this.onMoveUp,
    required this.onMoveDown,
    required this.onRemove,
    required this.onAdjustSets,
    required this.onToggleSuperset,
  });

  final int index;
  final int total;
  final RoutineExerciseView view;
  final VoidCallback onTap;
  final VoidCallback? onMoveUp;
  final VoidCallback? onMoveDown;
  final VoidCallback onRemove;
  final ValueChanged<int> onAdjustSets;
  final VoidCallback onToggleSuperset;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 4, 12),
          child: Row(
            children: [
              // Index badge doubles as the drag handle: long-press drag on
              // the card already worked, but nothing showed it. Immediate
              // drag from the handle (plus the menu's Move up/down as the
              // accessible alternative) makes reordering discoverable.
              ReorderableDragStartListener(
                index: index,
                child: Tooltip(
                  message: 'Drag to reorder',
                  child: Container(
                    width: 40,
                    height: 44,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: scheme.surfaceContainerLowest,
                      border: Border.all(color: scheme.outlineVariant),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          '${index + 1}',
                          style: theme.textTheme.labelLarge?.copyWith(
                            fontWeight: FontWeight.w800,
                            color: scheme.onSurfaceVariant,
                            height: 1.1,
                          ),
                        ),
                        Icon(
                          Icons.drag_handle,
                          size: 13,
                          color: scheme.onSurfaceVariant,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            view.exercise.name,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                              fontSize: 15,
                            ),
                          ),
                        ),
                        if (view.routineExercise.supersetGroup != null) ...[
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: scheme.primaryContainer,
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  PhosphorIconsRegular.link,
                                  size: 11,
                                  color: scheme.onPrimaryContainer,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  'Superset',
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    color: scheme.onPrimaryContainer,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${setsRepsLabel(view.sets, view.repMin, view.repMax)} · '
                      'rest ${restLabel(view.effectiveRestSeconds)} · '
                      '${equipmentLabel(view.exercise.equipment)}',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Row(
                      children: [
                        _InlineStepButton(
                          icon: PhosphorIconsRegular.minus,
                          tooltip: 'Fewer sets',
                          onPressed: view.sets > 1
                              ? () => onAdjustSets(-1)
                              : null,
                        ),
                        Semantics(
                          label: '${view.sets} sets',
                          excludeSemantics: true,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 4),
                            child: Text(
                              '${view.sets} ${view.sets == 1 ? 'set' : 'sets'}',
                              style: theme.textTheme.labelMedium?.copyWith(
                                fontWeight: FontWeight.w700,
                                color: scheme.onSurfaceVariant,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          ),
                        ),
                        _InlineStepButton(
                          icon: PhosphorIconsRegular.plus,
                          tooltip: 'More sets',
                          onPressed: view.sets < 20
                              ? () => onAdjustSets(1)
                              : null,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              PopupMenuButton<String>(
                tooltip: 'Exercise options',
                onSelected: (value) {
                  switch (value) {
                    case 'edit':
                      onTap();
                    case 'up':
                      onMoveUp?.call();
                    case 'down':
                      onMoveDown?.call();
                    case 'superset':
                      onToggleSuperset();
                    case 'remove':
                      onRemove();
                  }
                },
                itemBuilder: (context) => [
                  const PopupMenuItem(
                    value: 'edit',
                    child: ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(PhosphorIconsRegular.slidersHorizontal),
                      title: Text('Sets & reps'),
                    ),
                  ),
                  PopupMenuItem(
                    value: 'up',
                    enabled: onMoveUp != null,
                    child: const ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(PhosphorIconsRegular.arrowUp),
                      title: Text('Move up'),
                    ),
                  ),
                  PopupMenuItem(
                    value: 'down',
                    enabled: onMoveDown != null,
                    child: const ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(PhosphorIconsRegular.arrowDown),
                      title: Text('Move down'),
                    ),
                  ),
                  PopupMenuItem(
                    value: 'superset',
                    enabled:
                        view.routineExercise.supersetGroup != null ||
                        index < total - 1,
                    child: ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(PhosphorIconsRegular.link),
                      title: Text(
                        view.routineExercise.supersetGroup != null
                            ? 'Remove superset'
                            : 'Superset with next',
                      ),
                    ),
                  ),
                  const PopupMenuItem(
                    value: 'remove',
                    child: ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(PhosphorIconsRegular.minusCircle),
                      title: Text('Remove from routine'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

typedef _RoutineExerciseEdit = ({
  int sets,
  int repMin,
  int repMax,
  int restSeconds,
  bool autoWarmups,
});

class _InlineStepButton extends StatelessWidget {
  const _InlineStepButton({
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
      onPressed: onPressed,
      tooltip: tooltip,
      icon: Icon(icon, size: 16),
      constraints: const BoxConstraints.tightFor(width: 44, height: 44),
      padding: EdgeInsets.zero,
      visualDensity: VisualDensity.compact,
      style: IconButton.styleFrom(
        foregroundColor: scheme.onSurface,
        disabledForegroundColor: scheme.onSurfaceVariant.withValues(
          alpha: 0.35,
        ),
        backgroundColor: scheme.surfaceContainerHighest.withValues(alpha: 0.6),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8),
          side: BorderSide(color: scheme.outlineVariant),
        ),
      ),
    );
  }
}

class _RoutineExerciseSheet extends StatefulWidget {
  const _RoutineExerciseSheet({required this.view});

  final RoutineExerciseView view;

  @override
  State<_RoutineExerciseSheet> createState() => _RoutineExerciseSheetState();
}

class _RoutineExerciseSheetState extends State<_RoutineExerciseSheet> {
  late final TextEditingController _sets;
  late final TextEditingController _repMin;
  late final TextEditingController _repMax;
  late final TextEditingController _rest;
  late bool _autoWarmups;
  String? _error;

  @override
  void initState() {
    super.initState();
    final item = widget.view.routineExercise;
    _sets = TextEditingController(text: '${item.sets}');
    _repMin = TextEditingController(text: '${item.repMin}');
    _repMax = TextEditingController(text: '${item.repMax}');
    _rest = TextEditingController(text: '${item.restSeconds}');
    _autoWarmups = item.autoWarmups;
  }

  @override
  void dispose() {
    _sets.dispose();
    _repMin.dispose();
    _repMax.dispose();
    _rest.dispose();
    super.dispose();
  }

  void _save() {
    final sets = int.tryParse(_sets.text.trim());
    final repMin = int.tryParse(_repMin.text.trim());
    final repMax = int.tryParse(_repMax.text.trim());
    final rest = int.tryParse(_rest.text.trim());
    if (sets == null || sets < 1 || sets > 20) {
      setState(() => _error = 'Sets must be between 1 and 20.');
      return;
    }
    if (repMin == null || repMin < 1 || repMin > 100) {
      setState(() => _error = 'Rep minimum must be between 1 and 100.');
      return;
    }
    if (repMax == null || repMax < repMin || repMax > 100) {
      setState(() => _error = 'Rep maximum must be at least the minimum.');
      return;
    }
    if (rest == null || rest < 0 || rest > 900) {
      setState(() => _error = 'Rest must be between 0 and 900 seconds.');
      return;
    }
    Haptics.medium();
    Navigator.pop(context, (
      sets: sets,
      repMin: repMin,
      repMax: repMax,
      restSeconds: rest,
      autoWarmups: _autoWarmups,
    ));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 4,
        bottom: 20 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: SingleChildScrollView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: EdgeInsets.only(bottom: BottomPadding.of(context)),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Sets & reps',
              style: theme.textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              widget.view.exercise.name,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 18),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _sets,
                    keyboardType: TextInputType.number,
                    textInputAction: TextInputAction.next,
                    decoration: const InputDecoration(
                      labelText: 'Sets',
                      helperText: 'Working sets',
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextField(
                    controller: _rest,
                    keyboardType: TextInputType.number,
                    textInputAction: TextInputAction.next,
                    decoration: InputDecoration(
                      labelText: 'Rest (sec)',
                      helperText:
                          widget.view.routineExercise.suggestedRestSeconds ==
                              null
                          ? '0 = no timer'
                          : 'Suggested from your rests: '
                                '${restLabel(widget.view.routineExercise.suggestedRestSeconds!)}',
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
                    decoration: const InputDecoration(labelText: 'Rep min'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextField(
                    controller: _repMax,
                    keyboardType: TextInputType.number,
                    textInputAction: TextInputAction.done,
                    onSubmitted: (_) => _save(),
                    decoration: const InputDecoration(labelText: 'Rep max'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              'Equal min and max means fixed reps. Top of the range triggers '
              'more load; at equipment max, reps keep climbing.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                for (final seconds in [60, 90, 120, 150, 180])
                  ActionChip(
                    label: Text(restLabel(seconds)),
                    onPressed: () {
                      _rest.text = '$seconds';
                      setState(() => _error = null);
                    },
                  ),
              ],
            ),
            const SizedBox(height: 12),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Warm-up sets'),
              subtitle: const Text('Auto-generate a ramp before this exercise'),
              value: _autoWarmups,
              onChanged: (value) => setState(() => _autoWarmups = value),
            ),
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(
                _error!,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.error,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
            const SizedBox(height: 18),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: _save,
                icon: const Icon(PhosphorIconsRegular.check),
                label: const Text('Save'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ExercisePickerSheet extends ConsumerStatefulWidget {
  const _ExercisePickerSheet({required this.excludeIds});

  final Set<int> excludeIds;

  @override
  ConsumerState<_ExercisePickerSheet> createState() =>
      _ExercisePickerSheetState();
}

class _ExercisePickerSheetState extends ConsumerState<_ExercisePickerSheet> {
  final TextEditingController _search = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _createExercise() async {
    final id = await Navigator.of(context).push<int>(
      MaterialPageRoute(builder: (_) => const ExerciseEditorScreen()),
    );
    if (!mounted) return;
    if (id != null) Navigator.pop(context, id);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final exercises = ref.watch(exercisesProvider);
    return FractionallySizedBox(
      heightFactor: 0.88,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Add exercise',
              style: theme.textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _search,
              decoration: const InputDecoration(
                hintText: 'Search exercises',
                prefixIcon: Icon(PhosphorIconsRegular.magnifyingGlass),
              ),
              onChanged: (value) => setState(() => _query = value),
            ),
            const SizedBox(height: 12),
            Expanded(
              child: exercises.when(
                loading: () => const ScreenSkeleton(header: false, rows: 5),
                error: (error, _) => ErrorState(
                  error: error,
                  onRetry: () => ref.invalidate(exercisesProvider),
                ),
                data: (items) {
                  final available = items
                      .where((item) => !widget.excludeIds.contains(item.id))
                      .toList();
                  final allAdded = items.isNotEmpty && available.isEmpty;
                  final query = _query.trim().toLowerCase();
                  final filtered = query.isEmpty
                      ? available
                      : available
                            .where(
                              (item) =>
                                  item.name.toLowerCase().contains(query) ||
                                  item.muscleGroup.toLowerCase().contains(
                                    query,
                                  ),
                            )
                            .toList();
                  if (filtered.isEmpty) {
                    return EmptyState(
                      icon: allAdded
                          ? PhosphorIconsRegular.listChecks
                          : PhosphorIconsRegular.magnifyingGlass,
                      title: allAdded
                          ? 'All exercises added'
                          : 'No matching exercises',
                      message: allAdded
                          ? 'Every exercise is already in this routine. '
                                'Create a new exercise to add more.'
                          : 'Try another search, or create a new exercise.',
                      action: FilledButton.icon(
                        onPressed: _createExercise,
                        icon: const Icon(PhosphorIconsRegular.plus),
                        label: const Text('Create exercise'),
                      ),
                    );
                  }
                  return ListView.separated(
                    keyboardDismissBehavior:
                        ScrollViewKeyboardDismissBehavior.onDrag,
                    padding: EdgeInsets.only(bottom: BottomPadding.of(context)),
                    itemCount: filtered.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 6),
                    itemBuilder: (context, index) {
                      final exercise = filtered[index];
                      return ListTile(
                        tileColor: theme.colorScheme.surfaceContainer,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                        leading: EquipmentGlyph(equipment: exercise.equipment),
                        title: Text(
                          exercise.name,
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                            fontSize: 15,
                          ),
                        ),
                        subtitle: Text(
                          '${equipmentLabel(exercise.equipment)} · '
                          '${setsRepsLabel(exercise.defaultSets, exercise.repMin, exercise.repMax)} · '
                          'rest ${restLabel(exercise.restSeconds)}',
                        ),
                        trailing: Icon(
                          PhosphorIconsRegular.plusCircle,
                          color: theme.colorScheme.primary,
                        ),
                        onTap: () => Navigator.pop(context, exercise.id),
                      );
                    },
                  );
                },
              ),
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: _createExercise,
                icon: const Icon(PhosphorIconsRegular.plus),
                label: const Text('Create new exercise'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
