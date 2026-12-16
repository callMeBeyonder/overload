# Fix: The last item on full-screen lists can sit under the system navigation bar

> Follow the steps in order. Run every check. If anything in "STOP if"
> happens, stop and report instead of improvising.

- **Link**: https://flutterpro.design/details/md/safe-area-replacement
- **Needs new dependency**: none

## Why

The last item of scrollable lists gets obscured by the system navigation bar. Leave space as tall as that bar at the end of the list so the last item has a breathing room against the bar.

`ProgramDetailScreen`, full-screen `ProgressScreen`, and the routine picker sheet still use fixed bottom padding or `SafeArea`. On devices with a taller gesture/navigation area, the final row or card can be crowded or clipped.

## Where

```dart
// lib/ui/routines_screen.dart:686 — current
return Scaffold(
  appBar: AppBar(title: Text(program.displayName)),
  body: ListView(
    padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
    children: [
```

```dart
// lib/ui/progress_screen.dart:191 — current
loading: () => ListView(
  padding: const EdgeInsets.fromLTRB(16, 6, 16, 28),
  children: [
```

```dart
// lib/ui/progress_screen.dart:245 — current
return ListView(
  padding: const EdgeInsets.fromLTRB(16, 6, 16, 28),
  children: [
```

```dart
// lib/ui/progress_screen.dart:291 — current
child: ListView(
  physics: const AlwaysScrollableScrollPhysics(),
  padding: const EdgeInsets.fromLTRB(16, 6, 16, 28),
  children: [
```

```dart
// lib/ui/today_screen.dart:1568 — current
return SafeArea(
  child: Padding(
    padding: const EdgeInsets.fromLTRB(18, 2, 18, 18),
    child: Column(
```

```dart
// lib/ui/today_screen.dart:1671 — current
return Flexible(
  child: ListView(shrinkWrap: true, children: rows),
);
```

## The fix

Use the existing `BottomPadding` helper from `lib/ui/widgets/bottom_insets.dart`. It reads `MediaQuery.viewPaddingOf(context).bottom` and keeps a minimum amount of breathing room.

```dart
// target — lib/ui/routines_screen.dart
body: ListView(
  padding: EdgeInsets.fromLTRB(
    16,
    12,
    16,
    BottomPadding.of(context, minimum: 32),
  ),
  children: [
```

```dart
// target — all three ProgressScreen ListViews
padding: EdgeInsets.fromLTRB(
  16,
  6,
  16,
  BottomPadding.of(context, minimum: 28),
),
```

For the routine picker, remove `SafeArea` so the list viewport is not shrunk. Put the dynamic spacing at the end of the scrollable instead.

```dart
// target — lib/ui/today_screen.dart
return Padding(
  padding: const EdgeInsets.fromLTRB(18, 2, 18, 0),
  child: Column(
    // ...
    return Flexible(
      child: ListView(
        shrinkWrap: true,
        padding: EdgeInsets.only(
          bottom: BottomPadding.of(context, minimum: 18),
        ),
        children: rows,
      ),
    );
  },
);
```

Match the existing usage in `lib/ui/today_screen.dart:220` and `lib/ui/session_detail_screen.dart:86`.

## Steps

1. In `lib/ui/routines_screen.dart`, add `import 'widgets/bottom_insets.dart';` and change the `ProgramDetailScreen` list padding to `BottomPadding.of(context, minimum: 32)`.
2. In `lib/ui/progress_screen.dart`, add `import 'widgets/bottom_insets.dart';` and change the loading, empty, and loaded `ListView` paddings to `BottomPadding.of(context, minimum: 28)`.
3. In `lib/ui/today_screen.dart`, remove the `SafeArea` wrapper in `_RoutinePickerSheet`, change the outer bottom padding from `18` to `0`, and add `padding: EdgeInsets.only(bottom: BottomPadding.of(context, minimum: 18))` to the `ListView`.
4. Run `dart format lib/ui/routines_screen.dart lib/ui/progress_screen.dart lib/ui/today_screen.dart`.

## Check it

`dart analyze` exits clean. Then run:

```text
grep -c "BottomPadding.of(context, minimum: 32)" lib/ui/routines_screen.dart
```

→ 1

```text
grep -c "BottomPadding.of(context, minimum: 28)" lib/ui/progress_screen.dart
```

→ 3

```text
grep -c "BottomPadding.of(context, minimum: 18)" lib/ui/today_screen.dart
```

→ 1

```text
grep -c "return SafeArea(" lib/ui/today_screen.dart
```

→ 0

## Don't touch

- Do not change tab screens whose body already sits above `HomeShell`'s bottom navigation bar.
- Do not change `ActiveWorkoutScreen` or its sheets; they already use `bottomControlInset`.
- Do not remove existing `BottomPadding` usage in History, Session Detail, Routine Editor, Plate Calculator, or Today's main list.
- No new dependencies, refactors, renames, or cleanups beyond this fix.

## STOP if

- The code at any location in "Where" doesn't match the quoted excerpt.
- The fix seems to require touching something in "Don't touch".
- A check fails twice.

## When you're done

Full-screen lists now keep their final item clear of the device's navigation area, and the routine picker scrolls under the system bar instead of being shortened by it. Open a program detail, a full-screen Progress page from a finished session, and the routine picker on a device with gesture navigation to see the extra breathing room.
