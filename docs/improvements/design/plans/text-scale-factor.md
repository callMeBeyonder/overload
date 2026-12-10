# Fix: Very large system text can break layouts

> Follow the steps in order. Run every check. If anything in "STOP if"
> happens, stop and report instead of improvising.

- **Link**: https://flutterpro.design/details/md/text-scale-factor
- **Needs new dependency**: none

## Why

Some users raise their device text size for accessibility. At extreme scales the dense workout cards, segmented controls, and set rows overflow. The app already passes at 1.3x in its widget tests, but nothing caps the scale, so a 2x device setting can still break screens.

## Where

`MaterialApp` in `lib/app.dart` has no `builder` and no `textScaler` clamp:

```dart
// lib/app.dart:14
    return MaterialApp(
      title: 'Overload',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: settings.value?.themeMode ?? ThemeMode.system,
      home: const HomeShell(),
    );
```

## The fix

Limit the inherited text scaler to 1.1 while still honoring smaller user preferences:

```dart
    return MaterialApp(
      title: 'Overload',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: settings.value?.themeMode ?? ThemeMode.system,
      builder: (context, child) {
        final mediaQueryData = MediaQuery.of(context);
        return MediaQuery(
          data: mediaQueryData.copyWith(
            textScaler: mediaQueryData.textScaler.clamp(maxScaleFactor: 1.1),
          ),
          child: child!,
        );
      },
      home: const HomeShell(),
    );
```

This caps large text but does not force a minimum, and does not ignore a user who wants smaller text.

## Steps

1. Add the `builder` shown above to the `MaterialApp` in `lib/app.dart`.

## Check it

`dart analyze` exits clean. Then:

```
grep -c "textScaler" lib/app.dart
```
→ 1

```
grep -c "maxScaleFactor: 1.1" lib/app.dart
```
→ 1

Run `flutter test test/ui_smoke_test.dart`; the existing 1.3x test must still pass.

## Don't touch

- Do not remove or lower the existing 1.3x widget test; it verifies the app still handles more than the cap because individual widgets can opt out.
- Do not change text styles or layout code.
- No other changes.

## STOP if

- The code at the location in "Where" doesn't match the quoted excerpt (the codebase moved on since this plan was written).
- `test/ui_smoke_test.dart` fails after the change.
- A check fails twice.

## When you're done

Text now stops growing at 1.1x, so accessibility settings no longer overflow the dense workout screens, while smaller preferences still work. Set a large system font and reopen the app.
