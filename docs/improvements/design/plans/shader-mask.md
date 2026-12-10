# Fix: The horizontal exercise strip gives no hint that it scrolls

> Follow the steps in order. Run every check. If anything in "STOP if"
> happens, stop and report instead of improvising.

- **Link**: https://flutterpro.design/details/md/shader-mask
- **Needs new dependency**: none

## Why

During a workout the exercise strip at the top of the focus screen is a horizontal list, but its edge is a hard cut. When the next exercise card is only partly visible, or the row happens to fit exactly, nothing tells the user they can swipe. A soft fade at the edges makes the list read as scrollable without adding a control.

## Where

There is exactly one horizontal scrollable in the app.

```dart
// lib/ui/active_workout_screen.dart:2272
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return SizedBox(
      height: 62,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: exercises.length,
        separatorBuilder: (_, _) => const SizedBox(width: 7),
        itemBuilder: (context, index) {
```

The list closes at the end of the same `build`:

```dart
// lib/ui/active_workout_screen.dart:2345
          );
        },
      ),
    );
  }
}
```

## The fix

Wrap the list in a `ShaderMask` with a left-to-right gradient, keeping the list itself unchanged. The mask is alpha-only, so it works in light and dark mode.

### Target opening

```dart
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return SizedBox(
      height: 62,
      child: ShaderMask(
        shaderCallback: (Rect bounds) {
          return const LinearGradient(
            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
            colors: [
              Colors.transparent,
              Colors.white,
              Colors.white,
              Colors.transparent,
            ],
            stops: [0.0, 0.06, 0.94, 1.0],
          ).createShader(bounds);
        },
        blendMode: BlendMode.dstIn,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          itemCount: exercises.length,
          separatorBuilder: (_, _) => const SizedBox(width: 7),
          itemBuilder: (context, index) {
```

### Target closing

The `itemBuilder` body and every card stay exactly as they are. Add one closing parenthesis for the `ShaderMask` after the `ListView.separated` closes:

```dart
// lib/ui/active_workout_screen.dart:2345 (target)
          );
        },
        ),
      ),
    );
  }
}
```

After the edit, run `dart format lib/ui/active_workout_screen.dart`; the formatter fixes the indentation of the existing list contents.

## Steps

1. In `lib/ui/active_workout_screen.dart`, inside `_ExerciseStrip.build`, replace the opening shown in "Where" with the opening shown in "Target opening".
2. Add the extra closing `),` after the `ListView.separated` closes, as shown in "Target closing".
3. Run `dart format lib/ui/active_workout_screen.dart`.

## Check it

`dart analyze` exits clean. Then:

```
grep -c "ShaderMask" lib/ui/active_workout_screen.dart
```
→ 1

```
grep -c "blendMode: BlendMode.dstIn" lib/ui/active_workout_screen.dart
```
→ 1

## Don't touch

- The padding around the strip is handled by a separate horizontal-list plan; do not change it here.
- Do not add a reusable `Edgy` widget: there is only one horizontal list in the app.
- No new dependencies, refactors, or cleanups beyond the fix.

## STOP if

- The code at any location in "Where" doesn't match the quoted excerpt (the codebase moved on since this plan was written).
- The fix seems to require touching something in "Don't touch".
- A check fails twice.

## When you're done

The exercise strip now fades softly at both edges, so it looks swipeable even when the next card is only partly visible. Open an active workout with more than three exercises to see it.
