import 'package:pub_semver/pub_semver.dart';

/// User-facing release notes, newest first.
///
/// Add an entry for every release. Keys must be valid semantic versions that
/// match the `version` in `pubspec.yaml`.
const Map<String, List<String>> changelog = {
  '1.2.0': [
    'Redesigned interface with tactile keycap controls and smoother motion.',
    'Animated exercise figures with labeled tempo, slow motion, drag-to-scrub and custom movement templates.',
    'Recovery body map, six-week volume recap and PR badges on Today and History.',
    'Plate calculator can include a standard 20 kg bar and copy the breakdown.',
    'Export and restore complete JSON backups from Settings.',
  ],
  '1.1.0': [
    'Rest timer notifications gained Next set and +30s actions.',
    'Bodyweight trend and strength-score history charts in History.',
    'Compare progress photos side by side; calendar covers all history.',
    'Optional Health Connect sync for bodyweight and workouts (Settings).',
    'Set types, duration and distance exercises, left/right weights.',
    'Routine search and folders.',
  ],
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
