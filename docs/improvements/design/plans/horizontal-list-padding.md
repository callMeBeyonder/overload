# Fix: Recovery chips and folder filters stop short of the screen edge

> Follow the steps in order. Run every check. If anything in "STOP if"
> happens, stop and report instead of improvising.

- **Link**: https://flutterpro.design/details/md/horizontal-list-padding
- **Needs new dependency**: none

## Why

When the page's scrollable has horizontal padding, horizontal lists inside get clipped at the edges instead of sliding past them. The list should reach the edges and carry its own padding.

Today's recovery strip and Routines' folder-filter row are direct children of horizontally padded page lists. Their first and last chips stop at the page padding line instead of sliding naturally to the screen edge.

## Where

```dart
// lib/ui/today_screen.dart:218 — current
ListView(
  physics: const AlwaysScrollableScrollPhysics(),
  padding: EdgeInsets.fromLTRB(
    16,
    8,
    16,
    BottomPadding.of(context, minimum: 30),
  ),
  children: [
    _DashboardHeader(subtitle: subtitle),
    if (block != null) ...[
      const SizedBox(height: 10),
      Align(
        alignment: Alignment.centerLeft,
        child: BlockPill(block: block),
      ),
    ],
    _RecoveryStrip(lastTrained: muscleLastTrained),
    const SizedBox(height: 18),
    _WeekCard(history: history, streakWeeks: streakWeeks),
    const _WeeklyRecapCard(),
    const SizedBox(height: 20),
    if (data.unfinished != null)
      _ResumeCard(
        session: data.unfinished!,
        routineName: data.unfinishedRoutineName,
        setsDone: data.unfinishedSetsDone ?? 0,
        setsTotal: data.unfinishedSetsTotal ?? 0,
        busy: _busy,
        onResume: () => _resumeWorkout(data.unfinished!),
        onDiscard: () => _discardWorkout(data.unfinished!),
      )
    else if (previewLoading)
      const _PreviewLoadingCard()
    else if (preview != null)
      _NextWorkoutCard(
        preview: preview,
        busy: _busy,
        inventory: inventory,
        onChange: () => _changeRoutine(preview!.routine.id),
        onStart: () => _startWorkout(preview!),
      )
    else
      _NoRoutinesCard(
        onManageRoutines: widget.onManageRoutines,
      ),
    if (data.last != null) ...[
      const SectionHeader(title: 'Last workout'),
      _LastWorkoutCard(summary: data.last!),
    ],
    const SizedBox(height: 22),
    const _ProgressionTip(),
  ],
),
```

```dart
// lib/ui/today_screen.dart:424 — current
child: SingleChildScrollView(
  scrollDirection: Axis.horizontal,
  child: Row(
    children: [
      for (var index = 0; index < entries.length; index++) ...[
        if (index > 0) const SizedBox(width: 8),
        _RecoveryChip(
          label: entries[index].key,
          pct: _recoveryPct(entries[index].value, now),
        ),
      ],
    ],
  ),
),
```

```dart
// lib/ui/routines_screen.dart:219 — current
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
                  () => _programsOnly = selection.first == 'programs',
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
```

## The fix

Drop horizontal padding from each page `ListView`, add a local `padded` helper, and wrap every visual child except the horizontal strip and spacers. Give the horizontal strip its own 16 px padding so it reaches the screen edge while its content stays aligned.

This is the same pattern already used by `ActiveWorkoutScreen` in `lib/ui/active_workout_screen.dart:1875`.

### Today

Add this helper inside the `data:` builder, before `return RefreshIndicator`:

```dart
Widget padded(Widget child) => Padding(
  padding: const EdgeInsets.symmetric(horizontal: 16),
  child: child,
);
```

Change the page list padding to:

```dart
padding: EdgeInsets.fromLTRB(
  0,
  8,
  0,
  BottomPadding.of(context, minimum: 30),
),
```

Wrap these children in `padded(...)`:

- `_DashboardHeader`
- the block `Align`
- `_WeekCard`
- `_WeeklyRecapCard`
- the selected workout card (`_ResumeCard`, `_PreviewLoadingCard`, `_NextWorkoutCard`, or `_NoRoutinesCard`)
- `SectionHeader(title: 'Last workout')`
- `_LastWorkoutCard`
- `_ProgressionTip`

Leave `_RecoveryStrip` and all `SizedBox` spacers unwrapped. The resulting shape is:

```dart
children: [
  padded(_DashboardHeader(subtitle: subtitle)),
  if (block != null) ...[
    const SizedBox(height: 10),
    padded(
      Align(
        alignment: Alignment.centerLeft,
        child: BlockPill(block: block),
      ),
    ),
  ],
  _RecoveryStrip(lastTrained: muscleLastTrained),
  const SizedBox(height: 18),
  padded(_WeekCard(history: history, streakWeeks: streakWeeks)),
  padded(const _WeeklyRecapCard()),
  const SizedBox(height: 20),
  // The existing if/else workout-card chain stays the same, but each
  // returned card is wrapped in padded(...).
  if (data.last != null) ...[
    padded(const SectionHeader(title: 'Last workout')),
    padded(_LastWorkoutCard(summary: data.last!)),
  ],
  const SizedBox(height: 22),
  padded(const _ProgressionTip()),
],
```

Add the strip's own padding:

```dart
// target — lib/ui/today_screen.dart, _RecoveryStrip
child: SingleChildScrollView(
  scrollDirection: Axis.horizontal,
  padding: const EdgeInsets.symmetric(horizontal: 16),
  child: Row(
    // unchanged
  ),
),
```

### Routines

Add the same `padded` helper inside the `data:` builder, before `return RefreshIndicator`:

```dart
Widget padded(Widget child) => Padding(
  padding: const EdgeInsets.symmetric(horizontal: 16),
  child: child,
);
```

Change the page list padding to:

```dart
padding: const EdgeInsets.fromLTRB(0, 10, 0, 100),
```

Wrap these children in `padded(...)`:

- the search `ConstrainedBox`
- the programs `SegmentedButton` `Builder`
- `_Panel(title: 'Your routines', ...)`
- the `Row` that titles `Programs`
- every program `Container`
- the final explanatory `Padding`/`Text`

Leave the folder `SingleChildScrollView` and all `SizedBox` spacers unwrapped. Add the strip's own padding:

```dart
// target — lib/ui/routines_screen.dart
SingleChildScrollView(
  scrollDirection: Axis.horizontal,
  padding: const EdgeInsets.symmetric(horizontal: 16),
  child: Row(
    // unchanged
  ),
),
```

Keep the final note's existing 4 px inset inside the new 16 px wrapper so its visual position does not change.

## Steps

1. In `lib/ui/today_screen.dart`, add the `padded` helper, change the main `ListView` to zero horizontal padding, wrap every listed non-strip child, and add 16 px horizontal padding to `_RecoveryStrip`'s `SingleChildScrollView`.
2. In `lib/ui/routines_screen.dart`, add the `padded` helper, change the main `ListView` to zero horizontal padding, wrap every listed non-strip child, and add 16 px horizontal padding to the folder-filter `SingleChildScrollView`.
3. Run `dart format lib/ui/today_screen.dart lib/ui/routines_screen.dart`.

## Check it

`dart analyze` exits clean. Then run:

```text
grep -c "Widget padded(Widget child)" lib/ui/today_screen.dart
```

→ 1

```text
grep -c "Widget padded(Widget child)" lib/ui/routines_screen.dart
```

→ 1

```text
grep -c "padding: const EdgeInsets.symmetric(horizontal: 16)" lib/ui/today_screen.dart
```

→ at least 1 in `_RecoveryStrip`

```text
grep -c "padding: const EdgeInsets.symmetric(horizontal: 16)" lib/ui/routines_screen.dart
```

→ at least 1 in the folder-filter row

```text
grep -c "padding: const EdgeInsets.fromLTRB(0, 10, 0, 100)" lib/ui/routines_screen.dart
```

→ 1

## Don't touch

- Do not change the empty-routines `ListView`; it contains no horizontal list.
- Do not change card-contained horizontal strips in History or Progress; they are intentionally inset components, not direct page-level lists.
- Do not change the active-workout exercise strip; it already follows this pattern.
- Do not change chip widths, card widths, spacing values, or selection behavior.
- No new dependencies, refactors, renames, or cleanups beyond this fix.

## STOP if

- The code at any location in "Where" doesn't match the quoted excerpt.
- The fix seems to require touching something in "Don't touch".
- A check fails twice.

## When you're done

Today's recovery chips and Routines' folder filters now slide all the way to the screen edge, while every other card keeps the same 16 px margin. Open Today with several recovery chips and Routines with enough folders to overflow, then scroll each row to either end.
