# Nippard-style block engine for Overload — design

- **Status:** proposed; awaiting approval
- **Date:** 2026-11-11
- **Scope:** the first three borrows from the SBS comparison: (1) block/week metadata and a planned deload, (2) a weekly RIR ramp, (3) a graded adjustment ladder in rep units.
- **Out of scope:** training-max/anchor separation, per-set RIR ramps and top-set/back-off prescriptions, set-threshold volume autoregulation, AMRAP/calibration sets, per-exercise progression schemes, a full program builder, 1RM testing, strength peaking.

## 1. Intent and why

Overload today is a reactive, per-session autoregulator. It starts a new exercise at the middle of its rep range at RIR 3, scores every set as reps + RIR against the midpoint + target RIR, adds a rep when the session clears the benchmark, considers a load jump when a set reaches the top of the range, and deloads only after two under-target sessions. It has no training week, no planned deload, and a mostly fixed RIR target.

That is a good MacroFactor-style engine, but it cannot express a Nippard-shaped block: a planned ramp in effort, a scheduled deload, and a progression decision that scales with how strongly the session beat or missed the target.

This design adds a small block layer and a graded response while preserving the engine's strengths: pure Dart, deterministic, per-set RIR-adjusted scoring, equipment-aware loads, and a transparent "why this target?" explanation.

**Success looks like:**

- Today shows `Block 1 · Week 3 of 6 · RIR 2`.
- Week 6 is a planned deload: same load, `repMin` reps, RIR 4, no progression.
- After the deload, the next block starts at week 1, RIR 3, same load, bottom of the range.
- A dominant session earns +2 reps; a normal success +1; a near miss holds; a real miss trims or deloads.
- With no block, the current behavior is unchanged.

## 2. Goals, non-goals, anti-goals

### Goals

- Add one active `TrainingBlock` with a start date, length, deload week, and RIR ramp.
- Pass a `BlockContext` into the pure engine; no `DateTime.now()` inside the engine.
- Apply the block week to the next prescription and snapshot the block week on the workout session.
- Make the deload week a planned deload: same load, `repMin` reps, RIR 4, no progression signal.
- Add an `AutoGrade` of `largeMiss`, `smallMiss`, `hold`, `smallProgress`, or `largeProgress`.
- Gate progress on the last set's RIR and on trend confidence.
- Preserve the existing engine path when `block == null`.
- Migrate the Drift schema from v2 to v3 without data loss.
- Cover every new rule with tests and keep the existing 34 engine tests green.

### Non-goals

- A separate training-max/anchor variable.
- Per-set RIR ramps, top sets, or back-off prescriptions.
- Set-threshold volume autoregulation, AMRAP/calibration sets, or per-exercise progression schemes.
- 1RM testing, percentage tables, or strength peaking.
- A program builder with per-routine days and weeks.
- Cloud sync, accounts, or notifications.

### Anti-goals

- No 95% singles or strength-peaking templates.
- No double deload: a planned deload wins over a reactive deload in the same week.
- No silent block advancement while paused; the user can pause and resume.
- No break of the existing engine behavior when no block is active.
- No hidden block state: the block week and RIR target must be visible in the UI and the why sheet.

## 3. Constraints

- `lib/domain/autoprogression.dart` and `lib/domain/training_block.dart` stay pure Dart; no Flutter imports.
- The engine receives a `BlockContext?`; the repository computes the current week and RIR.
- The equipment ladder remains the only source of achievable loads.
- Drift schema v2 → v3; existing rows must survive.
- No new dependencies.
- `flutter analyze` clean; `flutter test` passes.
- UI additions fit the existing Today/Progress/Workout design language; no new navigation stack in v1.

## 4. Approaches considered

**A. Global calendar block with an optional engine context (chosen).**
One active `TrainingBlock` with `startedAt`, `lengthWeeks`, `deloadWeek`, and `rirRamp`. The current week is derived from the calendar; pause shifts the start. The engine takes `BlockContext? block`. The repository supplies it. Pros: one coherent week for the whole workout, matches Nippard and SBS, small schema, easy to test, no background jobs. Cons: a missed week still advances unless paused; the week is not tied to session count.

**B. Per-exercise session-count block.**
Add a block week to `ExerciseProgress` and advance it per completed exercise session. Pros: no global state; each lift progresses on its own schedule. Cons: bench can be week 3 while squat is week 2; the workout has no coherent block week; a single-routine user training three times a week advances three "weeks" per calendar week; the UI cannot honestly say "Week 3 of 6." Rejected for v1.

**C. Full program/mesocycle builder.**
A `Program` with weeks, days, per-exercise prescriptions, and volume/intensity tables. Pros: closest to Nippard's actual programs; full control. Cons: duplicates the routine model, requires a new editor and a new navigation surface, and is far beyond the first three borrows. Deferred.

**D. Derive the block week from completed session count.**
`week = completedSessions ~/ routines.length + 1`. Pros: no new table; sessions drive the plan. Cons: ambiguous for one-routine users, skipped or repeated routines, no pause, hard to test. Rejected.

**Decision:** A. It is the smallest change that creates a real block layer and leaves the door open for C later.

## 5. Design

### 5.1 Domain model

New file `lib/domain/training_block.dart`:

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
  final int deloadWeek;    // 1..lengthWeeks; v1 always lengthWeeks
  final List<int> rirRamp; // lengthWeeks entries, 0..6
  final DateTime? pausedAt;
  final int? pausedWeek;
  final DateTime? completedAt;

  bool get isActive => completedAt == null;
  bool get isPaused => pausedAt != null;

  int get scheduledDays => lengthWeeks * 7;
  DateTime get scheduledEnd => startedAt.add(Duration(days: scheduledDays));

  int weekFor(DateTime now) {
    if (completedAt != null) return lengthWeeks;
    if (isPaused) return (pausedWeek ?? 1).clamp(1, lengthWeeks);
    if (now.isBefore(startedAt)) return 1;
    final days = now.difference(startedAt).inDays;
    return (days ~/ 7 + 1).clamp(1, lengthWeeks);
  }

  int rirForWeek(int week) {
    final index = (week - 1).clamp(0, lengthWeeks - 1);
    return rirRamp[index].clamp(0, 6);
  }
}

class BlockContext extends Equatable {
  const BlockContext({
    required this.blockId,
    required this.week,
    required this.lengthWeeks,
    required this.deloadWeek,
    required this.targetRir,
    this.isPaused = false,
  });

  final int blockId;
  final int week;
  final int lengthWeeks;
  final int deloadWeek;
  final int targetRir;
  final bool isPaused;

  bool get isDeload => week == deloadWeek;
  int get weeksUntilDeload => (deloadWeek - week).clamp(0, lengthWeeks);
  String get label => isPaused ? 'Paused · Week $week of $lengthWeeks' : 'Week $week of $lengthWeeks';
}
```

**Week calculation.**

- If the block is completed, return `lengthWeeks`.
- If paused, return the stored `pausedWeek`.
- If `now` is before `startedAt`, return 1.
- Otherwise `(days ~/ 7 + 1).clamp(1, lengthWeeks)`.

**Pause.** Store `pausedAt = now`, `pausedWeek = weekFor(now)`.
**Resume.** Shift `startedAt` forward by `now.difference(pausedAt!)`, clear `pausedAt` and `pausedWeek`. This preserves the remaining days in the current week.

**Default ramps.** `deloadWeek = lengthWeeks` in v1; the last ramp entry is always 4.

| Length | Default RIR ramp |
| --- | --- |
| 4 | `[3, 2, 1, 4]` |
| 5 | `[3, 2, 1, 0, 4]` |
| 6 | `[3, 2, 2, 1, 0, 4]` |
| 7 | `[3, 2, 2, 1, 1, 0, 4]` |
| 8 | `[3, 3, 2, 2, 1, 1, 0, 4]` |

Validate `rirRamp.length == lengthWeeks`, `deloadWeek == lengthWeeks`, and every value in `0..6`. If invalid, fall back to the table.

### 5.2 Persistence

Add a `TrainingBlocks` table and three nullable/defaulted columns.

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

- `WorkoutSessions`: add `blockId` (nullable, references `TrainingBlocks`) and `blockWeek` (nullable int). Snapshot at `startWorkout`.
- `ExerciseProgressRows`: add `deloadCooldown` (int, default 0). Set to 1 after a reactive deload; decrement after the next completed session.
- Schema version 3. `onUpgrade` from `< 3` creates the table and adds the columns; existing rows get null/0.
- `models.dart`: add `blockId`/`blockWeek` to `WorkoutSession`; add `deloadCooldown` to `ExerciseProgress`.
- `repository.dart`: map the new fields and update the insert companions.
- Regenerate `database.g.dart` with `dart run build_runner build --delete-conflicting-outputs`; do not hand-edit it.

### 5.3 Engine API

Add to `nextPrescription`:

```dart
BlockContext? block,
int deloadCooldown = 0,
```

Add to `initialPrescription`:

```dart
BlockContext? block,
```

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

Add `AutoAction.plannedDeload`.

Add `AutoPrescription.grade` (`AutoGrade?`) and include it in `props`.

`AutoPrescription.deloaded` becomes true for both `AutoAction.deload` and `AutoAction.plannedDeload`.

**RIR resolution.** One helper:

```dart
int _targetRir({
  required BlockContext? block,
  required int effortPhase,
  required int deloadCooldown,
  required int startingRir,
}) {
  if (deloadCooldown > 0) return 3;              // rebuild after a reactive deload
  if (block != null) return block.targetRir.clamp(0, 6);
  return rirForPhase(effortPhase);               // legacy
}
```

- A planned deload uses RIR 4, independent of the ramp.
- A reactive deload uses RIR 3 and sets `deloadCooldown = 1`.
- Holds after a large miss use `max(block.targetRir, 2)` as a safety valve.
- When a block is supplied, `effortPhase` is not advanced. The block ramp replaces the max-load effort wave; `effortPhase` stays 0.
- When no block is supplied, the current `effortPhase` behavior is untouched.

**Flow.** The existing calculations for ordered sets, completed sets, top load, back-off/drop sets, analysis sets, target/actual deltas, benchmark text, e1RM, trend, and confidence remain. Then:

1. If `completed.length < count` → `repeatIncomplete` (existing); RIR uses the block target if present.
2. If no weighted sets → `repeatMixedWeights` (existing).
3. If `block?.isDeload == true` → **planned deload** (after the exercise is complete):
   - `nextWeight = weight` (same load; no load drop).
   - `nextReps = List.filled(count, low)`.
   - `nextRirs = List.filled(count, 4)`.
   - `failureCount = 0`, `effortPhase = 0`, `atMaxLoad = _isAtMaxLoad(...)`, `grade = null`.
   - `action = AutoAction.plannedDeload`.
   - Headline: `Planned deload — week 6 of 6`.
   - Reasons: block deload; same load, rep min, RIR 4; no progression this week.
   - No performance score, no failure count change, no `deloadCooldown`.
4. Compute `lastSetDelta` from the last analysis set:

   `(actualReps + actualRir) - (targetReps + targetRir)`.

5. Compute `topHit`:
   - With a block: `analysisSets.every((s) => (s.actualReps ?? s.targetReps) >= high)`.
   - Without a block: keep the legacy `.any` behavior.
6. Compute the grade with the ordered table below.
7. Apply the grade.

**Grade table** (ordered):

| Condition | Grade |
| --- | --- |
| `averageTargetDelta <= -1.5 \|\| (belowMinimum && averageTargetDelta < 0)` | `largeMiss` (−2) |
| `averageTargetDelta <= -1.0` | `smallMiss` (−1) |
| `averageTargetDelta >= 0 && averageBenchmarkDelta >= 0 && consistentProgress && lastSetDelta >= -1` and `dominant` | `largeProgress` (+2) |
| same progress condition, not dominant | `smallProgress` (+1) |
| otherwise | `hold` (0) |

`dominant`:

```dart
averageBenchmarkDelta >= 1.0 &&
bestBenchmarkDelta >= 2 &&
positiveBenchmarkSets == analysisCount &&
lastSetDelta >= 0 &&
confidence >= 0.5
```

- If `lastSetDelta < -1`, a positive average still caps at `hold`; the last set was much harder than target.
- If `confidence < 0.5`, `largeProgress` degrades to `smallProgress`.
- If `analysisCount == 1`, the single set must beat the benchmark by 2 and the last-set RIR target must hold.

**Action mapping.**

| Grade | Action |
| --- | --- |
| `largeMiss` | `failures = failureCount + 1`; if `failures >= 2` → reactive deload (RIR 3, cooldown 1); otherwise hold at the same weight, RIR `max(block.targetRir, 2)`, `failureCount = failures`, grade `largeMiss`. |
| `smallMiss` | `failures = failureCount + 1`; if `failures >= 2` → reactive deload; otherwise trim one rep per set, RIR = block target, `failureCount = failures`, grade `smallMiss`. |
| `hold` | Same weight and reps, RIR = block target, `failureCount = 0`, grade `hold`. |
| `smallProgress` | If `topHit`, use the existing load-jump/expand/max-load path. Otherwise add one rep per set, capped at `high`. RIR = block target, `failureCount = 0`, grade `smallProgress`. |
| `largeProgress` | If `topHit`, use the existing load-jump/expand/max-load path. Otherwise add two reps per set, capped at `min(high + profile.coarseJumpRepExtension, max(sessionReps[i], topActualMax) + 2)`. RIR = block target, `failureCount = 0`, grade `largeProgress`. |

**Load-jump/expand/max-load path.** Keep the current arithmetic:

- If `nextLoad == null` (max load or bodyweight):
  - `smallProgress`: extend one rep, capped at `high + profile.maxRepExtension`.
  - `largeProgress`: extend two reps, same cap.
  - RIR = block target; do not run the legacy 3→2→1→0 effort wave.
- If `topHit` and predicted reps at the next load are at least `low + profile.repBuffer`: jump to the next load, reset reps to `low`, RIR = block target.
- If `topHit` and the prediction is below the buffer and the range is not already extended: expand the range by `profile.coarseJumpRepExtension`, RIR = block target.
- If the range is already extended: jump load.
- With no block: exactly today's behavior, including the max-load effort wave and `.any` top hit.

**Planned deload transition.**

- The planned deload keeps the load and sets reps to `low`; that becomes `ExerciseProgress.nextReps`.
- After the block window ends, `ensureActiveBlock` creates the next block. The next preview uses week 1 RIR 3 and the stored `low` reps at the same load. That is the intended reset.
- A planned deload resets `failureCount` and `effortPhase` to 0 and does not write `deloadCooldown`.
- If the user never trains the deload week, the next block still starts from the last stored prescription; no synthetic deload is inserted.

### 5.4 Repository flow

New methods:

```dart
Future<TrainingBlock?> getActiveBlock();
Future<TrainingBlock> ensureActiveBlock({DateTime? now});
Future<BlockContext?> currentBlockContext({DateTime? now});
Future<TrainingBlock> startNewBlock({int lengthWeeks = 6, DateTime? now});
Future<void> pauseActiveBlock({DateTime? now});
Future<void> resumeActiveBlock({DateTime? now});
```

**`ensureActiveBlock(now)`.**

1. Read the latest non-completed block.
2. If none, insert a default block: `startedAt = now`, `lengthWeeks = 6`, `deloadWeek = 6`, `rirRamp = [3,2,2,1,0,4]`.
3. If the block is paused, return it unchanged.
4. If `now >= block.scheduledEnd`, mark it completed and create a new block starting at `block.scheduledEnd` (or `now` if later), with the same length and ramp. Repeat until the active block covers `now`.
5. Return the active block.

**`currentBlockContext(now)`.** Ensure the block, compute `week = block.weekFor(now)`, `targetRir = block.rirForWeek(week)`, and return a `BlockContext`.

**`getWorkoutPreview`.**

- Get the current block context.
- For an exercise with stored progress:
  - `weight = progress.nextWeight ?? startingWeight`.
  - `reps = _fitReps(progress.nextReps, sets, repMin, repMax)`.
  - If `block?.isDeload == true`: `reps = List.filled(sets, repMin)`, `rirs = List.filled(sets, 4)`, and use a generated planned-deload explanation.
  - Else: `rirs = block == null ? _fitRirs(progress.nextRirs, sets) : List<int>.filled(sets, progress.deloadCooldown > 0 ? 3 : block.targetRir)`.
  - The preview is the source of truth for the next session's effort. A stored `nextRirs` value is only a baseline: the current block week, deload status, and post-reactive-deload cooldown override it.
  - Keep the stored `whyJson` for normal weeks; the UI adds the current block line. Do not show a stale RIR as the current target.
- For an exercise without progress:
  - Call `initialPrescription(..., targetRir: block?.targetRir, block: block)`.
  - On a deload week, the initial target is `repMin` at RIR 4; otherwise midpoint at the block RIR.
- Add `BlockContext? block` to `WorkoutPreview` so Today can render one pill for the whole workout.

**`startWorkout`.**

- Use `preview.block` to write `blockId` and `blockWeek` on the workout session.
- The set logs use `item.nextReps` and `item.nextRirs`, which already reflect the current block.

**`finishWorkout`.**

- Read the session's `blockId`/`blockWeek` snapshot and build the `BlockContext` from that block's ramp. Fall back to the current context only for pre-migration sessions with no snapshot.
- Use that session context for scoring and as the baseline for the next prescription. The preview re-derives the next session's RIR from the current block, so a session that starts in week 5 and finishes after the calendar enters week 6 is scored as week 5, not as a deload.
- Pass `block` and `progress.deloadCooldown` into `nextPrescription`.
- Persist the next weight/reps/RIRs, failure count, effort phase, explanation, and the next cooldown:
  - `AutoAction.deload` (reactive) → `deloadCooldown = 1`.
  - `AutoAction.plannedDeload` → `deloadCooldown = 0`.
  - `repeatIncomplete`/`repeatMixedWeights` → keep the old cooldown; the exercise was not fully scored.
  - Otherwise → `max(0, oldCooldown - 1)`.
- The block rotates lazily on the next preview; no background job.

**Unfinished pre-migration sessions.** They finish under the current block; their `blockWeek` stays null. That is acceptable for history.

### 5.5 UI

**State.** Add an `activeBlockProvider` (`FutureProvider<BlockContext?>`) in `lib/state/providers.dart`, invalidated by `dataVersionProvider`. Today, Progress, Active workout, and Settings read it. `WorkoutPreview` carries the context for previews; `SessionDetail` carries the session's block context for active workouts and history, so a session started in a different block still shows the right week. Add `BlockContext? block` to `SessionDetail`; `getSessionDetail` builds it from `session.blockId`/`blockWeek`. `currentBlockContext` remains the repository source for the provider.

**Today.**
Add a compact `BlockPill` under the routine header or above the exercise list:

- Normal: `Block 1 · Week 3 of 6 · RIR 2`.
- Deload: `DELOAD · Week 6 of 6`.
- Paused: `PAUSED · Week 3 of 6`.

The preview target card shows the current block RIR, not the stored RIR from a previous week. The why sheet states the block week/RIR and, on deload, why the target is lighter.

**Active workout.**
Add a small block chip in the header: `W3/6 · RIR 2` or `DELOAD`. On a deload week, show a one-line calm banner above the set list: `Planned deload — same load, rep min, RIR 4, no progression this week.` The hero target already shows the prescribed RIR.

**Progress.**
Add a line under the next-target card: `Block 1 · Week 3 of 6 · RIR 2` and `Deload in 3 weeks` (or `Planned deload this week`).

**Settings.**
Add a "Training block" card:

- Current block, week, length, RIR.
- `Start new block` (starts week 1 today; keeps exercise progress).
- `Pause` / `Resume`.
- v1 length is fixed at 6 weeks; custom length/ramp is out of scope.

**Session detail.**
If `session.blockWeek != null`, show `Week 3 of 6` in the summary header. The target RIR is already shown per set.

**Why sheet.**
Add reasons:

- `Block` — `Week 3 of 6. Target RIR 2. Deload in 3 weeks.`
- `Session grade` — `+1: you beat the target by 1 point on average and the last set held its RIR target. Adding one rep.`
- `+2` — `Every set beat the midpoint by at least 1, the best by 2, and the last set held its RIR target. Adding two reps.`
- `0` — `Within one rep of target; holding.`
- `−1` — `One point under target; trimming one rep.`
- `−2` — `Below target by 1.5+ or under the rep minimum; holding once, deload on the next miss.`
- Planned deload — `Planned deload: week 6 of 6. Same load, rep min, RIR 4. No progression this week.`

## 6. Test cases

Use a new `test/autoprogression_block_test.dart` and keep `test/autoprogression_test.dart` as the legacy suite. Add `test/training_block_test.dart`.

### 6.1 Borrow 1 — block and planned deload

1. `weekFor`: start 2026-01-01, 6-week block → Jan 1 = 1, Jan 8 = 2, Feb 5 = 6, Feb 12 = 6 (clamped); `scheduledEnd` is Feb 12.
2. `weekFor` before the start → 1; after the end → `lengthWeeks`.
3. Pause on week 3, advance 10 days → week stays 3; resume shifts the start and preserves the remaining days.
4. Planned deload on week 6: weight 30, reps `[10,10,10]`, all sets `10 @ 2 RIR` → `plannedDeload`, weight 30, reps `[6,6,6]`, RIR `[4,4,4]`, failure count 0, grade null.
5. Planned deload with a bad session → still `plannedDeload`, no reactive deload, failure count 0.
6. Planned deload at bodyweight and at max load → weight unchanged, reps `repMin`, RIR 4.
7. Block rotation: `ensureActiveBlock` after a completed deload week and the scheduled end creates a new block week 1; the stored load is unchanged and reps are `repMin`.
8. `getWorkoutPreview` during a deload week shows `repMin`/RIR 4 even if the stored progress says `10` reps/RIR 2.
9. `WorkoutSessions.blockWeek` snapshot: a session started in week 3 keeps week 3 in its detail after the calendar advances.
10. Legacy path: `block: null` returns the old behavior (`30 × 9 @ 2 → 30 × 10 @ 2`).
11. Week-boundary scoring: a session started in week 5 and finished after the calendar enters week 6 is scored as week 5 (not a planned deload); the preview for the next session shows the current deload (rep min/RIR 4).
12. Deload-week session crossing rotation: a session started in week 6 and finished after the block rotates is scored as a planned deload; the preview shows the new block week 1 at RIR 3.

### 6.2 Borrow 2 — RIR ramp

1. Week 1 (`3`): matching the target adds a rep but keeps `nextRirs [3,3,3]` (not 2).
2. Week 2 (`2`): `nextRirs [2,2,2]`.
3. Week 4 (`1`): `nextRirs [1,1,1]`.
4. Week 5 (`0`): `nextRirs [0,0,0]`; the explanation includes a caution about RIR 0.
5. Week 6 deload: `nextRirs [4,4,4]`.
6. Max load with block week 3 (RIR 2): `nextRirs [2,2,2]`; no 3→2→1→0 effort wave; `effortPhase` stays 0.
7. Custom ramp `[2,1,4]`: week 1 → 2, week 2 → 1, week 3 → 4.
8. Reactive deload cooldown: after a reactive deload, the next session uses RIR 3; then the block RIR resumes.
9. RIR clamp: out-of-range ramp values are clamped/validated; an invalid ramp falls back to the default table.

### 6.3 Borrow 3 — graded ladder

1. `smallProgress` (+1): all sets at target, average benchmark ≥ 0, last-set delta 0, confidence 0.5 → grade `smallProgress`, action `addReps`, next reps +1.
2. `largeProgress` (+2) below the top: all sets beat target by 1, best benchmark +2, last-set delta 0, confidence 0.7, not at `high` → grade `largeProgress`, +2 reps, capped at `high + coarseJumpRepExtension`.
3. `largeProgress` at the top: all sets at `high`, dominant, predicted next load enough → load jump, reps reset to `low`, RIR = block RIR.
4. `largeProgress` at the top with a coarse jump → expand the range, not a load jump.
5. `largeProgress` capped: current reps 10, high 10, coarse extension 2, +2 → 12, not 14.
6. `smallProgress` with a hard last set: average positive but last-set delta −2 → grade `hold`, no rep increase.
7. `largeProgress` with low confidence: dominant numbers but confidence 0.2 → grade `smallProgress`, +1 only.
8. `hold` (0): within one rep of target, no benchmark consistency → grade `hold`, same target, failure count 0.
9. `smallMiss` (−1): average target delta −1.0 → grade `smallMiss`, trim 1 rep, failure count 1.
10. `largeMiss` (−2): average target delta −1.5 or below minimum with a negative average → grade `largeMiss`, hold once; second consecutive → reactive deload.
11. One top set only: if the other analysis sets are below `high`, `topHit` is false and there is no load jump. This is the `.any` → `.every` change.
12. Back-off sets: the top set drives the grade; lighter back-offs are volume and do not drag the average.
13. Warm-up sets ignored; incomplete/mixed-weight sessions are not graded.
14. Legacy: with `block: null`, the old 34 tests pass and the old thresholds and `.any` behavior are preserved.
15. JSON: the grade reason round-trips through `AutoExplanation`; `AutoPrescription.grade` is not persisted.

### 6.4 Simulation

- Extend `_simulate` to accept a `BlockContext?` and a 12-week loop.
- Assert: weeks 1–5 RIR `3,2,2,1,0`; week 6 planned deload; week 7 new block RIR 3; weights stay on the ladder; reps stay within `repMin..repMax + extension`.
- The existing three simulations pass with `block: null`.

### 6.5 Repository and UI

- In-memory Drift test for `ensureActiveBlock`, rotation, pause/resume, and the session snapshot. The current test suite has no repository tests, so this may need a new harness. If that is too heavy for v1, cover the pure `TrainingBlock` logic and the engine first, and treat repository tests as a follow-up.
- Widget test for an extracted `BlockPill` if it is a pure widget; otherwise verify the pill manually.

## 7. Acceptance criteria

- `flutter analyze` is clean.
- `flutter test` passes: the existing 34 engine tests plus the new block/RIR/grade tests.
- Manual: create a block, simulate six weeks with a past start date, see the RIR ramp and the planned deload; the next block starts at week 1; pause/resume works.
- Migration: existing progress rows load with `deloadCooldown = 0`; sessions without block fields render normally.
- No source changes outside the block feature and its tests.

## 8. Risks and mitigations

- **Calendar weeks vs. missed sessions.** The week is visible; pause/resume and "Start new block" are available. No silent reset.
- **RIR 0 week is too aggressive.** The why sheet warns; the per-set target is editable; the user can pause or start a softer block. The default 6-week ramp has one RIR 0 week.
- **Double deload.** A planned deload wins over a reactive deload; no failure count change during the planned deload.
- **Load discontinuity.** v1 keeps the load on the planned deload and drops reps/RIR only. No post-deload load hole.
- **Stale preview RIR.** The preview applies the current `BlockContext`; it does not trust a stored RIR from a previous week.
- **Block drift across exercises.** One global block; every exercise shares the week.
- **Schema migration.** v2 → v3 only adds; existing rows get defaults. Test with an old database if possible.
- **New `AutoAction` value.** The UI does not exhaustively switch on `AutoAction` today (verified by search); use `AutoPrescription.deloaded` for badges and recheck after implementation.
- **Test blast radius.** Keep the legacy path behind `block == null`; put new tests in a new file.

## 9. What is left to the builder

- Exact Drift column/table names and generated code.
- Whether to extract the existing test helpers (`_set`, `_sets`, `run`) into a shared file or duplicate them in the new test file.
- Exact UI copy and placement for the block pill and timer/header chip.
- Whether to expose block length/ramp in v1 (the design says fixed 6 weeks) or add a settings sheet.
- Whether to auto-create a block on app update or lazily on the first workout preview (the design says lazily).
- Whether to ship `deloadCooldown` in v1 (the design includes it because the RIR ramp makes post-reactive-deload effort important).
- Preview behavior when the block is paused: show the paused week and a `PAUSED` pill.
- Starting a new block mid-week: keep the stored weight/reps, apply the new RIR ramp, do not reset progress.
- Exact wording of the why-sheet reasons.

## 10. Rollout

1. Domain: `TrainingBlock`, `BlockContext`, default ramps, unit tests.
2. Schema + models + migration + repository mapping.
3. Engine: `AutoGrade`, `AutoAction.plannedDeload`, block RIR, planned deload, `.every` top hit, tests.
4. Repository: `ensureActiveBlock`, preview override, finish wiring, session snapshot.
5. UI: block pill, deload banner, settings card, why reasons.
6. Verify: `flutter analyze`, `flutter test`, and a manual six-week simulation.

## 11. Decision log

- Global calendar block, not per-exercise block: one coherent week for the workout.
- Same-load planned deload: avoids a load discontinuity and works for bodyweight; a load-based deload can come later.
- Six-week default block with ramp `[3,2,2,1,0,4]`; length and ramp are configurable in the model, fixed in v1 UI.
- `block == null` keeps the legacy engine; the new rules activate with a `BlockContext`.
- The session snapshot is the scoring context; the preview re-derives the next session's RIR from the current block, so week-boundary sessions cannot lock in a stale RIR.
- `activeBlockProvider` is the UI source of truth; `SessionDetail.block` keeps active workouts and history tied to the session's own block.
- `topHit` is all analysis sets in block mode; legacy keeps `.any`.
- +2 is capped at two reps and requires a dominant session with confidence ≥ 0.5 and a last-set RIR at or better than target.
- No new dependencies; no hand-edited generated Drift code.
