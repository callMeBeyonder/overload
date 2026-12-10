# Overload

Overload is a local-first Flutter workout tracker with deterministic, equipment-aware autoprogression.

## Features

- Custom exercises, routines, rep ranges, and rest periods.
- Barbell, dumbbell, pure-bodyweight, and weighted-bodyweight progression.
- Per-set targets with actual load, reps, and RIR logging.
- Equipment-aware load ladders and plate breakdowns.
- Calendar-based training blocks with RIR ramps and planned deloads.
- Conservative re-entry mode after a training break.
- In-session rep suggestions that require explicit acceptance.
- Transparent “Why this target?” explanations.
- Local workout history, charts, and personal records.
- Android rest notifications and an in-app rest timer.
- No account, analytics, or cloud sync.

## Development

```bash
flutter pub get
flutter run
```

Verify changes:

```bash
dart run build_runner build
flutter analyze
flutter test
```

## Architecture

- `lib/domain/` — pure Dart progression, equipment, exercise-profile, and block logic.
- `lib/data/` — Drift database, migrations, repository, and seed data.
- `lib/state/` — Riverpod providers and controllers.
- `lib/ui/` — Flutter screens and workout controls.
- `test/` — engine, repository, migration, and widget regression tests.

The autoprogression design and scientific limitations are documented in
[`docs/autoprogression.md`](docs/autoprogression.md).

Profile-build startup and runtime performance using
[`docs/performance.md`](docs/performance.md).

## Android release signing

Release builds are never debug-signed. To create a signed production build, add
`android/key.properties`:

```properties
storeFile=/absolute/path/to/release.jks
storePassword=...
keyAlias=...
keyPassword=...
```

Without that file, release APKs remain unsigned and are intended only for local
verification. Android backup is disabled to preserve the app’s local-only data
promise.
