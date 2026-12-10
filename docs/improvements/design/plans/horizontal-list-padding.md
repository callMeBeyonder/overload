# Fix: The exercise strip is clipped by the page's side padding

> Follow the steps in order. Run every check. If anything in "STOP if"
> happens, stop and report instead of improvising.

- **Link**: https://flutterpro.design/details/md/horizontal-list-padding
- **Needs new dependency**: none

## Why

The focus workout page scrolls vertically with 16px of horizontal padding. The horizontal exercise strip lives inside that padded scroll view, so it stops 16px short of each screen edge and its cards look clipped instead of sliding past. The strip should reach the edges and carry its own inner padding.

## Where

```dart
// lib/ui/active_workout_screen.dart:1450
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 26),
      children: [
        if (detail != null && detail.exercises.length > 1) ...[
          _ExerciseStrip(
```

The horizontal list inside the strip has no padding of its own:

```dart
// lib/ui/active_workout_screen.dart:2275 (after the ShaderMask plan, still the same ListView)
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: exercises.length,
        separatorBuilder: (_, _) => const SizedBox(width: 7),
```

## The fix

Make the page scroll view edge-to-edge horizontally, add the 16px back around each visual child, and give the strip its own horizontal padding.

### 1. Drop the page's horizontal padding

```dart
// target
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(0, 6, 0, 26),
```

### 2. Add a local padding helper

At the top of the same `build` method, before the `return ListView`, add:

```dart
    Widget padded(Widget child) => Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: child,
    );
```

### 3. Wrap every visual child except the strip and spacers

In the `children:` list, wrap each entry that paints content in `padded(...)`:

- `FocusProgressRow` (currently inside `Padding(horizontal: 2)`)
- `_DeloadBanner`
- `ReviewBanner`
- `AdjustmentBanner`
- `FocusHero`
- `FocusSetTable`
- `FocusEffortCard`
- `FocusSteppersCard`
- `PlateBreakdown` (currently inside `Padding(horizontal: 4)`)
- the `targetDiffers` container
- the notes container

Do not wrap `_ExerciseStrip` or the `SizedBox` spacers. For example:

```dart
// target
        padded(
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2),
            child: FocusProgressRow(
              done: _doneSets,
              total: _totalSets,
              elapsed: _elapsed,
            ),
          ),
        ),
```

```dart
// target
        const SizedBox(height: 12),
        padded(
          FocusHero(
            equipment: view.exercise.equipment,
            weight: set.targetWeight,
            reps: set.targetReps,
            rir: set.targetRir,
            atMaxLoad: targetAtMax,
            lastTimeLabel: lastTimeLabel,
            deltaLabel: deltaLabel,
            plateCue: plateCue,
            hasWarnings: hasWarnings,
            onWhy: () => unawaited(_showWhy()),
            onEditTarget: () => unawaited(_showTargetEditor()),
          ),
        ),
```

### 4. Give the strip its own padding

```dart
// target, lib/ui/active_workout_screen.dart:2277
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemCount: exercises.length,
        separatorBuilder: (_, _) => const SizedBox(width: 7),
```

If the ShaderMask plan is also applied, keep the `padding` line inside the same `ListView.separated`.

## Steps

1. Change the page `ListView` padding to `EdgeInsets.fromLTRB(0, 6, 0, 26)`.
2. Add the `padded` helper.
3. Wrap the listed children, leaving the strip and spacers unwrapped.
4. Add `padding: const EdgeInsets.symmetric(horizontal: 16)` to the strip's horizontal `ListView.separated`.
5. Run `dart format lib/ui/active_workout_screen.dart`.

## Check it

`dart analyze` exits clean. Then:

```
grep -c "padding: const EdgeInsets.fromLTRB(0, 6, 0, 26)" lib/ui/active_workout_screen.dart
```
→ 1

```
grep -c "Widget padded(Widget child)" lib/ui/active_workout_screen.dart
```
→ 1

```
grep -c "padding: const EdgeInsets.symmetric(horizontal: 16)" lib/ui/active_workout_screen.dart
```
→ at least 1 in `_ExerciseStrip`

## Don't touch

- Do not change the strip's card width, height, colors, or the `SizedBox(height: 62)`.
- Do not wrap the `SizedBox` spacers.
- No other screens have a horizontal list nested in a padded page scrollable.
- No other changes.

## STOP if

- The code at any location in "Where" doesn't match the quoted excerpt (the codebase moved on since this plan was written).
- The strip visually loses alignment with the page's other cards.
- A check fails twice.

## When you're done

The exercise strip now runs edge to edge and its cards scroll past the screen edge, while every other element keeps its 16px margin. Open an active workout with several exercises.
