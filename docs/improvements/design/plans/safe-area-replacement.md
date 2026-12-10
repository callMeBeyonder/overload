# Fix: The system navigation bar covers the end of scrollable pages

> Follow the steps in order. Run every check. If anything in "STOP if"
> happens, stop and report instead of improvising.

- **Link**: https://flutterpro.design/details/md/safe-area-replacement
- **Needs new dependency**: none

## Why

On pages that scroll to the bottom edge, the last card or button sits under the Android navigation bar or gesture area. The app already has a `bottomControlInset` helper for sheets, but page lists still use fixed bottom padding (28 or 100), which is either too small for a tall navigation bar or wasted on a device without one.

## Where

The `BottomPadding` helper does not exist yet. The page-level scrollables with fixed bottom padding and no bottom control bar above them:

```dart
// lib/ui/plate_calculator_screen.dart:62
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 6, 16, 28),
```

```dart
// lib/ui/session_detail_screen.dart:79
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 28),
```

```dart
// lib/ui/routine_editor_screen.dart:244
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 100),
```

```dart
// lib/ui/exercise_library_screen.dart:143
                  return ListView(
                    padding: const EdgeInsets.fromLTRB(16, 6, 16, 28),
```

```dart
// lib/ui/exercise_library_screen.dart:175
                  child: ListView.separated(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(16, 6, 16, 28),
```

```dart
// lib/ui/routine_editor_screen.dart:584
      child: SingleChildScrollView(
        child: Column(
```

```dart
// lib/ui/routine_editor_screen.dart:796
                  return ListView.separated(
                    itemCount: filtered.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 6),
```

```dart
// lib/ui/widgets/bottom_insets.dart:10
double bottomControlInset(BuildContext context, {double minimum = 32}) {
  final media = MediaQuery.of(context);
  return math.max(
    math.max(media.viewPadding.bottom, media.systemGestureInsets.bottom),
    minimum,
  );
}
```

## The fix

Add a `BottomPadding` widget next to the existing inset helper, then end every affected scrollable with dynamic bottom padding instead of a fixed number.

### 1. Add the helper

Append to `lib/ui/widgets/bottom_insets.dart`:

```dart
/// Space at the end of a scrollable so its last item clears the system
/// navigation bar or gesture area.
///
/// Unlike `SafeArea`, this does not shrink the viewport: items keep
/// scrolling under the bar and the list simply ends with breathing room.
class BottomPadding extends StatelessWidget {
  const BottomPadding({super.key});

  static double of(BuildContext context, {double minimum = 16}) {
    final double viewPadding = MediaQuery.viewPaddingOf(context).bottom;
    return viewPadding > minimum ? viewPadding : minimum;
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(height: of(context));
  }
}
```

### 2. Update each scrollable

Each edit below replaces only the padding line; keep every other argument and all children unchanged.

```dart
// lib/ui/plate_calculator_screen.dart:62
      body: ListView(
        padding: EdgeInsets.fromLTRB(
          16,
          6,
          16,
          BottomPadding.of(context, minimum: 28),
        ),
```

```dart
// lib/ui/session_detail_screen.dart:79
          return ListView(
            padding: EdgeInsets.fromLTRB(
              16,
              6,
              16,
              BottomPadding.of(context, minimum: 28),
            ),
```

```dart
// lib/ui/routine_editor_screen.dart:244
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: EdgeInsets.fromLTRB(
                16,
                6,
                16,
                BottomPadding.of(context, minimum: 100),
              ),
```

```dart
// lib/ui/exercise_library_screen.dart:143
                  return ListView(
                    padding: EdgeInsets.fromLTRB(
                      16,
                      6,
                      16,
                      BottomPadding.of(context, minimum: 28),
                    ),
```

```dart
// lib/ui/exercise_library_screen.dart:175
                  child: ListView.separated(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: EdgeInsets.fromLTRB(
                      16,
                      6,
                      16,
                      BottomPadding.of(context, minimum: 28),
                    ),
```

```dart
// lib/ui/routine_editor_screen.dart:584
      child: SingleChildScrollView(
        padding: EdgeInsets.only(
          bottom: BottomPadding.of(context),
        ),
        child: Column(
```

```dart
// lib/ui/routine_editor_screen.dart:796
                  return ListView.separated(
                    padding: EdgeInsets.only(
                      bottom: BottomPadding.of(context),
                    ),
                    itemCount: filtered.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 6),
```

Add the import to each changed file if it is not already there:

```dart
import 'widgets/bottom_insets.dart';
```

For files under `lib/ui/`, the path is `widgets/bottom_insets.dart`; for `lib/ui/widgets/focus_sheets.dart` it would be `bottom_insets.dart`, but that file is not changed here.

## Steps

1. Add `BottomPadding` to `lib/ui/widgets/bottom_insets.dart`.
2. Update `lib/ui/plate_calculator_screen.dart:62`.
3. Update `lib/ui/session_detail_screen.dart:79`.
4. Update `lib/ui/routine_editor_screen.dart:244`, `:584` and `:796`.
5. Update `lib/ui/exercise_library_screen.dart:143` and `:175`.
6. Add the `bottom_insets.dart` import to each changed screen.

## Check it

`dart analyze` exits clean. Then:

```
grep -c "class BottomPadding" lib/ui/widgets/bottom_insets.dart
```
→ 1

```
grep -c "BottomPadding.of" lib/ui/plate_calculator_screen.dart lib/ui/session_detail_screen.dart lib/ui/routine_editor_screen.dart lib/ui/exercise_library_screen.dart
```
→ at least 1 per file (`routine_editor_screen.dart` has 3)

```
grep -c "fromLTRB(16, 6, 16, 28)" lib/ui/plate_calculator_screen.dart lib/ui/session_detail_screen.dart lib/ui/exercise_library_screen.dart
```
→ 0 in each file

## Don't touch

- `lib/ui/active_workout_screen.dart` lists: the screen always has a bottom bar built with `SafeArea` and `bottomControlInset`, so its lists already stop above the system bar.
- `lib/ui/exercise_editor_screen.dart` and `lib/ui/equipment_screen.dart`: both have a `bottomNavigationBar` wrapped in `SafeArea`, so their lists do not reach the screen edge.
- Tab pages inside `HomeShell` (`today_screen`, `history_screen`, `routines_screen`, `progress_screen`, `settings_screen`): the `NavigationBar` and its `SafeArea` already occupy the bottom, so the lists end above the system bar.
- Sheets that already use `bottomControlInset` (`auto_explanation_sheet.dart`, `focus_sheets.dart`, the workout overview sheet): already handled.
- No new dependencies, refactors, renames, or cleanups beyond the fix.

## STOP if

- The code at any location in "Where" doesn't match the quoted excerpt (the codebase moved on since this plan was written).
- The fix seems to require touching something in "Don't touch".
- A check fails twice.

## When you're done

Every scrolling page now ends with real breathing room above the phone's navigation bar or gesture area, instead of a fixed guess. Open the plate calculator and scroll to the bottom to see it.
