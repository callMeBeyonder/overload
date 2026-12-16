# Fix: Saves and errors during a workout can feel silent or indistinct

> Follow the steps in order. Run every check. If anything in "STOP if"
> happens, stop and report instead of improvising.

- **Link**: https://flutterpro.design/details/md/haptic-feedback
- **Needs new dependency**: none

## Why

The app feels flat when taps and results happen in silence. A subtle haptic vibration on a tab switch, a successful submit or an error makes the app feel responsive in the hand.

Most navigation and toggles already use `Haptics`, but workout errors currently use the same neutral tap as informational messages, and several successful saves finish without a success cue. Starting-weight selection and exercise-filter selection are also silent.

## Where

```dart
// lib/ui/active_workout_screen.dart:487 — current
void _showMessage(String message) {
  if (!mounted) return;
  final messenger = ScaffoldMessenger.maybeOf(context);
  messenger?.hideCurrentSnackBar();
  Haptics.tap();
  messenger?.showSnackBar(SnackBar(content: Text(message)));
}
```

```dart
// lib/ui/active_workout_screen.dart:853 — current
if (mounted) _showMessage('Target updated.');
```

```dart
// lib/ui/active_workout_screen.dart:1039 — current
_showMessage('Set updated.');
```

```dart
// lib/ui/active_workout_screen.dart:1398 — current
Future<void> _finishWorkout() async {
  setState(() => _finishing = true);
  try {
    if (!await _persistAll()) {
      setState(() => _finishing = false);
      _showMessage('Some sets could not be saved. Workout was not finished.');
      return;
    }
    await _captureSessionPrs();
    await ref.read(repositoryProvider).finishWorkout(widget.sessionId);
    ref.read(workoutVersionProvider.notifier).bump();
    await _notifications.cancelRestDone();
    if (!mounted) return;
    _leaveScreen(true);
  } catch (error) {
    if (!mounted) return;
    setState(() => _finishing = false);
    _showMessage('Could not finish workout: $error');
  }
}
```

```dart
// lib/ui/widgets/focus_sheets.dart:183 — current
TextField(
  controller: _controller,
  autofocus: true,
  keyboardType: const TextInputType.numberWithOptions(decimal: true),
  textInputAction: TextInputAction.done,
  onChanged: _sync,
  onSubmitted: (_) {
    final weight = _normalizedWeight();
    if (weight != null) Navigator.pop(context, weight);
  },
  // ...
),
```

```dart
// lib/ui/widgets/focus_sheets.dart:269 — current
child: FilledButton(
  onPressed: _normalizedWeight() == null
      ? null
      : () => Navigator.pop(context, _normalizedWeight()),
  style: FilledButton.styleFrom(
    minimumSize: const Size.fromHeight(52),
  ),
  child: const Text('Use this starting weight'),
),
```

```dart
// lib/ui/widgets/focus_sheets.dart:244 — current
for (final value in _suggestions)
  ActionChip(
    materialTapTargetSize: MaterialTapTargetSize.padded,
    label: Text(formatWeight(value)),
    onPressed: () {
      _controller.text = formatWeight(value);
      setState(() => _weight = value);
    },
  ),
```

```dart
// lib/ui/exercise_library_screen.dart:154 — current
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
```

The following `_showMessage` calls are errors or blocked actions and must use the new error helper. Current call sites:

```dart
// lib/ui/active_workout_screen.dart — current error/blocked call sites
_showMessage('Could not save this set: $error');                 // lines 471, 648
_showMessage('Could not save the starting weight: $error');     // line 703
_showMessage('Could not save the target: $error');              // line 800
_showMessage('Enter at least one rep before logging this set.'); // line 888
_showMessage('Could not log this set: $error');                 // line 913
_showMessage('Could not update this set: $error');              // line 1025
_showMessage(                                                  // line 1333
  'Log at least one set before finishing. Use Discard to cancel this '
  'workout.',
);
_showMessage('Some sets could not be saved. Workout was not finished.'); // line 1403
_showMessage('Could not finish workout: $error');               // line 1415
_showMessage('Could not discard workout: $error');              // line 1457
_showMessage('Some sets could not be saved. Please try leaving again.'); // line 1487
if (mounted) _showMessage(error.message);                      // line 2499
if (mounted) _showMessage('Could not replace exercise: $error'); // line 2502
_showMessage('Could not add warm-up sets: $error');             // line 2569
```

## The fix

Reuse the existing `Haptics` helper in `lib/core/haptics.dart`; it already provides `tap`, `light`, `medium`, `success`, and `warning`. No package is needed.

Keep `_showMessage` for neutral information, and add `_showError` for failures and blocked actions:

```dart
// target — lib/ui/active_workout_screen.dart
void _showMessage(String message) {
  if (!mounted) return;
  final messenger = ScaffoldMessenger.maybeOf(context);
  messenger?.hideCurrentSnackBar();
  Haptics.tap();
  messenger?.showSnackBar(SnackBar(content: Text(message)));
}

void _showError(String message) {
  if (!mounted) return;
  final messenger = ScaffoldMessenger.maybeOf(context);
  messenger?.hideCurrentSnackBar();
  Haptics.warning();
  messenger?.showSnackBar(SnackBar(content: Text(message)));
}
```

Replace every error/blocked call listed above with `_showError`, keeping the message text unchanged. Keep these neutral calls unchanged:

```dart
_showMessage('Logged sets keep their original target. Edit what you did instead.');
_showMessage('Keeping the original target.');
```

Add success feedback at completed saves:

```dart
// target — lib/ui/active_workout_screen.dart:853
if (mounted) {
  Haptics.success();
  _showMessage('Target updated.');
}
```

```dart
// target — lib/ui/active_workout_screen.dart:1039
Haptics.success();
_showMessage('Set updated.');
```

```dart
// target — lib/ui/active_workout_screen.dart:1407
await ref.read(repositoryProvider).finishWorkout(widget.sessionId);
Haptics.success();
ref.read(workoutVersionProvider.notifier).bump();
```

Add success feedback when the starting-weight sheet commits a valid value:

```dart
// target — lib/ui/widgets/focus_sheets.dart
onSubmitted: (_) {
  final weight = _normalizedWeight();
  if (weight != null) {
    Haptics.success();
    Navigator.pop(context, weight);
  }
},
```

```dart
// target — lib/ui/widgets/focus_sheets.dart
onPressed: _normalizedWeight() == null
    ? null
    : () {
        final weight = _normalizedWeight();
        if (weight == null) return;
        Haptics.success();
        Navigator.pop(context, weight);
      },
```

Add selection feedback to the common-load chips and exercise equipment filters:

```dart
// target — lib/ui/widgets/focus_sheets.dart
onPressed: () {
  Haptics.tap();
  _controller.text = formatWeight(value);
  setState(() => _weight = value);
},
```

```dart
// target — lib/ui/exercise_library_screen.dart
onSelected: (selected) {
  Haptics.tap();
  setState(
    () => _equipmentFilter = selected ? filter : null,
  );
},
```

## Steps

1. In `lib/ui/active_workout_screen.dart`, add `_showError` directly below `_showMessage`.
2. Replace the fifteen error/blocked `_showMessage` calls listed above with `_showError`; do not change their strings.
3. Add `Haptics.success()` before the target-updated message, set-updated message, and after `finishWorkout`.
4. In `lib/ui/widgets/focus_sheets.dart`, add `Haptics.success()` to both valid starting-weight commit paths and `Haptics.tap()` to each common-load chip.
5. In `lib/ui/exercise_library_screen.dart`, add `Haptics.tap()` at the start of the equipment-filter `onSelected`.
6. Run `dart format lib/ui/active_workout_screen.dart lib/ui/widgets/focus_sheets.dart lib/ui/exercise_library_screen.dart`.

## Check it

`dart analyze` exits clean. Then run:

```text
grep -c "void _showError" lib/ui/active_workout_screen.dart
```

→ 1

```text
grep -c "_showError(" lib/ui/active_workout_screen.dart
```

→ 16 (one definition plus fifteen call sites)

```text
grep -c "Haptics.success();" lib/ui/active_workout_screen.dart
```

→ at least 4 (the three new cues plus the existing set-log success)

```text
grep -c "Haptics.success();" lib/ui/widgets/focus_sheets.dart
```

→ 2

```text
grep -c "Haptics.tap();" lib/ui/exercise_library_screen.dart
```

→ at least 1

## Don't touch

- Do not change `lib/core/haptics.dart`; its existing types are sufficient.
- Do not add haptics to every navigation tap or decorative control.
- Do not change the text, timing, or routing of existing snackbars.
- Do not alter the starting-weight normalization or snapping logic.
- No new dependencies, refactors, renames, or cleanups beyond this fix.

## STOP if

- The code at any location in "Where" doesn't match the quoted excerpt.
- The fix seems to require touching something in "Don't touch".
- A check fails twice.

## When you're done

Workout saves now give a clear success cue, failures give a distinct warning cue, and starting-weight and filter selections feel responsive. Open an active workout, save a target, log or update a set, finish the workout, and trigger a validation error to feel the difference.
