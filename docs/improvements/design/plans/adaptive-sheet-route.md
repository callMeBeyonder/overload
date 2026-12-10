# Fix: Full-screen modals use Material's mechanical bottom-sheet motion

> Follow the steps in order. Run every check. If anything in "STOP if"
> happens, stop and report instead of improvising.

- **Link**: https://flutterpro.design/details/md/adaptive-sheet-route
- **Needs new dependency**: `stupid_simple_sheet` (modern sheet route with drag-to-close)

## Why

Every modal in the app is a full-screen `showModalBottomSheet(isScrollControlled: true)`. Material's sheet animation is stiff, and it does not close with a natural pull-down. The app's own design is calm and rounded, so the modal motion is the one place that still feels generic.

## Where

All eight full-screen sheet call sites:

```dart
// lib/ui/active_workout_screen.dart:1958
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (sheetContext) {
```

```dart
// lib/ui/routine_editor_screen.dart:76
    final exerciseId = await showModalBottomSheet<int>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _ExercisePickerSheet(excludeIds: existingIds),
    );
```

```dart
// lib/ui/routine_editor_screen.dart:101
    final result = await showModalBottomSheet<_RoutineExerciseEdit>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _RoutineExerciseSheet(view: view),
    );
```

```dart
// lib/ui/today_screen.dart:139
    final chosen = await showModalBottomSheet<int>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _RoutinePickerSheet(selectedId: selectedId),
    );
```

```dart
// lib/ui/widgets/focus_sheets.dart:30
  return showModalBottomSheet<double>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (context) => Padding(
```

```dart
// lib/ui/widgets/focus_sheets.dart:287
  return showModalBottomSheet<TargetEdit>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (context) => _TargetEditorSheet(
```

```dart
// lib/ui/widgets/focus_sheets.dart:510
  return showModalBottomSheet<AdjustmentDecision>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (context) {
```

```dart
// lib/ui/widgets/auto_explanation_sheet.dart:40
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (sheetContext) {
```

## The fix

Add the `stupid_simple_sheet` package, create one adaptive route extension, and push each sheet's widget through it instead of calling `showModalBottomSheet`.

### 1. Add the dependency

Run:

```
flutter pub add stupid_simple_sheet
```

### 2. Create the route helper

Create `lib/ui/widgets/app_sheet.dart`:

```dart
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:stupid_simple_sheet/stupid_simple_sheet.dart';

/// Pushes a full-screen modal as a modern draggable sheet.
///
/// iOS gets the glass sheet; every other platform gets the plain sheet.
extension AppSheetRouteX on Widget {
  Route<T> asAppSheetRoute<T>() {
    if (defaultTargetPlatform == TargetPlatform.iOS) {
      return StupidSimpleGlassSheetRoute<T>(
        child: this,
        blurBehindBarrier: false,
      );
    }
    return StupidSimpleSheetRoute<T>(child: this);
  }
}
```

### 3. Replace each call site

Import the helper in each file (`import 'widgets/app_sheet.dart';` from `lib/ui/` screens, `import 'app_sheet.dart';` inside `lib/ui/widgets/`).

```dart
// target, lib/ui/routine_editor_screen.dart:76
    final exerciseId = await Navigator.of(context).push<int>(
      _ExercisePickerSheet(excludeIds: existingIds).asAppSheetRoute<int>(),
    );
```

```dart
// target, lib/ui/routine_editor_screen.dart:101
    final result = await Navigator.of(context).push<_RoutineExerciseEdit>(
      _RoutineExerciseSheet(view: view).asAppSheetRoute<_RoutineExerciseEdit>(),
    );
```

```dart
// target, lib/ui/today_screen.dart:139
    final chosen = await Navigator.of(context).push<int>(
      _RoutinePickerSheet(selectedId: selectedId).asAppSheetRoute<int>(),
    );
```

```dart
// target, lib/ui/widgets/focus_sheets.dart:30
  return Navigator.of(context).push<double>(
    Builder(
      builder: (sheetContext) => Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(sheetContext).bottom,
        ),
        child: _StartingWeightSheet(
          exercise: exercise,
          inventory: inventory,
          initialWeight: initialWeight,
        ),
      ),
    ).asAppSheetRoute<double>(),
  );
```

```dart
// target, lib/ui/widgets/focus_sheets.dart:287
  return Navigator.of(context).push<TargetEdit>(
    _TargetEditorSheet(
      exercise: exercise,
      inventory: inventory,
      initialWeight: weight,
      initialReps: reps,
      initialRir: rir,
      repMin: repMin,
      repMax: repMax,
    ).asAppSheetRoute<TargetEdit>(),
  );
```

```dart
// target, lib/ui/widgets/focus_sheets.dart:510
  return Navigator.of(context).push<AdjustmentDecision>(
    Builder(
      builder: (sheetContext) {
        final maxHeight = MediaQuery.sizeOf(sheetContext).height * 0.88;
        return ConstrainedBox(
          constraints: BoxConstraints(maxHeight: maxHeight),
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(
              20,
              2,
              20,
              24 + bottomControlInset(sheetContext),
            ),
            child: _AdjustmentSheet(
              adjustment: adjustment,
              exerciseName: exerciseName,
              repMin: repMin,
              repMax: repMax,
              nextSetNumber: nextSetNumber,
            ),
          ),
        );
      },
    ).asAppSheetRoute<AdjustmentDecision>(),
  );
```

```dart
// target, lib/ui/widgets/auto_explanation_sheet.dart:40
  return Navigator.of(context).push<void>(
    Builder(
      builder: (sheetContext) {
        final maxHeight = MediaQuery.sizeOf(sheetContext).height * 0.86;
        return ConstrainedBox(
          constraints: BoxConstraints(maxHeight: maxHeight),
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(
              20,
              2,
              20,
              24 + bottomControlInset(sheetContext),
            ),
            child: AutoExplanationView(
              explanation: explanation,
              title: title,
              subtitle: subtitle,
            ),
          ),
        );
      },
    ).asAppSheetRoute<void>(),
  );
```

```dart
// target, lib/ui/active_workout_screen.dart:1958
    await Navigator.of(context).push<void>(
      Builder(
        builder: (sheetContext) {
          final maxHeight = MediaQuery.sizeOf(sheetContext).height * 0.9;
          return ConstrainedBox(
            constraints: BoxConstraints(maxHeight: maxHeight),
            child: ListView(
              padding: EdgeInsets.fromLTRB(
                20,
                2,
                20,
                24 + bottomControlInset(sheetContext),
              ),
              children: [
                // keep the existing overview content unchanged
              ],
            ),
          );
        },
      ).asAppSheetRoute<void>(),
    );
```

For the overview, move the existing `ConstrainedBox`/`ListView` body into the `Builder`; keep every child unchanged.

## Steps

1. Run `flutter pub add stupid_simple_sheet`.
2. Create `lib/ui/widgets/app_sheet.dart`.
3. Replace the 8 call sites with `Navigator.of(context).push(...asAppSheetRoute())`, wrapping builders that need a sheet context in `Builder`.
4. Add the import to each changed file.

## Check it

`dart analyze` exits clean. Then:

```
grep -rc "showModalBottomSheet" lib/ui --include=*.dart | Select-String -NotMatch ":0"
```
→ no output (all replaced)

```
grep -rc "asAppSheetRoute" lib/ui --include=*.dart | Select-String -NotMatch ":0"
```
→ 9 total: 1 declaration in `app_sheet.dart` plus 8 uses

## Don't touch

- Do not change the sheet contents, their return types, or the values they pop.
- Do not convert dialogs (`showDialog`) or the small explanation cards.
- Keep the existing `bottomControlInset` padding inside the sheets.

## STOP if

- The installed `stupid_simple_sheet` does not expose `StupidSimpleSheetRoute(child: ...)` (the API changed since this plan was written).
- Any sheet stops returning its value.
- A check fails twice.

## When you're done

Every modal now opens as a modern draggable sheet that can be pulled down to close, instead of Material's stiff slide. Open the "Why this target?" sheet during a workout.
