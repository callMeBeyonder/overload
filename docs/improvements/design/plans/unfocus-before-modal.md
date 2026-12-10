# Fix: The keyboard comes back after closing a dialog

> Follow the steps in order. Run every check. If anything in "STOP if"
> happens, stop and report instead of improvising.

- **Link**: https://flutterpro.design/details/md/unfocus-before-modal
- **Needs new dependency**: none

## Why

On the exercise editor, a field can be focused when the user opens the equipment dropdown, the archive dialog, or the reset dialog. Closing the modal restores focus to that field and the keyboard pops back up, even though the user had moved on. Unfocusing first keeps it away.

## Where

```dart
// lib/ui/exercise_editor_screen.dart:240
  Future<void> _archive() async {
    final exercise = widget.exercise;
    if (exercise == null) return;
    final archived = !exercise.archived;
    if (archived) {
      final confirmed = await confirmAction(
        context,
        title: 'Archive exercise?',
```

```dart
// lib/ui/exercise_editor_screen.dart:268
  Future<void> _resetProgress() async {
    final exercise = widget.exercise;
    if (exercise == null) return;
    final confirmed = await confirmAction(
      context,
      title: 'Reset progression?',
```

```dart
// lib/ui/exercise_editor_screen.dart:375
                  DropdownButtonFormField<EquipmentType>(
                    initialValue: _equipment,
                    decoration: const InputDecoration(labelText: 'Equipment'),
```

```dart
// lib/ui/exercise_library_screen.dart:262
                                PopupMenuButton<String>(
                                  tooltip: 'Exercise options',
                                  onSelected: (value) {
```

## The fix

Call `FocusManager.instance.primaryFocus?.unfocus();` immediately before each modal opens.

```dart
// target, _archive
    if (archived) {
      FocusManager.instance.primaryFocus?.unfocus();
      final confirmed = await confirmAction(
```

```dart
// target, _resetProgress
    if (exercise == null) return;
    FocusManager.instance.primaryFocus?.unfocus();
    final confirmed = await confirmAction(
```

```dart
// target, equipment dropdown
                  DropdownButtonFormField<EquipmentType>(
                    initialValue: _equipment,
                    onTap: () => FocusManager.instance.primaryFocus?.unfocus(),
                    decoration: const InputDecoration(labelText: 'Equipment'),
```

```dart
// target, exercise library menu
                                PopupMenuButton<String>(
                                  tooltip: 'Exercise options',
                                  onOpened: () =>
                                      FocusManager.instance.primaryFocus?.unfocus(),
                                  onSelected: (value) {
```

`FocusManager` comes from `package:flutter/material.dart`, already imported in both files.

## Steps

1. Add the unfocus line at the start of the archive confirmation.
2. Add the unfocus line before the reset confirmation.
3. Add `onTap` to the equipment dropdown.
4. Add `onOpened` to the exercise options menu.

## Check it

`dart analyze` exits clean. Then:

```
grep -c "FocusManager.instance.primaryFocus?.unfocus()" lib/ui/exercise_editor_screen.dart
```
→ 3

```
grep -c "FocusManager.instance.primaryFocus?.unfocus()" lib/ui/exercise_library_screen.dart
```
→ 1

## Don't touch

- Do not use `FocusScope.of(context).unfocus()`; it targets the nearest scope, not the focused field.
- Do not add unfocus to page navigation (`Navigator.push`), only to modals.
- No other changes.

## STOP if

- The code at any location in "Where" doesn't match the quoted excerpt (the codebase moved on since this plan was written).
- A check fails twice.

## When you're done

Opening the equipment picker or a confirmation dialog from the exercise editor no longer brings the keyboard back when it closes. Focus a text field, then open the equipment dropdown.
