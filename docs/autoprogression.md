# Overload autoprogression

Overload's target engine is a MacroFactor Workouts–style autoprogression model
written as pure Dart in [`lib/domain/autoprogression.dart`](../lib/domain/autoprogression.dart).
It replaces the earlier double-progression rules. That legacy engine is kept
for historical comparison at
[`docs/reference/progression_engine.dart`](reference/progression_engine.dart)
and is not part of the app.

The engine is deterministic, offline, and has no dependency on Flutter. Given
the equipment inventory, the prescribed sets, the recent performance history,
and what was actually logged, it returns one next prescription plus a
human-readable explanation that the UI shows in the "Why this target?" sheet.

## Research basis

The design follows MacroFactor's published description of Smart Progression:

- **Progressive overload** — <https://help.macrofactorapp.com/en/articles/372-what-does-progressive-overload-mean-in-macrofactor-workouts>
- **Understanding and Using Smart Progressions** — <https://help.macrofactorapp.com/en/articles/305-understanding-and-using-smart-progressions>

Saved copies and screenshots live in `build/mf-research/` for offline
reference.

The key ideas adopted:

1. A prescribed set has a **rep range**, an **RIR target**, and a **load**.
2. For non-failure sets the expected performance is the **midpoint of the rep
   range plus the target RIR**. For example, 8–12 reps at 2 RIR predicts
   `10 + 2 = 12` reps to failure. The consistency benchmark anchors on the
   midpoint **capped at the prescribed reps**, so a below-midpoint prescription
   (the bottom-of-range reset after a load jump) benchmarks against itself:
   performing exactly as prescribed counts, instead of stalling forever below
   a benchmark the prescription never asked for.
3. Performance is scored as **actual reps + actual RIR**, so 9 reps at 2 RIR and
   10 reps at 1 RIR are equivalent evidence of progress.
4. Progress is only declared when the score clears **both** the prescribed set
   target and that benchmark.
5. When the next load jump is too coarse, the app prefers a **weight match**
   (same load, more reps) instead of forcing the heavier weight. This is
   MacroFactor's "Expand Rep Range" / "Weight Match" behavior.
6. Recommendations are small and conservative: add reps before load, trim one
   load step immediately on a clear miss (reps unchanged), and deload only
   after repeated genuine misses.
7. The engine also keeps an **RIR-adjusted e1RM trend** and predicts reps at
   each achievable load. The fixed 9% jump rule is now a fallback; the primary
   load decision comes from the predicted reps at the next load.
8. A session only counts as progress when its best set clears the midpoint
   benchmark and enough sets are consistent with that result. One great set
   cannot carry two poor sets into a load jump.

What Overload does **not** copy:

- No account, cloud sync, or remote coaching.
- No generated program library; Overload keeps its own three-day full-body
  routine template and user-created routines.
- No lb support. Every load is kg, and barbell weight always means plates only.

## Inputs and stored state

Every exercise has a stable progression record (`ExerciseProgress`):

| Field | Meaning |
| --- | --- |
| `nextWeight` | The load prescribed for the next session |
| `nextReps` | One rep target per planned set |
| `nextRirs` | One RIR target per planned set |
| `failureCount` | Consecutive genuine misses (0 or 1 in practice) |
| `atMaxLoad` | The prescribed load is the heaviest the equipment allows |
| `effortPhase` | RIR wave step, 0–3 |
| `deloadCooldown` | Sessions remaining at the post-deload RIR 3 target |
| `rirOverride` | One-session RIR easing (large-miss trim at RIR 2) that replaces the block ramp for the next session only |
| `reentrySessionsRemaining` | Conservative RIR-4 sessions remaining after a training break |
| `whyJson` | Serialized `AutoExplanation` for the last decision |

Each exercise also carries an optional `profileKind` classification
(compound / isolation / machine / unilateral / standard). When set, it wins
over name-based profile inference, so renaming an exercise cannot silently
change its progression parameters; when null, the profile is inferred from
the name as before.

Each `SessionExercise` snapshots the equipment type and explanation for the
target that was used in that workout, so later equipment edits cannot relabel
old sessions. Each `SetLog` stores the current prescription (`targetWeight`,
`targetReps`, `targetRir`), the immutable original prescription used for grading
(`originalTargetReps`, `originalTargetRir`), and the performance (`actualWeight`,
`actualReps`, `actualRir`). In-session adjustments can change the current target,
but cannot rewrite the original target after performance is logged.

Resetting progression or changing an exercise's equipment records a
`progressionResetAt` epoch. Charts keep their history, but older sessions no
longer feed the prediction engine.

## Initial target

For a new exercise the lifter supplies only a starting weight:

- Reps = midpoint of the rep range, rounded.
- RIR = 3 for every set.
- Load = the starting weight, snapped **down** to the closest owned load
  (bodyweight defaults to 0 added kg). Dumbbells never round up either: below
  the lightest owned pair there is no snap, so the lifter is prompted for a
  loadable weight instead of being prescribed the lightest pair unasked.
- All planned sets start with the same target.
- After a break of at least eight days, the first session also steps the load
  down one achievable step; the first two sessions use no more than 8 reps at
  RIR 4. The load step-down applies once (on the date-triggered session), not
  again on the counter-driven second session. This is a conservative coaching
  heuristic, not a validated detraining formula.

Example: 3 × 8–12 at 40 kg starts as **3 × 10 @ 3 RIR, 40 kg**.

The starting weight is stored on the exercise the first time it is used, even
if the workout is later discarded, so the user never has to enter it twice.

## Performance history and predicted reps

The repository derives one `PerformancePoint` per eligible completed session
from the existing `SetLog` rows. There is no duplicate performance table. A
session is eligible only when every planned working set has valid actual load,
reps, and RIR; all sets use the same load; it is not a planned deload; and it is
newer than the exercise's progression-reset epoch. Bodyweight sessions do not
produce external-load e1RM points.

- Every eligible working set gets an RIR-adjusted e1RM:
  `e1RM = weight × (1 + clamp(reps + RIR, 1, 15) / 30)`. Effective reps are
  clamped at 15 rather than discarded beyond the classic 10-rep Epley domain:
  returning zero for high-rep sets excluded most normal sessions (a 10@3 set
  estimates 13 reps) from history and left only unusually hard, low-rep sets
  feeding the trend — a selection bias. Clamping understates very high-rep
  sets instead of extrapolating them without bound.
- Charts and personal records use the same estimate (`displayE1Rm`), so the
  displayed strength signal is the one the progression engine trends.
- The **best set** is the highest-e1RM set in the session. It is the strength
  signal used for load decisions.
- The **median set** is a consistency signal. A session with one great set and
  weak supporting sets receives lower confidence.
- `nextPrescription` accepts up to the last 8 history points; the trend uses the
  last 6 completed sessions plus the session being evaluated.
- The trend is an exponentially weighted moving average with alpha `0.35`,
  oldest to newest. A single noisy session cannot move the target as far as it
  did before.
- Confidence combines data volume (`n / 4`, capped at 1), between-session
  consistency (`1 − CV / 0.15`), and within-session median/best-set consistency.
  Four or more consistent sessions can produce high confidence; noisy histories
  can fall to zero and trigger a warning.
- Predicted reps at a load and target RIR are:
  `reps ≈ 30 × (e1RM / load − 1) − RIR`.

The load decision uses that prediction only when confidence is at least 0.25:

- The raw predicted rep value is compared with the required minimum; it is not
  rounded up to qualify.
- If the next achievable load predicts enough reps, the engine jumps to it.
- If it predicts too few reps and the range can still expand, the engine keeps
  the current load and expands the range.
- If the range is already expanded—or the exercise uses fixed reps—the engine
  holds the current target and shows a warning instead of forcing a heavier load.
- With low or no confidence, the profile's percentage-jump tolerance is the
  conservative fallback. If the expanded range is complete and the jump is
  coarse, legacy mode first lowers RIR by one; it only adds load after the
  expanded range is hit at RIR 1 or lower. Block mode holds to preserve its
  weekly RIR target.

The why sheet exposes the trend and prediction as ordinary reasons, so the
decision remains transparent.

## Progression decision order

After a completed exercise, the engine:

1. Returns the same target if the exercise was incomplete, any completed set is
   missing valid actual data, the set count is inconsistent, or working sets used
   different/off-inventory loads.
2. Computes a score for every set against its immutable original prescription:
   `actualScore = actualReps + actualRir`,
   `targetScore = originalTargetReps + originalTargetRir`,
   `benchmarkScore = midpoint + originalTargetRir`.
3. Averages the deltas across all planned sets.
4. Uses a one-rep noise deadband at RIR 0–3 and a two-rep deadband at RIR 4+ or
   in ranges above 12 reps, reflecting poorer RIR precision in those conditions.
5. Applies the first matching rule below.

| Condition | Result |
| --- | --- |
| Genuine miss: average target delta ≤ −(deadband + 0.5) | Trim one achievable load step immediately, reps unchanged (failure count 1); deload on the second consecutive under-target session. If no lighter load exists, hold once instead |
| Average target delta ≥ 0, average benchmark delta ≥ 0, best set at/above benchmark, and at least 60% of sets (minimum 2, or the only set) at/above benchmark | Progress |
| Average target delta ≤ −deadband | Trim one rep from each target, same load, and increment the failure count; if every target is already at the rep-range floor, trim one load step instead (a rep trim would change nothing) |
| Otherwise (within one rep of target) | Hold and reset the failure count |

"Progress" is further split by state:

| State | Result |
| --- | --- |
| Rep range still has room | Add one rep to each set based on that set's own target/actual performance; first success moves RIR 3 → 2 and keeps it at 2 while reps climb |
| Top of range hit, predicted reps at the next load are sufficient | Jump to the next achievable load, reset to `repMin`, reset effort phase |
| Top of range hit, next load predicts too few reps, and the range can still expand | Keep the load, expand the top of the range by one rep (up to `repMax + 2`) |
| Expanded range complete, coarse jump, no reliable e1RM, legacy mode | Lower RIR by one before adding load |
| Expanded range complete, coarse jump, block mode; or fixed reps with an unsafe next load | Hold the current target and warn; never force the heavier load |
| No heavier load exists | Block mode keeps the week's RIR target and extends reps up to `repMax + 5`, then holds at the ceiling; legacy mode waves RIR 3 → 2 → 1 → 0 first |

A genuine miss is judged on the session average only: it takes an average
score at least 1.5 points under target (deadband 1.0 + 0.5). One set below the
rep minimum in an otherwise near-target session is a small miss, not a large
miss. A smaller miss (average delta ≤ −1.0) trims one rep but also increments
the failure count; it is no longer a free reset. In block mode a large miss
trims one load step immediately at eased effort (RIR 2 via `rirOverride`, when
the weekly ramp is harder than that); a second consecutive miss deloads.

## Equipment-aware loads

Load jumps come from the actual inventory, never from a fixed increment:

- **Barbell** — all combinations of the owned plates, counted per side and
  doubled. With the default plates (2×2, 2×2.5, 4×5, 2×10 kg) the achievable
  loads are `0, 4, 5, 9, 10, 14, 15, 19, 20, 24, 25, 29, 30, 34, 35, 39, 40,
  44, 45, 49` kg of plates. The bar is ignored and never shown.
- **Dumbbell** — the owned pair sizes, 2, 2.5, 6, 10, 15, 20 kg per hand by
  default. The displayed number is always per hand.
- **Bodyweight** — progresses external load in 2.5 kg added-load steps using
  observed reps/RIR, not an e1RM based on unknown body mass. Pure bodyweight
  (0 added kg) is not an equipment maximum: topping the range at low average
  RIR earns the first +2.5 kg step; otherwise it adds reps or lowers effort
  first. Sessions at bodyweight therefore produce no e1RM trend points, and
  their load decisions use the observed-effort gate exclusively.

Because the ladder is coarse, load selection matters:

- Bench press `30 → 34 kg` is +13.3%. The e1RM model usually predicts fewer
  than six reps at 34 kg, so Overload keeps 30 kg and extends reps first.
- Squat `40 → 44 kg` is +10%. It often triggers the same weight-match decision.
- A small jump such as `34 → 35 kg` (+2.9%) still predicts enough reps, so it
  goes straight to the new load.
- If confidence is too low for a prediction, the exercise profile's percentage
  threshold decides between a jump and a rep expansion.

This is why the app can show "Max load — progressing reps": at 49 kg barbell
plates, 20 kg dumbbells per hand, or 200 kg of added bodyweight load, there is
no heavier load, so the engine switches to an effort wave and rep extension
rather than stalling.

## Deloads

Two consecutive under-target sessions trigger an equipment-aware deload:

- An under-target session is either a genuine miss or a small miss that trims a
  rep (or a load step at the rep floor). The failure count increments for
  both; a near-target hold resets it.
- The second consecutive under-target session deloads.
- The target weight becomes the highest achievable load at or below the
  profile's deload factor. There is no percentage cap on the cut: with coarse
  equipment the actual cut can exceed the ~10% target (20 kg dumbbells down to
  15 kg is a 25% cut; 40 kg barbell plates down to 35 kg). A larger cut is not
  unsafe — it is a bigger reset, and the why sheet shows the load prescribed.
- Reps reset to `repMin`, RIR resets to 3 (RIR 4 during re-entry), and the
  effort phase resets.
- The failure count returns to 0.
- Only when no lighter load exists at all (pure bodyweight at 0 added kg, the
  empty bar at 0 kg of plates, or the lightest dumbbell pair) does the deload
  become a rep and effort reset at the same load instead. Weighted bodyweight
  removes 2.5 kg at a time, down to pure bodyweight.

A first genuine miss trims one achievable load step immediately (reps
unchanged) and increments the failure count. A small miss at the rep-range
floor likewise trims a load step, since trimming a rep would change nothing.
Only when no lighter load exists does a first miss hold the target.

## In-session adjustment

While a workout is in progress, logging a set can quietly adjust the remaining
sets of the same exercise:

- If the actual score is at least the deadband **below** the performed target
  (1 point, or 2 at performed RIR 4+ / above 12 reps), the next set's rep target
  drops by one, but never below `repMin`. The load does not change
  mid-exercise; the sheet explains why trimming a rep is smaller than a plate
  jump.
- If the actual score is at least the deadband (plus one more point when the
  exercise profile expects ≥0.6 reps of fatigue by the next set) **above** the
  performed target, the next set's rep target rises by one, capped at
  `repMax + coarseJumpRepExtension` (or `repMax + maxRepExtension` at the
  equipment maximum). A one-point surplus that normal set-to-set fatigue
  already explains leaves the target unchanged.
- In-session scoring chains off the current target (including adjustments
  already accepted for the performed set); whole-workout grading always uses
  the immutable original prescription.
- Otherwise the next set is unchanged.

The change is only a suggestion. The Focus UI shows an amber banner on the rest
screen; nothing is persisted until the lifter accepts it. Dismissing the sheet
or logging the next set keeps the original target. The banner shows the
performed score (`reps + RIR`) against the prescribed score, so every trim or
raise is traceable to the set that caused it. Workout-level grading always uses
the immutable original prescription, so an accepted in-session adjustment cannot
erase a miss.

## Explanations

Every decision returns an `AutoExplanation` with:

- `headline` — the short result, e.g. `New load: 34 → 35 kg`.
- `summary` — one or two sentences of plain language.
- `benchmark` — the set-by-set math, e.g.
  `Set 1: 9 + 2 = 11 vs 12 · Set 2: 9 + 2 = 11 vs 12` (actual score vs the
  capped-midpoint benchmark for that set's prescription).
- `reasons` — short titled lines tagged with a tone:
  - `info` (blue) — neutral context such as rep range or load check.
  - `caution` (amber) — a hold, a small miss, or an adjustment.
  - `equipment` (red) — an equipment limit was hit.
  - `positive` (green) — a successful progression.
- `equipmentNote` — a permanent reminder about plates-only, per-hand, or added
  weight semantics.

The explanation is persisted as JSON on both the session exercise and the
exercise progress record. Corrupt or missing JSON never blocks a workout; the
UI falls back to a generated explanation from the stored targets.

## Focus UI mapping

The Focus direction turns each set into a single decision:

| Focus element | Engine data |
| --- | --- |
| Hero target | The prescribed `targetWeight × targetReps` at `targetRir` |
| RIR segmented control | Captures the **actual** RIR of the set |
| Weight and rep steppers | Capture the **actual** load and reps performed |
| "Why this target?" | The persisted `AutoExplanation` sheet |
| "Edit target" | Overrides the prescription for an uncompleted set; logged targets are immutable |
| Plate breakdown | The achievable load and per-side plates |
| Max-load pill | `atMaxLoad` from progress/session explanation |
| Rest screen | Logged set, next target, and any in-session adjustment |
| Overview sheet | Every set's target and logged result, tappable to review |
| Today preview | Next prescription per exercise, with the why sheet |
| Progress target card | Effective block/cooldown/deload reps and RIR, max-load pill, why sheet |
| Session detail | Actual reps and RIR, target explanation, max-load pill |

Target and actual are intentionally separate. The hero always shows the
prescription, while the controls show what the lifter actually did. If the two
differ, the UI says so before the set is logged.

## Scientific status

Overload is an evidence-informed heuristic, not a clinically validated
prescription system. RIR-based autoregulation and small progressive changes are
supported in general, but the exact RIR-for-rep exchange, EMA constants,
confidence thresholds, exercise-profile values, re-entry day bands, and effort
steps remain design assumptions.

Current safety policies reflect the reviewed evidence:

- Default block ramps bottom out at **RIR 1**, not RIR 0. Failure training is not
  required for general strength or hypertrophy and adds fatigue.
- Epley effective reps are **clamped at 15** for progression and charts alike.
  Sets beyond the classic 10-rep domain are understated by the clamp rather
  than discarded, which keeps normal 8–12 rep sessions in the trend instead
  of leaving only unusually hard sets to feed predictions.
- A break of at least eight days triggers two conservative RIR-4 re-entry
  sessions. The exact day band is a coaching heuristic, not a validated
  detraining formula.
- Weighted bodyweight progression uses external load, reps, and RIR; it does not
  invent body mass or apply Epley to external load alone.
- RIR noise deadbands widen at RIR 4+ and above 12 reps.

Useful evidence:

- [Grgic et al., 2022 — failure versus non-failure training](https://doi.org/10.1016/j.jshs.2021.01.007)
- [Refalo et al., 2023 — fatigue responses to failure](https://doi.org/10.1186/s40798-023-00554-y)
- [Reynolds et al., 2006 — 1RM prediction limits](https://doi.org/10.1519/R-15304.1)
- [Nuzzo et al., 2024 — load/repetition variability](https://doi.org/10.1007/s40279-023-01937-7)
- [Halperin et al., 2022 — RIR estimation error](https://doi.org/10.1007/s40279-021-01559-x)
- [Bell et al., 2023 — deload consensus](https://doi.org/10.1186/s40798-023-00633-0)

The deterministic simulations verify implementation consistency; they do not
validate real-world prediction accuracy or outcomes.

## Verification

- `test/autoprogression_test.dart` and `test/autoprogression_block_test.dart`
  cover initial targets, original-prescription grading, raw predicted-rep safety
  gates, per-set progression, noisy confidence, equipment limits, bounded
  deloads, incomplete/mixed/missing data, in-session adjustments, block behavior,
  and JSON round-trips.
- `test/autoprogression_sim_test.dart` contains deterministic synthetic-lifter
  simulations for steady progress, fatigue/deload, equipment maximum, and block
  ramps. These are implementation-consistency checks, not scientific validation.
- `test/repository_progression_flow_test.dart` covers concurrent starts, empty
  routines, reset epochs, equipment snapshots, historical units, incomplete/
  mixed/planned-deload history exclusion, missing actuals, and rep records.
- `test/repository_block_lifecycle_test.dart` covers two-session re-entry mode.
- `test/active_workout_adjustment_test.dart` verifies that suggestions are not
  persisted before acceptance and that block context survives set updates.
- `test/rest_notification_race_test.dart` verifies that skipping rest invalidates
  a pending notification schedule.
- `test/progress_target_test.dart` verifies effective deload targets on Progress.
- `test/exercise_editor_equipment_test.dart` verifies that changing equipment
  clears the incompatible starting weight.
- `test/app_clock_test.dart` verifies calendar refresh while the app stays open.
- `test/seed_test.dart` verifies deleted routines are not resurrected.
- `test/equipment_test.dart` covers empty inventories, load normalization, and
  bounded deloads.
- `test/progression_engine_test.dart` keeps the reference-only legacy engine
  (now under `docs/reference/`) covered for historical comparison; it is not
  part of the app.
- `flutter analyze` is clean; `flutter test` passes the full suite.
