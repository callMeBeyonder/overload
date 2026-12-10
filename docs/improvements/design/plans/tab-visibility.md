# Fix: The selected exercise card can sit half off-screen in the strip

> Follow the steps in order. Run every check. If anything in "STOP if"
> happens, stop and report instead of improvising.

- **Link**: https://flutterpro.design/details/md/tab-visibility
- **Needs new dependency**: none

## Why

The exercise strip is a custom horizontal tab bar. When the user taps a card near the edge, or the current exercise changes from elsewhere in the workout, the selected card is not scrolled fully into view. On a narrow phone the active card can be half hidden, so the user loses the context they just selected.

## Where

```dart
// lib/ui/active_workout_screen.dart:2260
class _ExerciseStrip extends StatelessWidget {
  const _ExerciseStrip({
    required this.exercises,
    required this.currentExerciseId,
    required this.onSelect,
  });

  final List<SessionExerciseView> exercises;
  final int currentExerciseId;
  final ValueChanged<SessionExerciseView> onSelect;

  @override
  Widget build(BuildContext context) {
```

Inside the item builder:

```dart
// lib/ui/active_workout_screen.dart:2281
        itemBuilder: (context, index) {
          final exercise = exercises[index];
          final current = exercise.sessionExercise.id == currentExerciseId;
          final working = exercise.sets.where((set) => !set.isWarmup).toList();
          final done = working.where((set) => set.completed).length;
          return Semantics(
            button: true,
            selected: current,
            label: '${exercise.exercise.name}, $done of ${working.length} sets',
            child: InkWell(
              onTap: () => onSelect(exercise),
```

## The fix

Convert the strip to a stateful widget, give each card a `GlobalKey`, and call `Scrollable.ensureVisible` whenever the selected exercise changes.

### 1. Replace the class header and add the state

```dart
class _ExerciseStrip extends StatefulWidget {
  const _ExerciseStrip({
    required this.exercises,
    required this.currentExerciseId,
    required this.onSelect,
  });

  final List<SessionExerciseView> exercises;
  final int currentExerciseId;
  final ValueChanged<SessionExerciseView> onSelect;

  @override
  State<_ExerciseStrip> createState() => _ExerciseStripState();
}

class _ExerciseStripState extends State<_ExerciseStrip> {
  late final List<GlobalKey> _keys = List<GlobalKey>.generate(
    widget.exercises.length,
    (_) => GlobalKey(),
  );

  int get _selectedIndex => widget.exercises.indexWhere(
    (exercise) => exercise.sessionExercise.id == widget.currentExerciseId,
  );

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToSelected());
  }

  @override
  void didUpdateWidget(covariant _ExerciseStrip oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.currentExerciseId != widget.currentExerciseId) {
      _scrollToSelected();
    }
  }

  void _scrollToSelected() {
    final index = _selectedIndex;
    if (index < 0) return;
    final cardContext = _keys[index].currentContext;
    if (cardContext == null) return;
    Scrollable.ensureVisible(
      cardContext,
      alignment: 0.5,
      duration: const Duration(milliseconds: 200),
      curve: Curves.easeInOut,
    );
  }

  @override
  Widget build(BuildContext context) {
```

### 2. Use `widget.` inside the existing build

Every reference to `exercises`, `currentExerciseId`, and `onSelect` inside `build` becomes `widget.exercises`, `widget.currentExerciseId`, and `widget.onSelect`. Concretely in the item builder:

```dart
// target
        itemBuilder: (context, index) {
          final exercise = widget.exercises[index];
          final current =
              exercise.sessionExercise.id == widget.currentExerciseId;
          final working = exercise.sets.where((set) => !set.isWarmup).toList();
          final done = working.where((set) => set.completed).length;
          return Semantics(
            key: _keys[index],
            button: true,
            selected: current,
            label: '${exercise.exercise.name}, $done of ${working.length} sets',
            child: InkWell(
              onTap: () => widget.onSelect(exercise),
```

Everything else in the card stays unchanged.

## Steps

1. Replace the `_ExerciseStrip` class header with the `StatefulWidget` + `_ExerciseStripState` shown above.
2. Prefix `exercises`, `currentExerciseId`, and `onSelect` with `widget.` inside `build`.
3. Add `key: _keys[index]` to the `Semantics` returned by the item builder.
4. Run `dart format lib/ui/active_workout_screen.dart`.

## Check it

`dart analyze` exits clean. Then:

```
grep -c "class _ExerciseStrip extends StatefulWidget" lib/ui/active_workout_screen.dart
```
→ 1

```
grep -c "Scrollable.ensureVisible" lib/ui/active_workout_screen.dart
```
→ 1

```
grep -c "key: _keys\[index\]" lib/ui/active_workout_screen.dart
```
→ 1

## Don't touch

- Do not change the card layout, width, colors, or tap behavior.
- Do not add a `ScrollController`; `ensureVisible` finds the strip's scrollable.
- No other changes.

## STOP if

- The code at any location in "Where" doesn't match the quoted excerpt (the codebase moved on since this plan was written).
- A check fails twice.

## When you're done

Tapping an exercise card centers it in the strip, and switching exercises from anywhere in the workout brings the active card fully into view. Open a workout with at least four exercises and swipe the strip, then tap the last card.
