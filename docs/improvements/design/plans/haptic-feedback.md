# Fix: Key results happen in silence

> Follow the steps in order. Run every check. If anything in "STOP if"
> happens, stop and report instead of improvising.

- **Link**: https://flutterpro.design/details/md/haptic-feedback
- **Needs new dependency**: none. The app already wraps `HapticFeedback` in `lib/core/haptics.dart`; reuse it instead of adding a second haptics package.

## Why

The app already buzzes on some workout taps, but most results do not: snackbars appear silently, bottom sheets open without a cue, pull-to-refresh starts with no feedback, and the rest-notification switch flips silently. The best haptic experience is one users are not conscious of but miss when it is gone. This plan gives every key moment one consistent cue.

## Where

The existing helper:

```dart
// lib/core/haptics.dart:5
class Haptics {
  const Haptics._();

  static void tap() => HapticFeedback.selectionClick();

  static void light() => HapticFeedback.lightImpact();

  static void medium() => HapticFeedback.mediumImpact();

  static void success() => HapticFeedback.mediumImpact();

  static void warning() => HapticFeedback.heavyImpact();
}
```

Moments without a cue:

- **Snackbars (25):** every `showSnackBar` call in `lib/ui/active_workout_screen.dart` (358), `equipment_screen.dart` (117), `exercise_editor_screen.dart` (284), `exercise_library_screen.dart` (47, 58, 78, 83), `history_screen.dart` (44), `routines_screen.dart` (41, 56, 75, 83), `routine_editor_screen.dart` (33, 61, 92, 121, 141, 170), `settings_screen.dart` (27, 339, 342), `today_screen.dart` (57, 65, 120, 133).
- **Bottom sheets (8):** `active_workout_screen.dart:1958`, `routine_editor_screen.dart:76, 101`, `today_screen.dart:139`, `widgets/focus_sheets.dart:30, 287, 510`, `widgets/auto_explanation_sheet.dart:40`.
- **Pull to refresh (6):** `exercise_library_screen.dart:170`, `history_screen.dart:94`, `progress_screen.dart:178`, `routines_screen.dart:142`, `routine_editor_screen.dart:239`, `today_screen.dart:186`.
- **Notifications switch (1):** `settings_screen.dart:141`, handled by `_setNotifications` at `settings_screen.dart:16`.

## The fix

Use one haptic per moment: a neutral tap for results and toggles, light for opening a sheet, medium for a refresh trigger.

### 1. Add one snackbar helper

In `lib/ui/widgets/common.dart`, add the import:

```dart
import '../../core/haptics.dart';
```

Add this function near the other shared helpers:

```dart
/// Shows a snackbar with one neutral haptic cue.
void showAppSnackBar(BuildContext context, SnackBar snackBar) {
  Haptics.tap();
  ScaffoldMessenger.of(context).showSnackBar(snackBar);
}
```

Then replace every `ScaffoldMessenger.of(context).showSnackBar(` in `lib/ui/` with `showAppSnackBar(context, ` (the argument list is otherwise unchanged). Ensure each changed file imports `widgets/common.dart` if it does not already; several already do.

At `lib/ui/active_workout_screen.dart:358`, the messenger is captured in a local variable, so write:

```dart
    Haptics.tap();
    messenger?.showSnackBar(SnackBar(content: Text(message)));
```

and import `../core/haptics.dart` there if needed (it already imports `../core/haptics.dart`).

### 2. Bottom sheets

Immediately before each `showModalBottomSheet` listed above, add:

```dart
  Haptics.light();
```

For `focus_sheets.dart` and `auto_explanation_sheet.dart`, import `../../core/haptics.dart`.

### 3. Pull to refresh

At the start of each `onRefresh` callback listed above, add:

```dart
              Haptics.medium();
```

### 4. Notifications switch

In `_setNotifications` (`lib/ui/settings_screen.dart:16`), add before `setNotificationsEnabled`:

```dart
    Haptics.tap();
```

`settings_screen.dart` already imports `../core/haptics.dart` (used by `_Segmented`).

### 5. Confirmation dialogs

In `confirmAction` (`lib/ui/widgets/common.dart:239`), the confirm button becomes:

```dart
          onPressed: () {
            Haptics.tap();
            Navigator.pop(context, true);
          },
```

In `promptText`, the confirm button and the `onSubmitted` path add `Haptics.tap();` before popping with a non-empty value.

## Steps

1. Add `showAppSnackBar` to `lib/ui/widgets/common.dart`.
2. Replace the 25 snackbar calls, handling the captured messenger at `active_workout_screen.dart:358`.
3. Add `Haptics.light()` before the 8 bottom sheets.
4. Add `Haptics.medium()` to the 6 refresh callbacks.
5. Add `Haptics.tap()` to the notifications switch, `confirmAction`, and `promptText`.

## Check it

`dart analyze` exits clean. Then:

```
grep -rc "showAppSnackBar" lib/ui --include=*.dart | Select-String -NotMatch ":0"
```
→ 25 total across the files listed above.

```
grep -rn "showModalBottomSheet" lib/ui | Measure-Object -Line
```
→ 8, and each is preceded by `Haptics.light();` (check with `grep -B 1 "showModalBottomSheet"`).

```
grep -c "Haptics.medium();" lib/ui/today_screen.dart
```
→ at least 3 (pull-to-refresh plus the existing start/resume cues).

## Don't touch

- Do not add the `haptic_feedback` package; the existing `Haptics` helper covers this app's needs.
- Do not change haptic calls that already exist.
- No refactors beyond the snackbar helper.

## STOP if

- The code at any location in "Where" doesn't match the quoted excerpt (the codebase moved on since this plan was written).
- A check fails twice.

## When you're done

Snackbars, sheets, refreshes, the notifications switch, and confirmation dialogs all give a short, consistent buzz. Pull to refresh on Today to feel it.
