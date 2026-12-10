# Fix: The keyboard stays open while scrolling forms and results

> Follow the steps in order. Run every check. If anything in "STOP if"
> happens, stop and report instead of improvising.

- **Link**: https://flutterpro.design/details/md/dismiss-keyboard-on-scroll
- **Needs new dependency**: none

## Why

When a user finishes typing in the exercise editor, the plate calculator, or a sheet with weight fields and then scrolls, the keyboard keeps covering half the screen. Scrolling is a clear "I'm done typing" signal, so the keyboard should slide away. The same applies to search results: after typing a query, the user scrolls the list to read matches.

## Where

No scrollable in the app sets `keyboardDismissBehavior`. The scrollables that contain or serve a text field:

```dart
// lib/ui/exercise_editor_screen.dart:357
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 6, 16, 28),
```

```dart
// lib/ui/plate_calculator_screen.dart:62
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 6, 16, 28),
```

```dart
// lib/ui/routine_editor_screen.dart:584
      child: SingleChildScrollView(
        child: Column(
```

```dart
// lib/ui/widgets/focus_sheets.dart:124
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(20, 2, 20, 24 + bottomControlInset(context)),
```

```dart
// lib/ui/exercise_library_screen.dart:175 (search field above the results)
                  child: ListView.separated(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(16, 6, 16, 28),
```

```dart
// lib/ui/routine_editor_screen.dart:796 (search field above the results)
                  return ListView.separated(
                    itemCount: filtered.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 6),
```

## The fix

Add one property to each scrollable:

```dart
keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
```

For example:

```dart
// target, lib/ui/plate_calculator_screen.dart:62
      body: ListView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: const EdgeInsets.fromLTRB(16, 6, 16, 28),
```

Apply the same single line to the other five locations. Do not set it to `manual`; no screen in this app is a chat.

## Steps

1. Add `keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,` to the `ListView` at `lib/ui/exercise_editor_screen.dart:357`.
2. Add it to the `ListView` at `lib/ui/plate_calculator_screen.dart:62`.
3. Add it to the `SingleChildScrollView` at `lib/ui/routine_editor_screen.dart:584`.
4. Add it to the `SingleChildScrollView` at `lib/ui/widgets/focus_sheets.dart:124`.
5. Add it to the results `ListView.separated` at `lib/ui/exercise_library_screen.dart:175`.
6. Add it to the results `ListView.separated` at `lib/ui/routine_editor_screen.dart:796`.

## Check it

`dart analyze` exits clean. Then:

```
grep -rc "keyboardDismissBehavior" lib/ui --include=*.dart | Select-String -NotMatch ":0"
```
→ six files/lines total: `exercise_editor_screen.dart` 1, `plate_calculator_screen.dart` 1, `routine_editor_screen.dart` 2, `widgets/focus_sheets.dart` 1, `exercise_library_screen.dart` 1.

```
grep -rc "ScrollViewKeyboardDismissBehavior.onDrag" lib/ui --include=*.dart | Select-String -NotMatch ":0"
```
→ the same six.

## Don't touch

- Do not add it to chat-like or horizontal scrollables; there are none here.
- Do not add it to the modal sheets that have no text field.
- No other changes.

## STOP if

- The code at any location in "Where" doesn't match the quoted excerpt (the codebase moved on since this plan was written).
- A check fails twice.

## When you're done

Scrolling any form or search result now closes the keyboard instead of leaving it in the way. Open the exercise editor, focus a field, and drag the page.
