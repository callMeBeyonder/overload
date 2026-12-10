# Fix: Long lists give no sense of position

> Follow the steps in order. Run every check. If anything in "STOP if"
> happens, stop and report instead of improvising.

- **Link**: https://flutterpro.design/details/md/scrollbars
- **Needs new dependency**: none

## Why

On mobile Flutter does not add scrollbars by itself. History, Settings, and the exercise library can run several screens long, and without a bar there is no cue of where you are or how much is left. One app-wide scroll behavior fixes every vertical list at once.

## Where

No `Scrollbar` and no `scrollBehavior` override exist anywhere in `lib/`.

```dart
// lib/app.dart:8
class OverloadApp extends ConsumerWidget {
  const OverloadApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    return MaterialApp(
      title: 'Overload',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: settings.value?.themeMode ?? ThemeMode.system,
      home: const HomeShell(),
    );
  }
}
```

## The fix

Add a scroll behavior that wraps every scrollable in a `Scrollbar` on mobile, and leave desktop/web alone so Flutter's automatic scrollbar is not doubled.

```dart
// lib/app.dart, above OverloadApp
class AlwaysScrollbarBehavior extends MaterialScrollBehavior {
  const AlwaysScrollbarBehavior();

  @override
  Widget buildScrollbar(
    BuildContext context,
    Widget child,
    ScrollableDetails details,
  ) {
    final mobile =
        defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS;
    if (!mobile) return child;
    return Scrollbar(controller: details.controller, child: child);
  }
}
```

Then pass it to `MaterialApp`:

```dart
    return MaterialApp(
      title: 'Overload',
      debugShowCheckedModeBanner: false,
      scrollBehavior: const AlwaysScrollbarBehavior(),
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: settings.value?.themeMode ?? ThemeMode.system,
      home: const HomeShell(),
    );
```

## Steps

1. Add `AlwaysScrollbarBehavior` to `lib/app.dart`.
2. Add `scrollBehavior: const AlwaysScrollbarBehavior(),` to the `MaterialApp`.

## Check it

`dart analyze` exits clean. Then:

```
grep -c "AlwaysScrollbarBehavior" lib/app.dart
```
→ 3 (class, constructor, use)

```
grep -c "buildScrollbar" lib/app.dart
```
→ 1

## Don't touch

- Do not wrap individual lists in `Scrollbar`; the behavior covers them.
- Do not change the theme or any screen.
- No other changes.

## STOP if

- The code at the location in "Where" doesn't match the quoted excerpt (the codebase moved on since this plan was written).
- A check fails twice.

## When you're done

Every vertical list now shows a scrollbar on mobile while scrolling, so you can see your position and how much is left. Open History and scroll.
