# Fix: Settings shows a hardcoded version with no build number

> Follow the steps in order. Run every check. If anything in "STOP if"
> happens, stop and report instead of improvising.

- **Link**: https://flutterpro.design/details/md/show-app-version
- **Needs new dependency**: `package_info_plus` (already resolved transitively at 10.2.2 in `pubspec.lock`)

## Why

When a user reports a bug, the first question is which build they are on. Settings currently prints the literal string `Version 1.0.0 · kg only`, which will drift from `pubspec.yaml` and never shows the build number.

## Where

```dart
// lib/ui/settings_screen.dart:255
                                Text(
                                  'Version 1.0.0 · kg only',
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: theme.colorScheme.onSurfaceVariant,
                                  ),
                                ),
```

## The fix

Read the real package metadata and render it in the same dim style.

### 1. Add the dependency

In `pubspec.yaml`, under `dependencies:`, add (keep an existing line if present):

```yaml
  package_info_plus: ^10.2.2
```

### 2. Replace the hardcoded text

At `lib/ui/settings_screen.dart:255`, replace the `Text` shown above with:

```dart
                                const _VersionIndicator(),
```

### 3. Add the widget

At the end of `lib/ui/settings_screen.dart`, add:

```dart
/// The real version and build number, read from the installed package.
class _VersionIndicator extends StatefulWidget {
  const _VersionIndicator();

  @override
  State<_VersionIndicator> createState() => _VersionIndicatorState();
}

class _VersionIndicatorState extends State<_VersionIndicator> {
  String? _label;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final info = await PackageInfo.fromPlatform();
      if (!mounted) return;
      setState(() {
        _label = 'Version ${info.version} (${info.buildNumber}) · kg only';
      });
    } catch (_) {
      // Tests and unsupported platforms have no package metadata.
      if (!mounted) return;
      setState(() => _label = 'kg only');
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_label == null) return const SizedBox.shrink();
    return Text(
      _label!,
      style: Theme.of(context).textTheme.bodySmall?.copyWith(
        color: Theme.of(context).colorScheme.onSurfaceVariant,
      ),
    );
  }
}
```

Add the import at the top of `settings_screen.dart`:

```dart
import 'package:package_info_plus/package_info_plus.dart';
```

## Steps

1. Add `package_info_plus` to `pubspec.yaml`.
2. Replace the hardcoded version `Text` with `_VersionIndicator`.
3. Add the widget and the import.

## Check it

`dart analyze` exits clean. Then:

```
grep -c "package_info_plus" pubspec.yaml
```
→ 1

```
grep -c "Version 1.0.0" lib/ui/settings_screen.dart
```
→ 0

```
grep -c "_VersionIndicator" lib/ui/settings_screen.dart
```
→ 3 (use, class, state factory)

## Don't touch

- Do not add Shorebird or a patch number: this app does not use Shorebird.
- Do not add a second version display elsewhere; the About card is the place.
- No other changes.

## STOP if

- The code at the location in "Where" doesn't match the quoted excerpt (the codebase moved on since this plan was written).
- A check fails twice.

## When you're done

Settings now shows the actual version and build number of the installed app, so bug reports can name the build. Open Settings and look at the About card.
