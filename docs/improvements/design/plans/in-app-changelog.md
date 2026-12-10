# Fix: Users never learn what changed in a new version

> Follow the steps in order. Run every check. If anything in "STOP if"
> happens, stop and report instead of improvising.

- **Link**: https://flutterpro.design/details/md/in-app-changelog
- **Needs new dependency**: `package_info_plus` (reads the installed app version) and `pub_semver` (compares versions). Both are already resolved transitively in `pubspec.lock` at 10.2.2 and 2.2.1.

## Why

After an update the app opens straight into Today and says nothing about what changed, so shipped fixes and features go unnoticed. Showing a short "what's new" sheet the first time a new version opens closes that loop and lets users see that their feedback turned into changes.

## Where

The app has no changelog at all. The two places that must gain one:

```dart
// lib/ui/home_shell.dart:10
class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _index = 0;
```

```dart
// lib/data/repository.dart:58
  Future<String?> _getSetting(String key) async {
    final row = await (db.select(
      db.appSettings,
    )..where((table) => table.key.equals(key))).getSingleOrNull();
    return row?.value;
  }

  Future<void> _setSetting(String key, String value) async {
    await db
        .into(db.appSettings)
        .insertOnConflictUpdate(
          AppSettingsCompanion.insert(key: key, value: value),
        );
  }
```

The app already persists small preferences in the `app_settings` table, so the changelog reuses it instead of adding `shared_preferences`.

## The fix

Add a versioned changelog map, compare it with the last version the user saw, and show the unseen entries once in a bottom sheet. Never show it on first install: save the current version and skip.

### 1. Add the two dependencies

In `pubspec.yaml`, under `dependencies:` next to `intl: ^0.20.3`, add:

```yaml
  package_info_plus: ^10.2.2
  pub_semver: ^2.2.1
```

If either line already exists, keep the existing line instead of duplicating it.

### 2. Create the changelog data and comparison

Create `lib/core/changelog.dart`:

```dart
import 'package:pub_semver/pub_semver.dart';

/// User-facing release notes, newest first.
///
/// Add an entry for every release. Keys must be valid semantic versions that
/// match the `version` in `pubspec.yaml`.
const Map<String, List<String>> changelog = {
  '1.0.0': [
    'Autoprogression that adapts load, reps and effort to your equipment.',
    'Calendar-based training blocks with planned deloads.',
    'Local workout history, charts and personal records.',
  ],
};

/// Every change the user has not seen yet, oldest first.
///
/// Going from 1.0.0 to 1.2.0 returns the notes for 1.1.0 and 1.2.0, not just
/// the latest release.
List<String> unseenChanges({
  required String lastSeen,
  required String current,
}) {
  final lastSeenVersion = Version.parse(lastSeen);
  final currentVersion = Version.parse(current);
  final entries = changelog.entries.toList()
    ..sort((a, b) => Version.parse(a.key).compareTo(Version.parse(b.key)));

  final result = <String>[];
  for (final entry in entries) {
    final entryVersion = Version.parse(entry.key);
    if (entryVersion > lastSeenVersion && entryVersion <= currentVersion) {
      result.addAll(entry.value);
    }
  }
  return result;
}
```

### 3. Persist the last seen version

In `lib/data/repository.dart`, add the import at the top:

```dart
import 'package:package_info_plus/package_info_plus.dart';

import '../core/changelog.dart';
```

Add a key next to the existing setting keys (around line 43):

```dart
  static const changelogSeenVersionKey = 'changelog_seen_version';
```

Add these methods directly after `setDefaultRestSeconds` (around line 104):

```dart
  Future<String?> _appVersion() async {
    try {
      return (await PackageInfo.fromPlatform()).version;
    } catch (_) {
      // Plenty of tests and desktop runs have no platform plugin. The
      // changelog is optional, so never block the app on it.
      return null;
    }
  }

  /// Notes for versions newer than the last one the user dismissed.
  ///
  /// First install saves the current version and returns nothing.
  Future<List<String>> getUnseenChangelog() async {
    final current = await _appVersion();
    if (current == null) return const [];
    final lastSeen = await _getSetting(changelogSeenVersionKey);
    if (lastSeen == null) {
      await _setSetting(changelogSeenVersionKey, current);
      return const [];
    }
    if (lastSeen == current) return const [];
    final changes = unseenChanges(lastSeen: lastSeen, current: current);
    if (changes.isEmpty) {
      await _setSetting(changelogSeenVersionKey, current);
    }
    return changes;
  }

  Future<void> markChangelogSeen() async {
    final current = await _appVersion();
    if (current != null) {
      await _setSetting(changelogSeenVersionKey, current);
    }
  }
```

### 4. Show the sheet once after the first frame

In `lib/ui/home_shell.dart`, change the widget to a consumer widget and add the sheet. The file already imports `package:flutter/material.dart`; add:

```dart
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../state/providers.dart';
```

Replace the class header and state declaration with:

```dart
class HomeShell extends ConsumerStatefulWidget {
  const HomeShell({super.key});

  @override
  ConsumerState<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends ConsumerState<HomeShell> {
  int _index = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _showChangelog();
    });
  }

  Future<void> _showChangelog() async {
    final repository = ref.read(repositoryProvider);
    final changes = await repository.getUnseenChangelog();
    if (!mounted || changes.isEmpty) return;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (sheetContext) {
        final theme = Theme.of(sheetContext);
        return Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            2,
            20,
            24 + MediaQuery.viewPaddingOf(sheetContext).bottom,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                "What's new",
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 12),
              for (final change in changes)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('•  '),
                      Expanded(child: Text(change)),
                    ],
                  ),
                ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: () => Navigator.of(sheetContext).pop(),
                  child: const Text('Got it'),
                ),
              ),
            ],
          ),
        );
      },
    );
    await repository.markChangelogSeen();
  }
```

Leave the rest of `_HomeShellState` (`_visited`, `_select`, `_screenAt`, `build`) unchanged.

## Steps

1. Add `package_info_plus` and `pub_semver` to `pubspec.yaml`.
2. Create `lib/core/changelog.dart` with the map and `unseenChanges`.
3. In `lib/data/repository.dart`, add the imports, the `changelogSeenVersionKey` constant, `_appVersion`, `getUnseenChangelog`, and `markChangelogSeen`.
4. In `lib/ui/home_shell.dart`, convert `HomeShell` to `ConsumerStatefulWidget`, add `initState`, `_showChangelog`, and the sheet UI.

## Check it

`dart analyze` exits clean. Then:

```
grep -c "package_info_plus" pubspec.yaml
```
→ 1

```
grep -c "unseenChanges" lib/core/changelog.dart
```
→ 2 (declaration and use)

```
grep -c "getUnseenChangelog\|markChangelogSeen" lib/data/repository.dart
```
→ 2

```
grep -c "_showChangelog" lib/ui/home_shell.dart
```
→ 2 (scheduling and declaration)

## Don't touch

- Do not add `shared_preferences`: this app stores preferences in the existing `app_settings` table.
- Do not show the sheet on first install or when the version is unchanged.
- Do not add localization: the app is English-only.
- No refactors, renames, or cleanups beyond the fix.

## STOP if

- The code at any location in "Where" doesn't match the quoted excerpt (the codebase moved on since this plan was written).
- `PackageInfo.fromPlatform()` cannot be caught in a test environment without changing unrelated test setup.
- A check fails twice.

## When you're done

After an update the app now opens with a short "What's new" sheet listing everything the user missed, and never shows it on a fresh install. To see it, run the app with a stored `changelog_seen_version` lower than the current version, or temporarily set the stored value to `0.9.0`.
