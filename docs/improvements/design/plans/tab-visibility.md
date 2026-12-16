# Fix: A tapped filter chip can remain half off-screen

> Follow the steps in order. Run every check. If anything in "STOP if"
> happens, stop and report instead of improvising.

- **Link**: https://flutterpro.design/details/md/tab-visibility
- **Needs new dependency**: none

## Why

In a tab bar, when the user taps a tab that is only half visible, it should scroll fully into view.

The folder chips, equipment filters, and progress metric pills are custom horizontal selectors. They update selection but never scroll the selected item into view, so a tapped chip can stay partially hidden.

## Where

```dart
// lib/ui/routines_screen.dart:251 — current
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
            materialTapTargetSize: MaterialTapTargetSize.padded,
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
```

```dart
// lib/ui/exercise_library_screen.dart:139 — current
SingleChildScrollView(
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
          constraints: const BoxConstraints(minHeight: 44),
          child: ChoiceChip(
            label: Text(
              filter == null ? 'All' : equipmentLabel(filter),
            ),
            selected: _equipmentFilter == filter,
            materialTapTargetSize: MaterialTapTargetSize.padded,
            onSelected: (selected) {
              setState(
                () => _equipmentFilter = selected ? filter : null,
              );
            },
          ),
        ),
        const SizedBox(width: 8),
      ],
    ],
  ),
),
```

```dart
// lib/ui/progress_screen.dart:1011 — current
child: SingleChildScrollView(
  scrollDirection: Axis.horizontal,
  child: Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      for (
        var pillIndex = 0;
        pillIndex < _ProgressMetric.values.length;
        pillIndex++
      ) ...[
        if (pillIndex > 0) const SizedBox(width: 4),
        Semantics(
          button: true,
          selected: _ProgressMetric.values[pillIndex] == metric,
          label: _ProgressMetric.values[pillIndex].label,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () {
              Haptics.tap();
              widget.onMetricChanged(
                _ProgressMetric.values[pillIndex],
              );
            },
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 160),
              curve: Curves.easeOutCubic,
              constraints: const BoxConstraints(minHeight: 44),
              alignment: Alignment.center,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              decoration: BoxDecoration(
                color: _ProgressMetric.values[pillIndex] == metric
                    ? scheme.secondary
                    : Colors.transparent,
                borderRadius: BorderRadius.circular(9),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    _ProgressMetric.values[pillIndex].icon,
                    size: 14,
                    color:
                        _ProgressMetric.values[pillIndex] ==
                            metric
                        ? scheme.onSecondary
                        : scheme.onSurfaceVariant,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    _ProgressMetric.values[pillIndex].shortLabel,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color:
                          _ProgressMetric.values[pillIndex] ==
                              metric
                          ? scheme.onSecondary
                          : scheme.onSurfaceVariant,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0,
                      fontSize: 11,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    ],
  ),
),
```

## The fix

Give every custom tab a stable `GlobalKey`, then call `Scrollable.ensureVisible` on the tapped tab after selection. Use the same 200 ms `easeInOut` motion as the active-workout exercise strip.

### Routines folder chips

Add this state and helper to `_RoutinesScreenState`:

```dart
final Map<String, GlobalKey> _folderTabKeys = <String, GlobalKey>{};

String _folderTabKey(String? folder) => folder ?? '__all__';

void _scrollFolderTabIntoView(String? folder) {
  final context = _folderTabKeys[_folderTabKey(folder)]?.currentContext;
  if (context == null) return;
  Scrollable.ensureVisible(
    context,
    alignment: 0.5,
    duration: const Duration(milliseconds: 200),
    curve: Curves.easeInOut,
  );
}
```

Attach a key to each `ConstrainedBox` and scroll after the tap:

```dart
// target
ConstrainedBox(
  key: _folderTabKeys.putIfAbsent(
    _folderTabKey(folder),
    () => GlobalKey(),
  ),
  constraints: const BoxConstraints(minHeight: 44),
  child: ChoiceChip(
    // ...
    onSelected: (_) {
      Haptics.tap();
      setState(() => _selectedFolder = folder);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _scrollFolderTabIntoView(folder);
      });
    },
  ),
),
```

### Exercise-library equipment filters

Add this state and helper to `_ExerciseLibraryScreenState`:

```dart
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
```

Attach a key to each `ConstrainedBox` and scroll after selection:

```dart
// target
ConstrainedBox(
  key: _filterTabKeys.putIfAbsent(
    _filterTabKey(filter),
    () => GlobalKey(),
  ),
  constraints: const BoxConstraints(minHeight: 44),
  child: ChoiceChip(
    // ...
    onSelected: (selected) {
      setState(
        () => _equipmentFilter = selected ? filter : null,
      );
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _scrollFilterTabIntoView(selected ? filter : null);
      });
    },
  ),
),
```

If the haptic-feedback plan is also applied, keep its `Haptics.tap()` before `setState`.

### Progress metric pills

Add keys and a helper to `_TrendCardState`:

```dart
late final List<GlobalKey> _metricKeys = List<GlobalKey>.generate(
  _ProgressMetric.values.length,
  (_) => GlobalKey(),
);

void _scrollToMetric(_ProgressMetric metric) {
  final index = _ProgressMetric.values.indexOf(metric);
  if (index < 0) return;
  final context = _metricKeys[index].currentContext;
  if (context == null) return;
  Scrollable.ensureVisible(
    context,
    alignment: 0.5,
    duration: const Duration(milliseconds: 200),
    curve: Curves.easeInOut,
  );
}
```

In `didUpdateWidget`, scroll when the selected metric changes from outside the row:

```dart
@override
void didUpdateWidget(covariant _TrendCard oldWidget) {
  super.didUpdateWidget(oldWidget);
  if (oldWidget.metric != widget.metric ||
      !identical(oldWidget.points, widget.points)) {
    _touchedIndex = null;
  }
  if (oldWidget.metric != widget.metric) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _scrollToMetric(widget.metric);
    });
  }
}
```

Attach the key to each `Semantics` and scroll after a tap:

```dart
// target
Semantics(
  key: _metricKeys[pillIndex],
  button: true,
  selected: _ProgressMetric.values[pillIndex] == metric,
  label: _ProgressMetric.values[pillIndex].label,
  child: GestureDetector(
    behavior: HitTestBehavior.opaque,
    onTap: () {
      Haptics.tap();
      final selected = _ProgressMetric.values[pillIndex];
      widget.onMetricChanged(selected);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _scrollToMetric(selected);
      });
    },
    // ...
  ),
),
```

## Steps

1. In `lib/ui/routines_screen.dart`, add `_folderTabKeys`, `_folderTabKey`, and `_scrollFolderTabIntoView`; key each folder chip and call the helper after selection.
2. In `lib/ui/exercise_library_screen.dart`, add `_filterTabKeys`, `_filterTabKey`, and `_scrollFilterTabIntoView`; key each equipment chip and call the helper after selection.
3. In `lib/ui/progress_screen.dart`, add `_metricKeys` and `_scrollToMetric` to `_TrendCardState`; key each metric pill, scroll after taps, and scroll in `didUpdateWidget` when the metric changes.
4. Run `dart format lib/ui/routines_screen.dart lib/ui/exercise_library_screen.dart lib/ui/progress_screen.dart`.

## Check it

`dart analyze` exits clean. Then run:

```text
grep -c "Scrollable.ensureVisible(" lib/ui/routines_screen.dart
```

→ 1

```text
grep -c "Scrollable.ensureVisible(" lib/ui/exercise_library_screen.dart
```

→ 1

```text
grep -c "Scrollable.ensureVisible(" lib/ui/progress_screen.dart
```

→ 1

```text
grep -c "putIfAbsent(" lib/ui/routines_screen.dart
```

→ 1

```text
grep -c "putIfAbsent(" lib/ui/exercise_library_screen.dart
```

→ 1

```text
grep -c "key: _metricKeys\[pillIndex\]" lib/ui/progress_screen.dart
```

→ 1

## Don't touch

- Do not replace Material `TabBar` or `SegmentedButton`; those already handle visibility.
- Do not change chip styling, ordering, filtering, or selection state.
- Do not add scroll controllers; `Scrollable.ensureVisible` works with the existing horizontal scrollables.
- No new dependencies, refactors, renames, or cleanups beyond this fix.

## STOP if

- The code at any location in "Where" doesn't match the quoted excerpt.
- The fix seems to require touching something in "Don't touch".
- A check fails twice.

## When you're done

Tapped filter chips and metric pills now scroll fully into view instead of remaining half hidden. Open Routines with enough folders to overflow, the exercise library equipment filters, and the Progress metric row on a narrow phone to see the selected item center itself.
