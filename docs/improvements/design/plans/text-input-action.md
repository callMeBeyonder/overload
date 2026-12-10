# Fix: The keyboard's action key does nothing useful in forms

> Follow the steps in order. Run every check. If anything in "STOP if"
> happens, stop and report instead of improvising.

- **Link**: https://flutterpro.design/details/md/text-input-action
- **Needs new dependency**: none

## Why

The exercise editor and the routine exercise sheet are multi-field forms, but none of their fields sets `textInputAction`. The keyboard shows a generic "done" that just closes, so users have to tap each field by hand instead of moving through the form with the action key.

## Where

```dart
// lib/ui/exercise_editor_screen.dart:366
                  TextField(
                    controller: _name,
                    textCapitalization: TextCapitalization.words,
```

```dart
// lib/ui/exercise_editor_screen.dart:404
                  TextField(
                    controller: _muscleGroup,
                    textCapitalization: TextCapitalization.words,
```

```dart
// lib/ui/exercise_editor_screen.dart:425
                        child: TextField(
                          controller: _sets,
                          keyboardType: TextInputType.number,
```

```dart
// lib/ui/exercise_editor_screen.dart:433
                        child: TextField(
                          controller: _rest,
                          keyboardType: TextInputType.number,
```

```dart
// lib/ui/exercise_editor_screen.dart:447
                        child: TextField(
                          controller: _repMin,
                          keyboardType: TextInputType.number,
```

```dart
// lib/ui/exercise_editor_screen.dart:457
                        child: TextField(
                          controller: _repMax,
                          keyboardType: TextInputType.number,
```

```dart
// lib/ui/exercise_editor_screen.dart:488
                  TextField(
                    controller: _startingWeight,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
```

```dart
// lib/ui/routine_editor_screen.dart:606
                  child: TextField(
                    controller: _sets,
                    keyboardType: TextInputType.number,
```

```dart
// lib/ui/routine_editor_screen.dart:617
                  child: TextField(
                    controller: _rest,
                    keyboardType: TextInputType.number,
```

```dart
// lib/ui/routine_editor_screen.dart:632
                  child: TextField(
                    controller: _repMin,
                    keyboardType: TextInputType.number,
```

```dart
// lib/ui/routine_editor_screen.dart:640
                  child: TextField(
                    controller: _repMax,
                    keyboardType: TextInputType.number,
```

The notes field (`lib/ui/exercise_editor_screen.dart:521`, `minLines: 3, maxLines: 5`) is multiline and must keep the newline action.

## The fix

Add `textInputAction` to every single-line field. `next` moves focus automatically. The last single-line field in each form gets `done` and submits the same method as the Save button.

```dart
// exercise editor
_name:          textInputAction: TextInputAction.next,
_muscleGroup:   textInputAction: TextInputAction.next,
_sets:          textInputAction: TextInputAction.next,
_rest:          textInputAction: TextInputAction.next,
_repMin:        textInputAction: TextInputAction.next,
_repMax:        textInputAction: TextInputAction.next,
_startingWeight:
  textInputAction: TextInputAction.done,
  onFieldSubmitted: (_) => _save(),
```

```dart
// routine exercise sheet
_sets:    textInputAction: TextInputAction.next,
_rest:    textInputAction: TextInputAction.next,
_repMin:  textInputAction: TextInputAction.next,
_repMax:
  textInputAction: TextInputAction.done,
  onFieldSubmitted: (_) => _save(),
```

For example:

```dart
// target, lib/ui/exercise_editor_screen.dart:425
                        child: TextField(
                          controller: _sets,
                          keyboardType: TextInputType.number,
                          textInputAction: TextInputAction.next,
```

```dart
// target, lib/ui/routine_editor_screen.dart:640
                  child: TextField(
                    controller: _repMax,
                    keyboardType: TextInputType.number,
                    textInputAction: TextInputAction.done,
                    onFieldSubmitted: (_) => _save(),
```

Leave the notes field alone.

## Steps

1. Add the seven `textInputAction` values to the exercise editor fields, with `done` and `onFieldSubmitted` on starting weight.
2. Add the four values to the routine exercise sheet fields, with `done` and `onFieldSubmitted` on rep max.

## Check it

`dart analyze` exits clean. Then:

```
grep -c "textInputAction:" lib/ui/exercise_editor_screen.dart
```
→ 7

```
grep -c "textInputAction:" lib/ui/routine_editor_screen.dart
```
→ 4

```
grep -c "onFieldSubmitted: (_) => _save()" lib/ui/exercise_editor_screen.dart lib/ui/routine_editor_screen.dart
```
→ 1 in each

## Don't touch

- The notes field is multiline; do not set an action on it.
- The single-field search boxes and `promptText` dialog do not need a `next`/`done` chain.
- No other changes.

## STOP if

- The code at any location in "Where" doesn't match the quoted excerpt (the codebase moved on since this plan was written).
- A check fails twice.

## When you're done

The keyboard's action key now walks through the exercise editor and the routine exercise sheet, and submits from the last field. Focus the exercise name and keep pressing the action key.
