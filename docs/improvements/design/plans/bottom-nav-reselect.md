# Fix: Tapping the current tab again does nothing

> Follow the steps in order. Run every check. If anything in "STOP if"
> happens, stop and report instead of improvising.

- **Link**: https://flutterpro.design/details/md/bottom-nav-reselect
- **Needs new dependency**: none

## Why

Tapping the bottom navigation item you are already on is muscle memory for scrolling back to the top. Today the tap is swallowed by an early return, so users on a long History or Settings page have to swipe all the way up.

## Where

```dart
// lib/ui/home_shell.dart:25
  void _select(int index) {
    if (index == _index) return;
    Haptics.tap();
    setState(() {
      _visited.add(index);
      _index = index;
    });
  }
```

```dart
// lib/ui/home_shell.dart:34
  Widget _screenAt(int index) {
    if (!_visited.contains(index)) return const SizedBox.shrink();
    switch (index) {
      case 0:
        return TodayScreen(onManageRoutines: () => _select(1));
      case 1:
        return const RoutinesScreen();
      case 2:
        return const ProgressScreen();
      case 3:
        return const HistoryScreen();
      default:
        return const SettingsScreen();
    }
  }
```

## The fix

Keep one `ScrollController` per tab, wrap each tab in a `PrimaryScrollController` so its top-level list attaches automatically (the tab lists are vertical `ListView`s with no controller, and Flutter inherits the primary controller on mobile), and scroll to top on reselect.

### Target state of `_HomeShellState`

```dart
class _HomeShellState extends State<HomeShell> {
  int _index = 0;

  /// Tabs are built the first time they are opened. IndexedStack keeps every
  /// child alive, so building all five up front made History, Progress and
  /// Settings run their database queries before the app had even shown Today.
  final Set<int> _visited = {0};

  /// One controller per tab so a second tap on the current tab can scroll it
  /// back to the top.
  late final List<ScrollController> _tabControllers =
      List<ScrollController>.generate(5, (_) => ScrollController());

  @override
  void dispose() {
    for (final controller in _tabControllers) {
      controller.dispose();
    }
    super.dispose();
  }

  void _select(int index) {
    if (index == _index) {
      final controller = _tabControllers[index];
      if (controller.hasClients && controller.offset > 0) {
        Haptics.tap();
        controller.animateTo(
          0,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOutCubic,
        );
      }
      return;
    }
    Haptics.tap();
    setState(() {
      _visited.add(index);
      _index = index;
    });
  }

  Widget _screenAt(int index) {
    if (!_visited.contains(index)) return const SizedBox.shrink();
    final screen = switch (index) {
      0 => TodayScreen(onManageRoutines: () => _select(1)),
      1 => const RoutinesScreen(),
      2 => const ProgressScreen(),
      3 => const HistoryScreen(),
      _ => const SettingsScreen(),
    };
    return PrimaryScrollController(
      controller: _tabControllers[index],
      child: screen,
    );
  }
```

Leave `build` unchanged.

## Steps

1. In `lib/ui/home_shell.dart`, add the `_tabControllers` field and the `dispose` override to `_HomeShellState`.
2. Replace the early return in `_select` with the scroll-to-top branch.
3. Replace the `switch` statement in `_screenAt` with the `switch` expression wrapped in `PrimaryScrollController`.
4. Run `dart format lib/ui/home_shell.dart`.

## Check it

`dart analyze` exits clean. Then:

```
grep -c "_tabControllers" lib/ui/home_shell.dart
```
→ 5 (declaration, dispose loop, reselect read, `_screenAt`)

```
grep -c "PrimaryScrollController" lib/ui/home_shell.dart
```
→ 1

```
grep -c "controller.offset > 0" lib/ui/home_shell.dart
```
→ 1

## Don't touch

- Do not add controllers to the individual tab screens: the primary controller is inherited by their top-level lists.
- Do not change the `_visited` lazy-tab behavior.
- No other changes.

## STOP if

- The code at any location in "Where" doesn't match the quoted excerpt (the codebase moved on since this plan was written).
- Flutter reports that one controller is attached to multiple scroll views when running the app.
- A check fails twice.

## When you're done

Tapping the tab you are already on scrolls that page back to the top with a short animation and a tap haptic. Open History, scroll down, and tap History again.
