# Performance audit

Measured on 20 December 2026.

**Device:** Xiaomi 24053PY09I, Android 16 (API 36), arm64, 1236×2750 @ 480 dpi
(412×916 logical), display currently in 60 Hz mode (16.7 ms frame budget),
Impeller/Vulkan backend. **Build:** profile (`flutter run --profile`), version
1.2.0+3. Debug builds were not measured.

## Measurements

| Scenario | Result |
|---|---|
| Cold start, Activity `am start -W` after clearing recents (3 runs) | 698 ms / 700 ms / 619 ms `TotalTime` |
| Cold start, engine trace (`--trace-startup`) | 181 ms to first frame, 114 ms framework init, 220 ms first frame rasterized |
| Scrolling Today + tab switches, UI thread (`Animator::BeginFrame`) | p50 2.0 ms, p90 3.9 ms, p99 19.5 ms, max 42.9 ms |
| Same, raster thread (`GPURasterizer::Draw`) | p50 6.0 ms, p90 8.1 ms, p99 19.5 ms, max 30.8 ms |
| Pure scrolling Today, UI thread | p50 1.6 ms, p90 3.5 ms, p99 12.5 ms |
| Pure scrolling Today, raster thread | p50 6.4 ms, p90 16.0 ms, p99 17.0 ms, 14/338 frames over 16.7 ms |
| Memory after the session (`dumpsys meminfo`) | PSS 292 MB, RSS 426 MB, Graphics 116 MB, native heap 44 MB |
| `Canvas::saveLayer` | 587 calls over 338 scroll frames (~1.7 per frame) |

The raster thread, not the UI thread, is the bottleneck. The UI thread has
headroom except for isolated spikes (42.9 ms worst frame during navigation).

## P0 - per-frame and visible jank

1. **`ShaderMask` edge fades force a `saveLayer` every frame.**
   `HorizontalEdgeFade` (`lib/ui/widgets/horizontal_edge_fade.dart:12`) uses
   `ShaderMask` + `BlendMode.dstIn`, and it is used six times, including the
   always-visible recovery strip on Today (`today_screen.dart:665`). Any
   `ShaderMask` repaints its child into an offscreen layer on every frame while
   the child scrolls. This is the main source of the saveLayer count above.
   *Fix direction:* overlay a static gradient (IgnorePointer) instead of a mask,
   or only enable the fade when the row is actually scrollable.

2. **Tab transition fades the whole screen with `Opacity`.**
   `home_shell.dart:224` wraps the entire `IndexedStack` in an `Opacity`
   between 0.55 and 1. Any opacity below 1 forces a full-screen saveLayer
   (13.6 MB at this resolution) for the 180 ms transition, which matches the
   raster p99 of 19.5 ms around navigation.
   *Fix direction:* keep the directional slide and drop the opacity tween, or
   crossfade only a cheap snapshot/overlay.

3. **Active workout rebuilds the whole screen every second.**
   `_startElapsed` (`active_workout_screen.dart:266`) and `_tickRest`
   (`:1494`) call `setState` on the screen state. Each tick rebuilds the hero,
   set table, steppers, effort card, bottom bar and the animation widget
   (whose `didUpdateWidget` re-runs classification and variant matching). The
   elapsed timer runs even when the rest view is showing, and the rest timer
   runs while minimized.
   *Fix direction:* expose the ticking values through `ValueNotifier`s and
   rebuild only the clock/dial with `ValueListenableBuilder`; stop the elapsed
   timer while the rest view is on screen.

4. **Every stepper/RIR tap rebuilds the whole workout screen.**
   `_stepWeight`, `_stepReps`, `_setRir`, `_replaceSet` etc. all `setState` on
   the screen state (`active_workout_screen.dart:659`, `:716`, `:724`,
   `:555`). `_replaceSet` also copies the full `SessionDetail` and every
   exercise/set view on each save.
   *Fix direction:* make the input row/steppers own their state, or use
   selectors so only the affected subtree rebuilds.

5. **The animation painter allocates per frame.**
   In `_ExerciseMotionPainter.paint` (`exercise_animation.dart:1113`):
   - a `RadialGradient` shader is created on every frame for the spotlight
     (`:1134`);
   - `_stageChrome` and `_tempoBar` lay out fresh `TextPainter`s on every
     frame (`_paintText`, `:1439`) - text layout is one of the most expensive
     canvas operations;
   - poses are drawn 3x per frame (main + two ghost samples, `:1180`);
   - `Paint` objects are allocated throughout the pose helpers.
   *Fix direction:* cache the gradient shader and the `TextPainter`s keyed by
   text/style, reuse `Paint` instances, and skip ghost sampling in holds.

## P1 - memory and scaling with history

6. **Progress photos are decoded at full resolution.**
   Picking uses `ImagePicker().pickImage(source: gallery)` with no
   `maxWidth`/`imageQuality` (`history_screen.dart:772`), and all four
   `Image.file` usages pass no `cacheWidth`/`cacheHeight` (`:817`, `:936`,
   `:1636`, `:1713`). A 12 MP photo is ~48 MB decoded in the 100 MB image
   cache; Graphics memory is already 116 MB without opening photos.
   *Fix direction:* downscale at pick time and set `cacheWidth` to the
   display width for every thumbnail.

7. **Backup export/restore runs on the UI isolate.**
   `buildBackupJson` (`lib/data/backup.dart`) reads every table and pretty-
   prints the whole database with `JsonEncoder.withIndent` synchronously;
   restore `jsonDecode`s the document and inserts row by row. With a year of
   set logs this is multi-MB of string work while the UI is blocked.
   *Fix direction:* run encode/decode in an isolate (`Isolate.run`), keep the
   transaction on the DB isolate, and batch inserts.

8. **Per-exercise history queries scan all set logs.**
   `getExerciseHistory` (`repository.dart:2770`) and
   `getPerformanceHistory` (`:2845`) join the full set-log history for an
   exercise with no SQL limit, even though `getPerformanceHistory` accepts a
   `limit`. Cost grows every session the lifter logs.
   *Fix direction:* order desc by session date and LIMIT at SQL level (by
   session, not set), or maintain the derived `exercise_progress_rows`.

9. **The replacement picker loads whole tables into memory.**
   `getReplacementSuggestions` (`repository.dart:1851`) selects every
   `session_exercises` row (grows forever) and every `routine_exercises` row
   just to count and dedupe.
   *Fix direction:* `SELECT exercise_id, COUNT(*) ... GROUP BY` and a
   `DISTINCT exercise_id` query.

10. **Hidden tabs stay alive and eagerly re-run all queries.**
    `IndexedStack` (`home_shell.dart:234`) keeps every visited tab built, and
    the providers they watch are not autoDispose (e.g. `historyProvider`,
    `providers.dart:399`). Every version bump (finish/leave/import) re-runs
    `getRecentWorkouts(60)`, muscle stats, previews and more for tabs nobody is
    looking at. During an active workout the whole tab shell underneath still
    rebuilds on each bump.
    *Fix direction:* pause subscriptions for offstage tabs (Riverpod 3
    supports pausing) or drop `IndexedStack` for the lazy pattern used
    elsewhere.

11. **Today pays for the full History page-1 query.**
    `historyProvider` (`providers.dart:399`) fetches 60 sessions with all their
    sets; Today only needs the last workout, the weekly streak and the recap
    (`today_screen.dart:172`). `weekHistoryProvider` already exists for the
    7-day card, so this is pure duplication.

## P2 - startup and database

12. **Startup does 6+ sequential marker checks before the first frame.**
    `main.dart:57` awaits `repository.initialize()`, which runs
    `seedIfNeeded`, `ensureRoutineTemplateKeysIfNeeded` and four
    `ensure...IfNeeded` passes (`repository.dart:168-176`), each a round trip;
    `seedIfNeeded` also loads the whole exercises table just to check
    emptiness (`seed.dart:3042`). On this device the engine first frame was
    181 ms, so the headroom is real but small; on older phones it matters.
    *Fix direction:* read all markers in one query, short-circuit, and move
    non-critical ensures after the first frame.

13. **Workout preview runs one query per exercise.**
    `getWorkoutPreview` calls `getLastCompletedSessionDate` per exercise
    (`repository.dart:1351`) inside the preview build.
    *Fix direction:* one grouped `MAX(completed_at) ... GROUP BY exercise_id`.

14. **Database pragmas.**
    WAL is enabled (`database.dart:368`), but `synchronous` stays at FULL and
    no `temp_store`/`mmap_size` is set. `synchronous=NORMAL` is the usual
    pairing with WAL and cuts fsync cost on writes.

## Micro findings

- `_RecoveryFigurePainter.shouldRepaint` compares `regions.toString()`, which
  allocates two strings on every rebuild check (`today_screen.dart`).
- `_WeekCard` and `_WeeklyRecapCard` each loop the whole history list on every
  Today rebuild; fine at 60 sessions, wasteful if the limit grows.
- `ExerciseAnimation._cameraFor` uses a static cache (good); a miss draws five
  full poses into a bounds tracker.
- `LedDot` shadows (`tactile.dart:99`) are blurs on the raster thread; many
  LEDs per screen add up.

## What is already good

- `getRecentWorkouts` batches routine/exercise/set lookups instead of N+1
  queries, and history paginates with `SliverList`.
- Perf indexes exist for sessions, session exercises, set logs, progress rows
  and routine exercises.
- The animation repaints through `CustomPainter(repaint:)` with no 60 fps
  widget rebuilds, and the camera cache is static.
- `RepaintBoundary` isolates each tab; `MediaQuery.of` is used in exactly one
  widget; `appClockProvider` refreshes on real boundaries rather than polling.
- The startup splash, skeleton loaders and post-frame notification init keep
  first paint honest.

## Suggested order

1. `cacheWidth` on photos + downscale at pick (memory, easy).
2. Replace `ShaderMask` fades and the full-screen tab `Opacity`.
3. Scope the workout timers and stepper state.
4. Cache the animation painter's shaders and text layouts.
5. Isolate backup encode/decode.
6. SQL limits/aggregates for history queries.
7. Pause offstage tab subscriptions.

## Fixes applied (20 December 2026)

- **Photos:** the gallery picker now caps at 1600 px / quality 88, and every
  `Image.file` sets a display-sized `cacheWidth`.
- **Edge fades:** `HorizontalEdgeFade` draws two 22 px gradient overlays
  instead of a `ShaderMask`, removing the per-frame `saveLayer`.
- **Tab transition:** the full-screen `Opacity` tween is gone; the slide
  remains.
- **Workout timers:** the elapsed clock is a `ValueNotifier` consumed by the
  progress row, and the rest countdown drives the rest view and peek chip
  through a `ValueNotifier`; neither calls `setState` per second anymore.
- **Animation:** the spotlight shader is cached in quantized steps and
  `TextPainter`s are cached, so labels are no longer laid out per frame.
- **Backup:** JSON encode and decode run on a worker isolate (`Isolate.run`
  through tiny top-level helpers so the DB connection is never captured);
  covered by the round-trip test.
- **History queries:** `getExerciseHistory`, `getPerformanceHistory` and
  `getExercisesWithHistory` are bounded/aggregated in SQL; the replacement
  picker uses grouped counts and `MAX(completed_at)` instead of loading whole
  tables; preview and session-detail progress rows are filtered to the
  exercises they need.
- **Startup:** the seed emptiness check is `LIMIT 1`; WAL now pairs with
  `synchronous = NORMAL`.
- **Hidden tabs:** each tab is wrapped in `TickerMode(enabled: active)`.
  Riverpod 3 pauses widget subscriptions when TickerMode is off, so hidden
  tabs stop re-running queries and rebuilding on data bumps.
- **Recovery figure:** `shouldRepaint` compares region values instead of
  allocating strings.

Still open: stepper/RIR taps still rebuild the whole workout screen
(tap-driven, bounded), and Today still consumes the 60-session history page
for the weekly recap.

### Re-measured after the fixes (same device, same profile build, same script)

| Scenario | Before | After |
|---|---|---|
| Scrolling Today, UI thread | p50 1.6, p90 3.5, p99 12.5, max 17.3 ms | p50 1.8, p90 4.2, p99 9.2, max 15.5 ms |
| Scrolling Today, raster thread | p50 6.4, p90 16.0, p99 17.0 ms, 14/338 over | p50 6.4, p90 8.5, p99 17.0 ms, 10/334 over |
| Scrolling Settings, raster thread | - | p50 5.8, p90 7.0, p99 11.4 ms, 1/258 over |

The UI thread now stays inside the frame budget for the whole scroll run.
Raster p50 is unchanged, and a Settings scroll shows the same ~6 ms baseline
with ~1.2 `saveLayer` per frame, so the remaining raster cost and layers are
app-wide (text/glyph atlas, shared chrome), not specific to Today's cards.
