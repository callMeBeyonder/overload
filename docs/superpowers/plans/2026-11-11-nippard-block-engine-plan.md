# Nippard-style block engine — implementation plan

- **Design:** [`../specs/2026-11-11-nippard-block-engine-design.md`](../specs/2026-11-11-nippard-block-engine-design.md)
- **Date:** 2026-11-11
- **Status:** Complete — block engine, all UI surfaces including Settings, boundary/migration checks, and manual UI checklist passed
- **Scope:** the first three borrows — block/week metadata and planned deload, weekly RIR ramp, graded adjustment ladder.
- **Out of scope:** training-max/anchor separation, per-set RIR ramps, top-set/back-off prescriptions, set-threshold volume autoregulation, AMRAP/calibration sets, per-exercise progression schemes, a full program builder, 1RM testing, strength peaking.

## 0. Working rules

- Preserve the legacy engine exactly when `block == null`. The new rules activate only through a `BlockContext`.
- Keep `lib/domain/autoprogression.dart` and `lib/domain/training_block.dart` pure Dart. No Flutter imports in either file.
- Do not add dependencies. Do not hand-edit `lib/data/database.g.dart`; regenerate it with `build_runner`.
- This folder is not a git repository. Use the verification checkpoints below instead of commits. Do not initialize git unless the user asks.
- Keep the blast radius to the block feature, its schema, engine, repository, providers, UI, and tests. Do not refactor unrelated screens or rename existing APIs.
- Test-helper decision: duplicate the small `_set`, `_sets`, and `run` helpers in `test/autoprogression_block_test.dart` rather than extracting them from the legacy suite. The legacy file stays untouched, which keeps the regression signal clean.
- Do not use the design doc's "34 engine tests" as a count. The suite is larger. Use the test runner's actual output.

## 1. Baseline gate (do this first)

### 1.1 The current baseline is not green

On 2026-11-11, `flutter test --reporter compact` finished with **92 passed, 1 failed** (exit status 1):

```
test/autoprogression_sim_test.dart:156
Expected: a value greater than <30>
  Actual: <30.0>
```

This is pre-existing and unrelated to the block feature. The design doc assumes the old suite is green; it is not. Do not build the block layer on top of a false green baseline.

**Phase 0 resolution (2026-11-11):** the 42 kg e1RM lifter needs a longer horizon than 12 sessions to clear the expanded 12-rep target at 30 kg. With 16 sessions the simulation earns the 34 kg jump; the test now uses 16 sessions with a comment. No engine behavior changed. Result: `flutter test` 93/93 passed; `flutter analyze` clean.

### 1.2 Reproduce and triage

Run only the failing test first:

```bash
flutter test test/autoprogression_sim_test.dart \
  --plain-name "a progressing lifter adds load or reps without leaving the ladder"
```

Inspect the simulation's `actions`, `weights`, and `reps`. The test currently starts a lifter at `startE1rm: 42`, `startWeight: 30`, with a 6–10 range and 12 sessions. Determine which is true:

1. **The scenario is too ambitious for the current coarse-jump tuning.** The 30 → 34 kg jump is 13.3%; the engine may keep expanding to 11–12 reps instead of loading. If so, make the simulation represent a lifter who can clear the next load (for example, a higher start e1RM or more sessions), with a comment explaining the scenario. Do not merely weaken the assertion.
2. **The engine has a real coarse-jump/prediction defect.** If the scenario should clearly load-jump under the current rules, fix that defect in a separate, minimal change before Phase 2. Do not mix that fix into the block commits.

Write the decision in this plan's Phase 0 checkpoint notes (or a short comment in the test). If neither is resolved, stop and report the blocker. The block feature cannot claim "existing tests stay green" while this is open.

### 1.3 Static baseline

Run and record:

```bash
flutter analyze
```

The design expects it clean. If there are existing analyzer findings, list them before touching the feature so new findings are distinguishable.

### 1.4 Gate 0 exit criteria

- [x] The failing simulation is fixed, or the scenario is corrected with a written rationale, or the user explicitly accepts it as a known pre-existing failure.
- [x] `flutter test` is green except for any explicitly accepted known failure.
- [x] `flutter analyze` baseline is recorded.
- [x] No block-feature code has been written yet.

## 2. File map

### New files

| File | Purpose |
| --- | --- |
| `lib/domain/training_block.dart` | `TrainingBlock`, `BlockContext`, default ramps, normalization, week/RIR math. |
| `lib/ui/widgets/block_pill.dart` | Shared block/deload/paused pill and `withBlockReason` helper. |
| `test/training_block_test.dart` | Pure model tests. |
| `test/autoprogression_block_test.dart` | Block-mode engine tests. |
| `test/block_pill_test.dart` | Widget tests for the pill. |
| `test/repository_block_test.dart` | Drift/repository tests, if the native test harness works. |
| `test/repository_progression_flow_test.dart` | End-to-end repository flows for barbell and dumbbell live adjustments through the next workout target. |
| `test/active_workout_adjustment_test.dart` | Widget test that logs a stronger set through the active-workout screen and checks the adjustment banner. |

### Modified files

| File | Change |
| --- | --- |
| `lib/data/database.dart` | `TrainingBlocks` table, `WorkoutSessions.blockId/blockWeek`, `ExerciseProgressRows.deloadCooldown`, schema v3, migration. |
| `lib/data/database.g.dart` | Regenerated only. |
| `lib/domain/models.dart` | New fields on `WorkoutSession`, `ExerciseProgress`, `SessionDetail`, `WorkoutPreview`; import `training_block.dart`. |
| `lib/domain/autoprogression.dart` | `AutoGrade`, `plannedDeload`, block/cooldown params, planned deload, block RIR, graded ladder, `.every` top hit in block mode. |
| `lib/data/repository.dart` | Block CRUD/rotation, preview override, session snapshot, finish wiring, session-detail block. |
| `lib/state/providers.dart` | `activeBlockProvider`. |
| `lib/ui/today_screen.dart` | Block pill. |
| `lib/ui/progress_screen.dart` | Block line and block reason in the why sheet. |
| `lib/ui/active_workout_screen.dart` | Header chip and deload banner. |
| `lib/ui/settings_screen.dart` | Training-block card with pause/resume/start. |
| `lib/ui/session_detail_screen.dart` | Week label in the summary header. |
| `test/autoprogression_sim_test.dart` | Optional `BlockContext` parameter and 12-week block simulation. |

## 3. Phase 1 — pure domain model

### 3.1 Create `lib/domain/training_block.dart`

Implement the model exactly as designed, with `Equatable`.

```dart
class TrainingBlock extends Equatable {
  const TrainingBlock({
    required this.id,
    required this.name,
    required this.startedAt,
    required this.lengthWeeks,
    required this.deloadWeek,
    required this.rirRamp,
    this.pausedAt,
    this.pausedWeek,
    this.completedAt,
  });

  final int id;
  final String name;
  final DateTime startedAt;
  final int lengthWeeks;   // 4..8
  final int deloadWeek;    // 1..lengthWeeks
  final List<int> rirRamp; // lengthWeeks entries, 0..6
  final DateTime? pausedAt;
  final int? pausedWeek;
  final DateTime? completedAt;

  bool get isActive => completedAt == null;
  bool get isPaused => pausedAt != null;
  int get scheduledDays => lengthWeeks * 7;
  DateTime get scheduledEnd => startedAt.add(Duration(days: scheduledDays));

  int weekFor(DateTime now);
  int rirForWeek(int week);
  BlockContext contextFor(int week, {bool? isPaused});
}
```

Implementation rules:

- `weekFor`:
  - completed block → `lengthWeeks`;
  - paused → `(pausedWeek ?? 1).clamp(1, lengthWeeks)`;
  - `now` before `startedAt` → 1;
  - otherwise `(now.difference(startedAt).inDays ~/ 7 + 1).clamp(1, lengthWeeks)`.
- `rirForWeek` clamps the week index, then clamps the ramp value to `0..6`.
- `contextFor(week, {bool? isPaused})` builds `BlockContext` with `isPaused: isPaused ?? this.isPaused` and `targetRir: rirForWeek(week)`.
- `scheduledEnd` is based on `startedAt`; resume shifts `startedAt`, so the remaining days are preserved.
- `BlockContext` has `blockId`, `week`, `lengthWeeks`, `deloadWeek`, `targetRir`, `isPaused`; `isDeload`, `weeksUntilDeload`, and `label` (`Paused · Week 3 of 6` / `Week 3 of 6`).

Add constants and normalization:

```dart
const defaultBlockLengthWeeks = 6;
const defaultDeloadWeek = 6;

const Map<int, List<int>> defaultRirRamps = {
  4: [3, 2, 1, 4],
  5: [3, 2, 1, 0, 4],
  6: [3, 2, 2, 1, 0, 4],
  7: [3, 2, 2, 1, 1, 0, 4],
  8: [3, 3, 2, 2, 1, 1, 0, 4],
};

List<int> normalizeRirRamp(List<int> ramp, int lengthWeeks);
```

`normalizeRirRamp`:

- Clamp `lengthWeeks` to `4..8`; use 6 for an unsupported value.
- Use the default ramp for that length when the supplied ramp is empty, has the wrong length, contains a value outside `0..6`, or does not end in 4.
- Otherwise clamp each entry to `0..6` and return a fresh list.
- Do not mutate the input.

### 3.2 Tests — `test/training_block_test.dart`

Cover:

1. `weekFor`: 2026-01-01 start, 6 weeks → Jan 1 = 1, Jan 8 = 2, Feb 5 = 6, Feb 12 = 6 (clamped); `scheduledEnd` is Feb 12.
2. `weekFor` before the start → 1; after the end → `lengthWeeks`.
3. Pause on week 3; advancing 10 days keeps week 3. Resume shifts `startedAt` by the pause duration and keeps the remaining days.
4. Default ramps for lengths 4–8 match the table; last entry is 4.
5. Custom ramp for a 4-week block: `[2, 1, 4, 4]` → weeks 1, 2, 3, 4 = 2, 1, 4, 4.
   - Note: the design's test 6.2 #7 uses `[2, 1, 4]`, which is a 3-week block and outside the model's 4–8 range. Use the 4-week form; this is the plan's call.
6. Out-of-range values, wrong length, empty, and a wrong final value all fall back to the default table.
7. Completed block `weekFor` returns `lengthWeeks`.
8. `BlockContext`: normal/deload/paused labels, `isDeload`, `weeksUntilDeload`.
9. `contextFor` uses the right RIR and paused flag; an explicit `isPaused: false` wins.
10. `normalizeRirRamp` does not mutate its input.

Verification:

```bash
flutter test test/training_block_test.dart
flutter analyze
```

Checkpoint: no imports from `data/`, `state/`, or `ui/`; analyzer clean.

**Phase 1 checkpoint (2026-11-11):** `lib/domain/training_block.dart` and `test/training_block_test.dart` added; 14 focused tests pass; full suite 107/107; `flutter analyze` clean.

## 4. Phase 2 — persistence, models, mapping

### 4.1 Schema — `lib/data/database.dart`

Add:

```dart
@DataClassName('TrainingBlockRow')
class TrainingBlocks extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text().withDefault(const Constant('Block'))();
  DateTimeColumn get startedAt => dateTime()();
  IntColumn get lengthWeeks => integer().withDefault(const Constant(6))();
  IntColumn get deloadWeek => integer().withDefault(const Constant(6))();
  TextColumn get rirRampJson =>
      text().withDefault(const Constant('[3,2,2,1,0,4]'))();
  DateTimeColumn get pausedAt => dateTime().nullable()();
  IntColumn get pausedWeek => integer().nullable()();
  DateTimeColumn get completedAt => dateTime().nullable()();
}
```

- `WorkoutSessions`: `blockId` (`integer().nullable().references(TrainingBlocks, #id)()`), `blockWeek` (`integer().nullable()()`).
- `ExerciseProgressRows`: `deloadCooldown` (`integer().withDefault(const Constant(0))()`).
- Add `TrainingBlocks` to `@DriftDatabase(tables: [...])`.
- `schemaVersion => 3`.
- In `onUpgrade`, after the existing `< 2` block:

```dart
if (from < 3) {
  await migrator.createTable(trainingBlocks);
  await migrator.addColumn(workoutSessions, workoutSessions.blockId);
  await migrator.addColumn(workoutSessions, workoutSessions.blockWeek);
  await migrator.addColumn(
    exerciseProgressRows,
    exerciseProgressRows.deloadCooldown,
  );
}
```

If Drift refuses to add the nullable FK column on an existing table, add `blockId` without the `references` clause and keep the relation in code. Record the deviation; do not hand-edit generated SQL.

Regenerate:

```bash
dart run build_runner build --delete-conflicting-outputs
```

### 4.2 Models — `lib/domain/models.dart`

- `WorkoutSession`: add `this.blockId`, `this.blockWeek`; include both in `props`.
- `ExerciseProgress`: add `this.deloadCooldown = 0`; include it in `props`.
- `SessionDetail`: add `this.block` (`BlockContext?`); include it in `props`.
- `WorkoutPreview`: add `this.block` (`BlockContext?`); include it in `props`.
- Add `import 'training_block.dart';`.

Keep all new constructor parameters optional so existing call sites compile. Populate `SessionDetail.block` and `WorkoutPreview.block` in Phase 4; null is valid until then.

### 4.3 Mapping — `lib/data/repository.dart`

- `_mapSession`: map `row.blockId`, `row.blockWeek`.
- `_mapProgress`: map `row.deloadCooldown`.
- Add `_mapTrainingBlock(TrainingBlockRow row)`:
  - decode `rirRampJson` with `jsonDecode`; use `normalizeRirRamp` for safety;
  - return `TrainingBlock(...)`.
- Add a private `_mapBlockContext(TrainingBlock block, int week)` or use `block.contextFor(week)`.
- Do not wire the preview/finish flows yet; Phase 4 does that.

### 4.4 Migration test

If the test harness supports it, add `test/repository_block_test.dart` with:

```dart
final db = AppDatabase.forTesting(NativeDatabase.memory());
final repo = GymRepository(db);
```

Test that a v2-shaped database upgrades to v3 and keeps existing rows. If `NativeDatabase.memory()` cannot load SQLite on this Windows setup, do not add a dependency just to force it. Record the blocker; cover the pure model and engine first, and do a manual migration check before declaring the feature done. The design allows repository tests to be a follow-up, but the migration must be checked one way or another.

### 4.5 Verification

```bash
dart run build_runner build --delete-conflicting-outputs
flutter analyze
flutter test test/training_block_test.dart
flutter test
```

The full suite should match Gate 0: no new failures. The legacy engine tests must not change behavior.

Checkpoint: schema generation succeeds; app still compiles; no UI changes yet.

**Phase 2 checkpoint (2026-11-12):** schema v3, `TrainingBlocks`, session block snapshot columns, and `deloadCooldown` added; Drift regenerated; in-memory v2→v3 migration test passes (existing rows preserved, block defaults and snapshot mapping verified); full suite 108/108; `flutter analyze` clean.

## 5. Phase 3 — engine

### 5.1 API surface — `lib/domain/autoprogression.dart`

Add:

```dart
enum AutoGrade {
  largeMiss,
  smallMiss,
  hold,
  smallProgress,
  largeProgress,
}
```

- Add `AutoAction.plannedDeload`.
- Add `AutoGrade? grade` to `AutoPrescription` (optional, default null) and include it in `props`.
- `AutoPrescription.deloaded` becomes true for `AutoAction.deload` and `AutoAction.plannedDeload`.
- Add to `nextPrescription`:

```dart
BlockContext? block,
int deloadCooldown = 0,
```

- Add to `initialPrescription`:

```dart
BlockContext? block,
```

- Add the RIR resolver:

```dart
int _targetRir({
  required BlockContext? block,
  required int effortPhase,
  required int deloadCooldown,
  required int startingRir,
}) {
  if (deloadCooldown > 0) return 3;
  if (block != null) return block.targetRir.clamp(0, 6);
  return rirForPhase(effortPhase);
}
```

Rules:

- Planned deload: RIR 4, independent of the ramp.
- Reactive deload: RIR 3; the repository persists `deloadCooldown = 1`.
- Hold after a large miss: RIR `max(block.targetRir, 2)`.
- In block mode, `effortPhase` never advances; keep it 0.
- In legacy mode, do not change the existing effort-wave behavior.

### 5.2 Block RIR and planned deload

`initialPrescription`:

- If `block?.isDeload == true`: `reps = low` (repMin), `rir = 4`.
- Otherwise: `rir = block?.targetRir ?? targetRir ?? startingRir`, `reps = midpoint`.
- Keep the existing weight/bodyweight/at-max logic.
- Add a `Block` reason when `block != null`; add the planned-deload reason when deloading.
- `grade = null`.

`nextPrescription`:

- Replace the incomplete/mixed fallback RIR with `_targetRir(...)`; do not bypass the cooldown.
- After a complete exercise with a weighted top set, and after the `weight`/`analysisSets` calculations, check the planned deload before grading:

```dart
if (block?.isDeload == true) {
  return hold(
    action: AutoAction.plannedDeload,
    weight: weight,
    reps: List<int>.filled(count, low),
    rirs: List<int>.filled(count, 4),
    nextFailureCount: 0,
    nextPhase: 0,
    explanation: AutoExplanation(
      headline: 'Planned deload — week ${block!.week} of ${block.lengthWeeks}',
      summary: 'Same load, ${low} reps, RIR 4. This week does not feed progression.',
      reasons: [
        AutoReason(title: 'Block deload', detail: '...'),
        AutoReason(title: 'Same load', detail: '...'),
        AutoReason(title: 'No progression', detail: '...'),
      ],
      benchmark: benchmark,
      equipmentNote: note,
    ),
  );
}
```

Set `grade` null for the planned deload. The `hold` helper needs an optional `grade` parameter, or construct the `AutoPrescription` directly so `grade` is null.

- A planned deload wins over any reactive deload in the same week.
- No failure-count change and no `deloadCooldown` write.

### 5.3 Grade calculation

Compute `lastSetDelta` from the last analysis set, not the last completed set (a back-off is volume):

```dart
final last = analysisSets.last;
final lastSetDelta =
    (last.actualReps ?? last.targetReps) +
        (last.actualRir ?? last.targetRir) -
        (last.targetReps + last.targetRir);
```

`topHit`:

```dart
final topHit = block != null
    ? analysisSets.every(
        (set) => (set.actualReps ?? set.targetReps) >= high,
      )
    : actualReps.any((reps) => reps >= high) ||
        targetReps.any((reps) => reps >= high);
```

Grade only in block mode. Legacy keeps the existing branches and leaves `grade` null.

```dart
final progressCondition =
    averageTargetDelta >= 0 &&
    averageBenchmarkDelta >= 0 &&
    consistentProgress &&
    lastSetDelta >= -1;

final dominant =
    averageBenchmarkDelta >= 1.0 &&
    bestBenchmarkDelta >= 2 &&
    positiveBenchmarkSets == analysisCount &&
    lastSetDelta >= 0 &&
    confidence >= 0.5;

final AutoGrade grade;
if (averageTargetDelta <= -1.5 ||
    (belowMinimum && averageTargetDelta < 0)) {
  grade = AutoGrade.largeMiss;
} else if (averageTargetDelta <= -1.0) {
  grade = AutoGrade.smallMiss;
} else if (progressCondition && dominant) {
  grade = AutoGrade.largeProgress;
} else if (progressCondition) {
  grade = AutoGrade.smallProgress;
} else {
  grade = AutoGrade.hold;
}
```

- `lastSetDelta < -1` caps a positive average at `hold`.
- `confidence < 0.5` degrades `largeProgress` to `smallProgress`.
- A single analysis set must beat the benchmark by 2 and hold its RIR for `largeProgress`.

### 5.4 Action mapping

Use the existing `hold` helper and `deloadPrescription` where possible, adding `grade` to `AutoPrescription`.

- `largeMiss`:
  - `failures = failureCount + 1`.
  - `failures >= 2` → existing reactive deload (RIR 3, load drop if available). Set grade `largeMiss`; the repository writes `deloadCooldown = 1`.
  - otherwise hold the same weight/reps; RIR `max(block.targetRir, 2)`; `failureCount = failures`; grade `largeMiss`.
- `smallMiss`:
  - `failures = failureCount + 1`.
  - `failures >= 2` → reactive deload; grade `smallMiss`.
  - otherwise trim one rep per set (`max(low, sessionReps[i] - 1)`); RIR block target; `failureCount = failures`; grade `smallMiss`.
- `hold`:
  - same weight and reps; RIR block target; `failureCount = 0`; grade `hold`.
- `smallProgress`:
  - if `topHit`: load-jump/expand/max-load path with one-rep extension;
  - otherwise add one rep per set with the existing addReps arithmetic (`min(high, max(sessionReps[i], topActualMax) + 1)`);
  - RIR block target; `failureCount = 0`; grade `smallProgress`.
- `largeProgress`:
  - if `topHit`: load-jump/expand/max-load path with two-rep extension;
  - otherwise add two reps per set, capped at
    `min(high + profile.coarseJumpRepExtension, max(sessionReps[i], topActualMax) + 2)`;
  - RIR block target; `failureCount = 0`; grade `largeProgress`.

Load-jump/expand/max-load path (block mode only):

- `nextLoad == null` (max load or bodyweight):
  - `smallProgress` extends one rep; `largeProgress` extends two, capped at `high + profile.maxRepExtension`;
  - RIR = block target; do not run the legacy 3→2→1→0 effort wave;
  - action `maxLoadReps` or `maxLoadHeld`.
- `topHit` and predicted reps at the next load ≥ `low + profile.repBuffer`: jump to the next load; reset reps to `low`; RIR block target; action `loadJump`.
- `topHit`, prediction below the buffer, and range not already extended: use the **existing expand arithmetic** (+1 per session, capped at `high + profile.coarseJumpRepExtension`); RIR block target; action `expandRepRange`. Do not jump the whole extension in one step.
- Range already extended: jump load.

Reactive deload (`deloadPrescription`):

- Keep the existing deload load calculation and reset reps to `low`.
- RIR 3.
- `failureCount = 0`, `effortPhase = 0`.
- action `AutoAction.deload`; grade = the triggering `largeMiss`/`smallMiss`.
- The repository writes `deloadCooldown = 1`.

Legacy isolation:

- `block == null` → no grade, no planned deload, no cooldown effect, `.any` top hit, existing max-load effort wave.
- Existing tests must pass unchanged. Do not change the existing branch order or thresholds in legacy mode.

### 5.5 Engine tests — `test/autoprogression_block_test.dart`

The design's §6.1–§6.3 is the full acceptance matrix. The cases below are the engine-level subset that belongs in this file; the block rotation, preview, snapshot, and week-boundary cases from §6.1 are covered by the Phase 4 repository tests and the Phase 6 manual check.

Duplicate the legacy `_set`, `_sets`, and `run` helpers, then add a block helper:

```dart
BlockContext ctx({
  int week = 1,
  int lengthWeeks = 6,
  int deloadWeek = 6,
  int? targetRir,
  bool isPaused = false,
}) => BlockContext(
  blockId: 1,
  week: week,
  lengthWeeks: lengthWeeks,
  deloadWeek: deloadWeek,
  targetRir: targetRir ?? const [3, 2, 2, 1, 0, 4][week - 1],
  isPaused: isPaused,
);
```

Use explicit target RIRs that match the block week. Do not rely on the legacy helper's `targetRir = 2` default or `effortPhase = 1` default.

Test groups and cases:

**Initial prescription with a block**

1. Week 3: midpoint at RIR 2.
2. Week 6 deload: `repMin` at RIR 4.
3. Bodyweight deload: zero added weight, `repMin`, RIR 4.
4. Block reason appears in the explanation.

**RIR ramp**

5. Week 1 (`3`) matching target adds a rep but keeps `nextRirs [3,3,3]`.
6. Week 2 (`2`): `nextRirs [2,2,2]`.
7. Week 4 (`1`): `nextRirs [1,1,1]`.
8. Week 5 (`0`): `nextRirs [0,0,0]`; explanation warns about RIR 0.
9. Week 6 deload: `nextRirs [4,4,4]`.
10. Max load with block week 3: `nextRirs [2,2,2]`; no 3→2→1→0 effort wave; `effortPhase` stays 0.
11. Custom 4-week ramp `[2,1,4,4]`: week 1 → 2, week 2 → 1, week 3 → 4.
12. Reactive deload cooldown: after a reactive deload, the next session uses RIR 3; then the block RIR resumes.
13. RIR clamp: out-of-range ramp values clamp; invalid ramp falls back to the default table.

**Planned deload**

14. Week 6, good session: `plannedDeload`, same weight, `repMin`, RIR 4, failure count 0, grade null.
15. Week 6, bad session: still `plannedDeload`; no reactive deload; failure count 0.
16. Week 6 at bodyweight: weight unchanged, `repMin`, RIR 4.
17. Week 6 at max load: weight unchanged, `repMin`, RIR 4.
18. Planned deload resets phase/failure count and does not write a cooldown.

**Graded ladder**

19. `smallProgress` (+1): all sets at target, average benchmark ≥ 0, last-set delta 0, confidence 0.5 → `addReps`, +1.
20. `largeProgress` (+2) below the top: all sets beat target by 1, best benchmark +2, last-set delta 0, confidence 0.7, not at `high` → +2, capped at `high + coarseJumpRepExtension`.
21. `largeProgress` at the top: all sets at `high`, dominant, predicted next load enough → load jump, reps reset to `low`, RIR = block RIR.
22. `largeProgress` at the top with a coarse jump → expand the range, not a load jump.
23. `largeProgress` capped: current reps 10, high 10, coarse extension 2, +2 → 12, not 14.
24. `smallProgress` with a hard last set: average positive but last-set delta −2 → `hold`, no rep increase.
25. `largeProgress` with low confidence: dominant numbers but confidence 0.2 → `smallProgress`, +1 only.
26. `hold` (0): within one rep of target, no benchmark consistency → `hold`, same target, failure count 0.
27. `smallMiss` (−1): average target delta −1.0 → `smallMiss`, trim 1 rep, failure count 1.
28. `largeMiss` (−2): average target delta −1.5 or below minimum with a negative average → `largeMiss`, hold once; second consecutive → reactive deload.
29. One top set only: if the other analysis sets are below `high`, `topHit` is false and there is no load jump. This is the `.any` → `.every` change.
30. Back-off sets: the top set drives the grade; lighter back-offs are volume and do not drag the average.
31. Warm-up sets ignored; incomplete/mixed-weight sessions are not graded.
32. Legacy: `block: null` keeps the old thresholds, `.any` top hit, and no grade.
33. JSON: the grade reason round-trips through `AutoExplanation`; `AutoPrescription.grade` is not persisted.

Verification:

```bash
flutter test test/autoprogression_block_test.dart
flutter test test/autoprogression_test.dart
flutter analyze
```

### 5.6 Simulation

Extend `_simulate` with `BlockContext? block` and an optional week loop:

- For a 12-week block simulation, pass week contexts 1–5, then deload week 6, then a new block's week 1 for weeks 7–12.
- Assert:
  - weeks 1–5 RIR `3,2,2,1,0`;
  - week 6 is a planned deload;
  - week 7 is RIR 3;
  - weights stay on the equipment ladder;
  - reps stay within `repMin..repMax + extension`.
- The existing three simulations run with `block: null` and must keep their current behavior (after Gate 0).

Verification:

```bash
flutter test test/autoprogression_sim_test.dart
```

Checkpoint: engine tests pass; legacy suite matches Gate 0; no repository/UI wiring yet.

**Phase 3 checkpoint (2026-11-12):** block-aware engine and graded ladder implemented in `lib/domain/autoprogression.dart`; `AutoGrade`, `AutoAction.plannedDeload`, planned/reactive deloads, cooldown RIR, `.every` top-hit detection, and grade explanations added; 31 block tests and a 12-week block simulation pass; legacy tests unchanged; full suite 140/140; `flutter analyze` clean. No repository/UI wiring yet.

## 6. Phase 4 — repository and state

### 6.1 Block methods — `lib/data/repository.dart`

Add:

```dart
Future<TrainingBlock?> getActiveBlock();
Future<TrainingBlock> ensureActiveBlock({DateTime? now});
Future<BlockContext?> currentBlockContext({DateTime? now});
Future<TrainingBlock> startNewBlock({int lengthWeeks = 6, DateTime? now});
Future<void> pauseActiveBlock({DateTime? now});
Future<void> resumeActiveBlock({DateTime? now});
```

Implementation:

- `getActiveBlock`: newest row with `completedAt == null`; order by `startedAt` desc, then `id` desc; limit 1; map with `_mapTrainingBlock`.
- `ensureActiveBlock`:
  1. Read the latest non-completed block.
  2. If none, insert a default block: `name: 'Block ${allBlocks.length + 1}'`, `startedAt: now`, `lengthWeeks: 6`, `deloadWeek: 6`, `rirRampJson: jsonEncode(defaultRirRamps[6])`.
  3. If paused, return unchanged.
  4. While `!now.isBefore(block.scheduledEnd)`: mark the block completed, insert a new block starting at `block.scheduledEnd` with the same length/ramp and the next block name; repeat. Add a sanity guard (for example, 520 iterations) and throw a clear `StateError` if it trips.
  5. Return the active block.
- `currentBlockContext`:
  - `final block = await ensureActiveBlock(now: now);`
  - `final week = block.weekFor(now ?? DateTime.now());`
  - return `block.contextFor(week)`.
- `startNewBlock`:
  - Mark any active non-completed block completed at `now`.
  - Insert a new block `startedAt: now`, `lengthWeeks` (clamp 4–8; default 6), `deloadWeek: lengthWeeks`, `rirRampJson: defaultRirRamps[lengthWeeks]`, next name.
  - Do not reset `ExerciseProgressRows`; weights/reps carry over.
  - Return the new block.
- `pauseActiveBlock`:
  - Call `ensureActiveBlock(now: now)` first; no-op if it is paused.
  - Write `pausedAt: now`, `pausedWeek: block.weekFor(now)`.
- `resumeActiveBlock`:
  - Get the active block; no-op if null or not paused.
  - Shift `startedAt = startedAt.add(now.difference(pausedAt!))`; clear `pausedAt` and `pausedWeek`.
  - Do not force a rotation here; the shifted block preserves its remaining days.

Name the blocks `Block 1`, `Block 2`, etc. If IDs are not contiguous because of future deletions, the visible label can fall back to `Block ${block.id}`; v1 has no block deletion.

### 6.2 Preview and start

`getWorkoutPreview(routineId)`:

- `final block = await currentBlockContext();`
- Stored progress:
  - `weight = progress.nextWeight ?? startingWeight`;
  - `reps = _fitReps(progress.nextReps, view.sets, view.repMin, view.repMax)`;
  - if `block?.isDeload == true`: `reps = List.filled(view.sets, view.repMin)`, `rirs = List.filled(view.sets, 4)`, and generate a planned-deload `whyJson`;
  - else `rirs = block == null ? _fitRirs(progress.nextRirs, view.sets) : List<int>.filled(view.sets, progress.deloadCooldown > 0 ? 3 : block.targetRir)`;
  - keep the stored `whyJson` for normal weeks; the current block line is added by the UI. Do not show a stale RIR.
- No progress:
  - `initialPrescription(..., targetRir: block?.targetRir, block: block)`.
  - On a deload week, the initial target is `repMin` at RIR 4.
- Return `WorkoutPreview(routine: routine, exercises: exercises, block: block)`.

`startWorkout`:

- Use `preview.block` to write `blockId: Value(preview.block?.blockId)` and `blockWeek: Value(preview.block?.week)` on `WorkoutSessionsCompanion.insert`.
- Set logs keep using `item.nextReps` / `item.nextRirs`, which already reflect the block.

### 6.3 Finish

`finishWorkout(sessionId)`:

- Read the session first.
- Resolve the session's block:
  - `blockId = session.blockId`;
  - if null, use `getActiveBlock()` (pre-migration fallback);
  - `week = session.blockWeek ?? block.weekFor(session.startedAt)`;
  - `blockContext = block?.contextFor(week)`.
- Pass `block: blockContext` and `deloadCooldown: progress?.deloadCooldown ?? 0` into `nextPrescription`.
- Persist `deloadCooldown`:
  - `outcome.action == AutoAction.deload` → 1;
  - `outcome.action == AutoAction.plannedDeload` → 0;
  - `repeatIncomplete` or `repeatMixedWeights` → keep the old cooldown; the exercise was not fully scored;
  - otherwise `max(0, (progress?.deloadCooldown ?? 0) - 1)`.
- Keep the existing inserts for next weight/reps/RIRs/failure/phase/why.
- This snapshot rule prevents a session that started in week 5 and finished after the calendar entered week 6 from being misgraded as a deload. The preview re-derives the next session's RIR from the current block.

### 6.4 Session detail

`getSessionDetail(sessionId)`:

- Resolve the block from `session.blockId`; if null, leave `block` null.
- `week = session.blockWeek ?? block.weekFor(session.startedAt)`.
- Return `SessionDetail(..., block: block == null ? null : block.contextFor(week, isPaused: false))`. A past session is not "paused" just because the current block is.

### 6.5 Provider — `lib/state/providers.dart`

Add:

```dart
final activeBlockProvider = FutureProvider<BlockContext?>((ref) async {
  ref.watch(dataVersionProvider);
  return ref.watch(repositoryProvider).currentBlockContext();
});
```

- `dataVersionProvider` bump after any workout/block write invalidates it.
- Do not add a second source of truth. `WorkoutPreview.block` is for the preview card; `SessionDetail.block` is for an active/historical session; `activeBlockProvider` is for global surfaces.

### 6.6 Repository tests

`test/repository_block_test.dart`, if the native harness works:

1. `ensureActiveBlock` creates a 6-week block on an empty database.
2. Rotation at `startedAt + 42 days` creates a new week-1 block; the next block keeps the same length/ramp.
3. A long gap creates multiple blocks and ends with the block covering `now`.
4. Pause stores the current week and freezes `weekFor`; resume shifts the start and preserves the remaining days.
5. `getWorkoutPreview` on week 6 uses `repMin`/RIR 4 even when stored progress says 10 @ RIR 2.
6. `getWorkoutPreview` after a reactive deload uses RIR 3 via `deloadCooldown`.
7. `startWorkout` snapshots `blockId`/`blockWeek`.
8. `finishWorkout` scores against the session snapshot, not the current week.
9. `getSessionDetail` returns the session's block context after rotation.
10. `startNewBlock` keeps exercise progress.

If `NativeDatabase.memory()` cannot load SQLite here, record the blocker and do the same checks manually; do not add a dependency without checking with the user.

### 6.7 Verification

```bash
flutter test test/repository_block_test.dart
flutter test test/training_block_test.dart test/autoprogression_block_test.dart
flutter analyze
```

Checkpoint: preview/finish/session-detail wiring compiles; legacy tests match Gate 0.

**Phase 4 checkpoint (2026-11-12):** repository block lifecycle, block-aware preview/start/finish/session detail, cooldown persistence, and `activeBlockProvider` added; 12 lifecycle tests cover rotation, long gaps, concurrent reads, pause/resume, deload and cooldown previews, session snapshots, session detail, and progress retention; full suite 152/152; `flutter analyze` clean. No block UI or block action controls yet.

## 7. Phase 5 — UI

### 7.1 `BlockPill` and block reason helper — `lib/ui/widgets/block_pill.dart`

Create a shared pill that reuses `InfoPill` from `lib/ui/widgets/common.dart`, plus a `withBlockReason` helper used by Today and Progress.

API:

```dart
class BlockPill extends StatelessWidget {
  const BlockPill({super.key, required this.block, this.compact = false});

  final BlockContext? block;
  final bool compact;
}
```

Labels:

- `block == null` → `SizedBox.shrink()`.
- Normal, full: `Block ${block.blockId} · Week ${block.week} of ${block.lengthWeeks} · RIR ${block.targetRir}`.
- Normal, compact: `W${block.week}/${block.lengthWeeks} · RIR ${block.targetRir}`.
- Deload: `DELOAD · Week ${block.week} of ${block.lengthWeeks}` (compact: `DELOAD`).
- Paused: `PAUSED · Week ${block.week} of ${block.lengthWeeks}` (compact: `PAUSED`).
- Use `Icons.calendar_month_outlined`; do not introduce new colors. Use the existing `InfoPill` color or the theme's primary/tertiary.

Add the reason helper:

```dart
AutoExplanation withBlockReason(AutoExplanation explanation, BlockContext? block) {
  if (block == null) return explanation;
  final current = AutoReason(
    title: 'Block',
    detail: 'Week ${block.week} of ${block.lengthWeeks}. '
        'Target RIR ${block.targetRir}. '
        'Deload in ${block.weeksUntilDeload} weeks.',
  );
  return AutoExplanation(
    headline: explanation.headline,
    summary: explanation.summary,
    reasons: [
      current,
      ...explanation.reasons.where((reason) => reason.title != 'Block'),
    ],
    warnings: explanation.warnings,
    benchmark: explanation.benchmark,
    equipmentNote: explanation.equipmentNote,
  );
}
```

It replaces any stale `Block` reason instead of duplicating it. Use it in Today's preview why sheet and Progress's target why sheet.

Widget tests in `test/block_pill_test.dart`:

1. Null renders nothing.
2. Normal full text.
3. Normal compact text.
4. Deload text.
5. Paused text.

Wrap in `MaterialApp(home: Scaffold(body: BlockPill(...)))`.

### 7.2 Today — `lib/ui/today_screen.dart`

- In `_TodayScreenState.build`, watch `activeBlockProvider`:

```dart
final block = ref.watch(activeBlockProvider).value;
```

- Add the pill directly under `_DashboardHeader` (before `_WeekCard`):

```dart
if (block != null) ...[
  const SizedBox(height: 10),
  BlockPill(block: block),
],
```

- This placement is deliberate: it is visible for both a fresh preview and a resume card, and it matches the design's "Today shows `Block 1 · Week 3 of 6 · RIR 2`" success criterion.
- The preview card's target RIR already comes from the preview, which applies the current block.
- In `_NextWorkoutCard`'s why sheet, decode `preview.whyJson` and wrap it with `withBlockReason(explanation, preview.block)`. This keeps the block line current when the calendar has advanced without a workout. If `preview.block` is null, leave the explanation unchanged.
- Add `import 'widgets/block_pill.dart';`.

### 7.3 Progress — `lib/ui/progress_screen.dart`

- Watch `activeBlockProvider` in `ProgressScreen.build`.
- Pass the context to `_TargetCard` (add `final BlockContext? block;`).
- Under the card, add:

```dart
if (block != null) ...[
  const SizedBox(height: 8),
  Row(
    children: [
      BlockPill(block: block),
      const Spacer(),
      Text(block.isDeload
          ? 'Planned deload this week'
          : 'Deload in ${block.weeksUntilDeload} weeks'),
    ],
  ),
],
```

- In `_TargetCard._showWhy`, wrap the decoded explanation with `withBlockReason(explanation, block)`. The stored `whyJson` may be from a previous week; the helper replaces any stale `Block` reason and prepends the current one.

- `_refresh` should also `ref.invalidate(activeBlockProvider);`.
- Add the `block_pill.dart` import.

### 7.4 Active workout — `lib/ui/active_workout_screen.dart`

- `SessionDetail.block` is populated in Phase 4.
- Add a compact `BlockPill(block: _detail?.block, compact: true)` in the header area on the subtitle line, keeping the exercise title on its own full-width line so long names fit.
- When `_detail?.block?.isDeload == true`, show a calm banner above the set list:

```text
Planned deload — same load, rep min, RIR 4, no progression this week.
```

- Do not change the set-entry controls, rest timer, finish flow, or in-session `adjustNextSet`.
- Add the `block_pill.dart` import.

### 7.5 Settings — `lib/ui/settings_screen.dart`

Add a "Training block" card before the "Gym" section.

- Watch `activeBlockProvider`; handle loading/error without blocking the rest of Settings.
- Show the current block, week, length, and RIR via `BlockPill`.
- Buttons:
  - `Pause` when active and not paused → `repo.pauseActiveBlock()`;
  - `Resume` when paused → `repo.resumeActiveBlock()`;
  - `Start new block` → confirmation dialog:
    - title `Start a new block?`
    - body `This ends the current block today. Your exercise weights and reps are kept, and the new block starts at week 1.`
    - confirm → `repo.startNewBlock()`.
- After any action: `ref.read(dataVersionProvider.notifier).bump();` and show a SnackBar.
- Use a small `ConsumerStatefulWidget` card with a `_busy` flag so the buttons disable during the write.
- v1 length is fixed at 6 weeks; no custom ramp UI.

### 7.6 Session detail — `lib/ui/session_detail_screen.dart`

- `data.block` is available from Phase 4.
- Add a `BlockPill(block: data.block, compact: true)` or an `InfoPill` with `Week ${block.week} of ${block.lengthWeeks}` in the summary header.
- Keep the existing "In progress" pill when applicable; both can coexist.
- Add the `block_pill.dart` import.

### 7.7 Why sheet

- `lib/ui/widgets/auto_explanation_sheet.dart` already renders any `AutoReason`; no structural change is required.
- The engine adds block and grade reasons for new prescriptions.
- The Progress why sheet adds the current block reason locally (7.3), because the stored explanation may be from an earlier week.
- Keep the copy short and consistent with the design §5.5.

### 7.8 UI verification

```bash
flutter analyze
flutter test test/block_pill_test.dart
flutter test
```

Manual UI checklist (no screenshots required unless the user asks):

- [x] Today: normal pill shows block/week/RIR; deload and paused states are visually distinct.
- [x] Progress: block line appears; "Deload in N weeks" is correct; why sheet includes the current block.
- [x] Active workout: compact chip in the header; deload banner appears only on week 6; set entry still works.
- [x] Settings: current block card; pause freezes the week; resume continues; start-new-block confirmation works and keeps exercise progress.
- [x] Session detail: a workout started in week 3 still shows week 3 after the calendar advances.
- [x] Why sheet: planned deload, +1, +2, hold, −1, and −2 reasons are readable.

**Phase 5 checkpoint (2026-11-12):** `BlockPill` and `withBlockReason` added; Today, Progress, active workout, and session detail wired; 7 tests (5 widget + 2 helper); full suite 162/162; `flutter analyze` clean. The active-workout pill sits on the subtitle line so long exercise titles fit.

**Phase 5 checkpoint update (2026-11-12):** Settings training-block card added with the current block, paused/resumed state, and paused/resumed actions. Android checks passed: paused pill on Today and Progress, pause/resume from Settings, the start-new-block confirmation, and Block 2 at week 1 with the same 40 × 8 squat target. The why sheet showed the current block, rep-range, and effort reasons; grade-specific and planned-deload copy is covered by engine tests and uses the same reason row.

## 8. Phase 6 — final verification

### 8.1 Commands

Run each command directly; do not pipe the test output through `head`/`tail` without preserving the exit status.

```bash
dart run build_runner build --delete-conflicting-outputs
flutter analyze
flutter test
```

### 8.2 Manual six-week check

Use a temporary repository test/harness (not a shipped debug button) to create a block with `startedAt` five weeks before `now`, or call `ensureActiveBlock` with a past `now`, then confirm:

- Week 1 RIR 3; week 2 RIR 2; week 3 RIR 2; week 4 RIR 1; week 5 RIR 0.
- Week 6 is a planned deload: same load, `repMin`, RIR 4, no progression signal.
- After the block window, the next block starts at week 1 with RIR 3 and the stored `low` reps.
- A session started in week 5 and finished after entering week 6 is scored as week 5, not as a deload; the next preview shows the deload.
- A session started in week 6 and finished after rotation is scored as a planned deload; the next preview shows the new block's week 1.

### 8.3 Migration check

- Open an existing v2 database (or a copy) in the app/test harness.
- Confirm the app does not crash, existing sessions and progress rows load, `deloadCooldown` is 0 for existing rows, and sessions without block fields render normally.
- If a repository migration test is not possible, record the manual check as the evidence.

### 8.4 Definition of done

- [x] Gate 0 is closed with a green baseline or an explicitly accepted known failure.
- [x] `lib/domain/training_block.dart` is pure Dart and tested.
- [x] Schema v3 regenerates and migrates without data loss.
- [x] `block == null` preserves the legacy engine; the legacy suite matches Gate 0.
- [x] Block mode implements the weekly RIR ramp, planned deload, `.every` top hit, and the five-grade ladder.
- [x] Repository snapshots the block week at start and scores against that snapshot at finish.
- [x] Today, Progress, Active workout, Settings, Session detail, and the why sheet show the block state.
- [x] `flutter analyze` is clean.
- [x] `flutter test` is green except for an explicitly accepted Gate 0 failure.
- [x] Manual six-week and migration checks are recorded.
- [x] No unrelated source changes, no new dependencies, and no hand-edited generated Drift code.

**Phase 6 verification checkpoint (2026-11-12):** `build_runner` rebuilt the generated Drift code successfully; the installed build_runner reports that `--delete-conflicting-outputs` is no longer supported but the command exits 0. `flutter analyze` is clean and `flutter test` is 162/162, including the permanent barbell and dumbbell repository flow tests plus the active-workout adjustment widget test. The v2-to-v3 migration test passes 1/1 with existing sessions and progress preserved, null block fields, and cooldown 0. A temporary six-week repository harness passed 5/5: weekly RIR ramp 3/2/2/1/0, week-6 deload at `repMin`/RIR 4 with unchanged load, rotation to week 1 with stored low reps, a week-5 session finished in week 6 scored as week 5 with the next preview deloading, a week-6 session finished after rotation scored as a planned deload with the next preview at week 1, and a legacy session detail with no block. Android visual checks covered the block pill in Today, Progress, active workout, and session detail, the why sheet, and the deload banner. The Settings training-block card passes pause, resume, and start-new-block checks; the new block starts at week 1 and keeps existing exercise progress. The manual UI checklist is complete.

**Manual auto progression check (2026-11-12):** Starting from an RDL target of `40 kg × 8 @ 3 RIR`, logging 10 reps at RIR 3 raised set 2 to 9 reps with an in-session explanation; sets 2 and 3 were then logged at 9 and 8. The finished workout produced `40 kg × 11`, with a `smallProgress` grade, block reason, and reps-before-load reason. A second session logging 6/9/11 against the 11-rep target repeated `40 kg × 11` and showed a `largeMiss` warning that one more under-target session would trigger a deload. A third session logging 6/9/11 triggered the reactive deload to `35 kg × 6 @ 3 RIR`, with `Two misses` and `Deload size` reasons. Incomplete exercises kept their targets. Session detail showed `W1/6 · RIR 3` and the completed 3/18-set workout. The device database was restored byte-for-byte afterward (matching SHA-256).

## 9. Risks and calls made in this plan

- **Baseline failure:** the pre-existing simulation failure is the first blocker. Do not hide it by weakening the assertion. Fix the scenario or the engine, or get explicit acceptance.
- **Custom-ramp test:** the design's `[2,1,4]` case is a 3-week block, outside the 4–8 range. This plan uses `[2,1,4,4]` for a 4-week block.
- **Test helpers:** duplicate the small helpers in the new engine test file rather than refactoring the legacy suite.
- **Repository tests:** `NativeDatabase.memory()` may not work on this Windows setup without an additional native SQLite dependency. Try it; if it fails, record the blocker and do the manual check rather than adding a dependency without asking.
- **Block names:** `Block ${n}` uses the count of existing blocks; `BlockContext` does not carry the name. If block IDs become non-contiguous later, add `name` to `BlockContext`.
- **Expand arithmetic:** keep the current +1-per-session expansion, capped at the coarse extension, rather than jumping the full `coarseJumpRepExtension` at once. This preserves the existing engine's behavior and tests.
- **Duplicate block context:** `WorkoutPreview.block` is for the preview card; `SessionDetail.block` is for a specific session; `activeBlockProvider` is for global UI. Keep their roles separate.
- **Legacy grade:** legacy prescriptions leave `grade` null. Do not make the legacy UI depend on a grade.
- **No git:** checkpoints are verification runs, not commits. Do not initialize a repository as part of this feature.
