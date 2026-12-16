# Fix: The keyboard can reopen after a modal closes

> Follow the steps in order. Run every check. If anything in "STOP if"
> happens, stop and report instead of improvising.

- **Link**: https://flutterpro.design/details/md/unfocus-before-modal
- **Needs new dependency**: none

## Why

Opening a modal while a text field is focused brings the keyboard back when the modal closes, even though the user was done typing. Unfocus before opening and it stays away.

Routines can open the new-routine dialog while the search field still has focus, and the exercise editor can open its options menu while a form field is focused. Both paths should dismiss the keyboard before the modal appears.

## Where

```dart
// lib/ui/routines_screen.dart:105 — current trigger
Future<void> _createRoutine() async {
  Haptics.tap();
  final name = await promptText(
    context,
    title: 'New routine',
    hintText: 'e.g. Full Body A',
    confirmLabel: 'Create',
  );
  // ...
}
```

```dart
// lib/ui/widgets/common.dart:293 — current shared dialog opener
Future<String?> promptText(
  BuildContext context, {
  required String title,
  String? initialValue,
  String hintText = 'Name',
  String confirmLabel = 'Save',
}) async {
  final controller = TextEditingController(text: initialValue);
  final result = await showDialog<String>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title),
      content: TextField(
        controller: controller,
        autofocus: true,
        textCapitalization: TextCapitalization.sentences,
        textInputAction: TextInputAction.done,
        decoration: InputDecoration(hintText: hintText),
        onSubmitted: (value) {
          final text = value.trim();
          if (text.isNotEmpty) {
            Haptics.tap();
            Navigator.pop(context, text);
          }
        },
      ),
      // ...
    ),
  );
  controller.dispose();
  return result;
}
```

```dart
// lib/ui/exercise_editor_screen.dart:351 — current
if (editing)
  PopupMenuButton<String>(
    tooltip: 'Exercise options',
    icon: const Icon(PhosphorIconsRegular.dotsThreeVertical),
    onSelected: (value) {
      if (value == 'archive') _archive();
      if (value == 'reset') _resetProgress();
    },
    itemBuilder: (context) => [
      // ...
    ],
  ),
```

## The fix

Unfocus in the shared `promptText` opener so every caller gets the correct behavior, including Routines. Add `onOpened` to the exercise editor's options menu, matching the exercise-library menu that already does this correctly.

```dart
// target — lib/ui/widgets/common.dart
Future<String?> promptText(
  BuildContext context, {
  required String title,
  String? initialValue,
  String hintText = 'Name',
  String confirmLabel = 'Save',
}) async {
  FocusManager.instance.primaryFocus?.unfocus();
  final controller = TextEditingController(text: initialValue);
  final result = await showDialog<String>(
    context: context,
    // unchanged
  );
  controller.dispose();
  return result;
}
```

```dart
// target — lib/ui/exercise_editor_screen.dart
if (editing)
  PopupMenuButton<String>(
    tooltip: 'Exercise options',
    icon: const Icon(PhosphorIconsRegular.dotsThreeVertical),
    onOpened: () =>
        FocusManager.instance.primaryFocus?.unfocus(),
    onSelected: (value) {
      if (value == 'archive') _archive();
      if (value == 'reset') _resetProgress();
    },
    itemBuilder: (context) => [
      // ...
    ],
  ),
```

Use `FocusManager.instance.primaryFocus`, not `FocusScope.of(context)`, because `FocusManager` holds the actually focused field.

## Steps

1. In `lib/ui/widgets/common.dart`, add `FocusManager.instance.primaryFocus?.unfocus();` as the first line of `promptText`.
2. In `lib/ui/exercise_editor_screen.dart`, add the `onOpened` callback to the options `PopupMenuButton`.
3. Run `dart format lib/ui/widgets/common.dart lib/ui/exercise_editor_screen.dart`.

## Check it

`dart analyze` exits clean. Then run:

```text
grep -c "FocusManager.instance.primaryFocus?.unfocus();" lib/ui/widgets/common.dart
```

→ 1

```text
grep -c "onOpened:" lib/ui/exercise_editor_screen.dart
```

→ 1

```text
grep -c "FocusScope.of(context).unfocus()" lib/ui/widgets/common.dart lib/ui/exercise_editor_screen.dart
```

→ 0

## Don't touch

- Do not change `lib/ui/exercise_library_screen.dart`; its menu already has the correct `onOpened` unfocus.
- Do not remove the existing unfocus calls in exercise dropdowns or archive/reset handlers; they protect other paths.
- Do not change dialog contents, validation, autofocus, or return values.
- No new dependencies, refactors, renames, or cleanups beyond this fix.

## STOP if

- The code at any location in "Where" doesn't match the quoted excerpt.
- The fix seems to require touching something in "Don't touch".
- A check fails twice.

## When you're done

Opening a dialog or options menu now dismisses the current keyboard for good, so it does not jump back when the modal closes. Focus the Routines search field and tap New routine, then focus any exercise-editor field and open its options menu to confirm the keyboard stays dismissed.
