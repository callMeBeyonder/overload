# Fix: Text selection uses Material's default tint instead of the app's blue

> Follow the steps in order. Run every check. If anything in "STOP if"
> happens, stop and report instead of improvising.

- **Link**: https://flutterpro.design/details/md/selection-color
- **Needs new dependency**: none

## Why

The app has its own black-and-white surface language with a single blue signal colour, but selecting text in any input still shows Material's default purple-ish selection and handles. Those colours appear in every text field, search box, and editable weight input, and they are the one place the app's palette visibly breaks.

## Where

`ThemeData` in `lib/core/theme.dart` never sets `textSelectionTheme`:

```dart
// lib/core/theme.dart:44
    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      scaffoldBackgroundColor: isDark ? _darkBackground : _lightBackground,
      canvasColor: isDark ? _darkBackground : _lightBackground,
      cardColor: surface,
      dividerColor: line,
      visualDensity: VisualDensity.standard,
      splashFactory: InkSparkle.splashFactory,
      pageTransitionsTheme: const PageTransitionsTheme(
```

## The fix

Add a `textSelectionTheme` that uses the existing `scheme.primary` blue: a translucent fill behind the text and full-strength handles and cursor.

```dart
// lib/core/theme.dart:53 (target, inserted after splashFactory)
      splashFactory: InkSparkle.splashFactory,
      textSelectionTheme: TextSelectionThemeData(
        selectionColor: scheme.primary.withValues(alpha: 0.30),
        selectionHandleColor: scheme.primary,
        cursorColor: scheme.primary,
      ),
      pageTransitionsTheme: const PageTransitionsTheme(
```

The selection fill is 30% opacity so the text stays readable; the handles and cursor are small enough to stay at full colour.

## Steps

1. In `lib/core/theme.dart`, inside `_build`, insert the `textSelectionTheme` block between `splashFactory` and `pageTransitionsTheme`.
2. Leave every other theme value unchanged.

## Check it

`dart analyze` exits clean. Then:

```
grep -c "textSelectionTheme" lib/core/theme.dart
```
→ 1

```
grep -c "selectionHandleColor: scheme.primary" lib/core/theme.dart
```
→ 1

## Don't touch

- Do not change the existing `ColorScheme` values; the selection theme derives from `scheme.primary`.
- Do not add a package for this; it is a theme property.
- No refactors or cleanups beyond the fix.

## STOP if

- The code at any location in "Where" doesn't match the quoted excerpt (the codebase moved on since this plan was written).
- A check fails twice.

## When you're done

Selecting text in any input now uses the app's blue instead of Material's default tint, with matching cursor and handles. Open the exercise editor and select a word in the name field to see it.
