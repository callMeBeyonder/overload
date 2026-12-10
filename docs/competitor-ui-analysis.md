# Competitor UI/UX teardown — MacroFactor Workouts vs Strong vs Hevy, vs Overload

Research date: 10 Dec 2026. Sources are each app's official help center /
product pages (cited inline), store listings, and independent reviews.
No hands-on time with the competitor apps; UI claims are traced to those
sources. Overload's side is described from the current codebase
(`lib/ui/**`, `lib/core/theme.dart`, `docs/ui-improvement-brief.md`).

## TL;DR — the spectrum

| | Logger ←→ Coach spectrum position | One-line pitch |
|---|---|---|
| **Strong** | Pure logger ("think less, lift more") | Fastest, cleanest manual log; tells you nothing about what to lift next |
| **Hevy** | Logger + social, coaching bolted on (Trainer) | Fast logging + feed/community + cheap/free tier |
| **MacroFactor Workouts** | Progression-first coach | Rule-based smart progression from RIR; you log effort, it steers load/reps |
| **Overload** | Progression-first coach (local-first) | Equipment-honest autoprogression with explanations; no account/cloud/social |

Overload's closest relative is MacroFactor Workouts. The useful borrowings
below are mostly *logging-speed and feedback* patterns from Strong/Hevy
wrapped around Overload's existing engine — not their social/paywall layers.

---

## 1. MacroFactor Workouts (SBS)

**Positioning:** "Workout tracker that auto-adjusts to maximize gains."
Paid only ($11.99/mo, $71.99/yr, no free tier; 7-day trial). Rule-based
(not AI) smart progression is the headline feature.

**Logging screen anatomy (from their help docs):**
- Two timers pinned at top: workout duration (left) and rest timer (right,
  starts when a set is completed; tap to ±10s or restart at presets).
- Current exercise header + action bar ("Weighted Chest Dip, Set 1 of 4").
- Set table rows: set number, **Previous Performance** column (or "No
  Previous"), weight, reps, checkmark to complete. Uncheck to undo.
- Auto-advances to the next exercise when all sets are checked.
- **Minimize workout:** keep the workout active while navigating the rest
  of the app; duration timer keeps counting. Pause, discard, settings and
  gym settings live in a bottom-sheet menu.
- RIR logged per set on a 0–6+ scale; optional but "strongly recommended"
  because recommendations depend on it.

**Progression:** benchmark = rep-range midpoint + target RIR; performance
score = reps + actual RIR. Exceed → targets rise; fall short → weight
trims slightly, immediately, from a trended 1RM estimate. "Expand Rep
Range" widens the range when the next plate jump is too coarse (their
example: 100×8 → try 100×9 instead of forcing 105×8); it can be disabled
to stay in-range. Impossible recommendations (range/RIR/equipment limits)
surface a warning wand with concrete fixes.

**Around the workout:** smart warm-up planner; plate calculator driven by
per-gym profiles (bars/plates per location — home vs commercial gym);
drop sets, failure sets, partials, myoreps, supersets; unilateral L/R
tracking; exercise swaps with smart suggestions; 900+ exercises with tips
and 600+ Jeff Nippard technique videos (3 angles); custom exercises;
notes at workout/exercise levels.

**After the workout:** summary screen with front/back body map of muscles
trained, PRs/highlights, total volume, duration, start time, per-exercise
breakdown (editable). Insights: per-muscle volume charts, PR tracker,
progress photos/body metrics (shared with the nutrition app), customizable
dashboard. Programs: generated from goals/equipment or built manually;
select Jeff Nippard programs importable via spreadsheet (you must own them).

**Signature patterns worth stealing:** previous-performance column;
dual-timer header; minimize-don't-abandon workout; body-map summary;
equipment-aware warnings with one-tap fixes; adherence-neutral tone
("recommendations are informative, not punitive").

## 2. Strong

**Positioning:** "Think less. Lift more." A notebook replacement — the
fastest manual logger in its class (reviews consistently: start → log set
in ~3 taps). No coaching: it shows history, you decide.

**Logging UX (the core pattern):**
- Starting a routine pre-fills **last session's weight/reps into every
  field**. Logging = confirm/edit numbers, tap check → rest timer fires
  automatically (configurable default, per-exercise durations).
- Set types: warm-up / failure / drop; supersets + grouped exercises;
  custom exercises; notes; RPE support.
- Templates ("routines") with drag reorder; massive exercise library.
- Calculators: plate calculator + warm-up calculator.

**Around the workout:** graphs for volume and 1RM progression, best sets,
body-part heat map, body measurements; Apple Watch app, Siri Shortcuts,
Live Activities/Dynamic Island rest timer; Strong Cloud sync; CSV export.
PRO ($49.99/yr) gates advanced charts. Free forever account for basics.

**Signature patterns:** pre-filled fields + check-to-complete as the
fastest possible loop; rest timer that starts itself; ruthless visual
quiet (no coaching graphics, no feed, no streaks machinery); per-exercise
history graphs. Also a cautionary tale from their 2025 update backlash:
changing prefill logic to pull "random old" numbers instead of the most
recent session enraged users — *previous values must be predictable*.

## 3. Hevy

**Positioning:** logger + social. Fast manual logging wrapped in profiles,
feeds, likes/comments, challenges/leaderboards; generous free tier
(Pro $2.99/mo). Coaching (Trainer) was bolted on later.

**Logging UX:**
- Routines in folders; "+ Start Empty Workout" for improvised sessions.
- Previous values under a **PREVIOUS** tab while logging, configurable
  (last performance overall vs. from this routine only).
- Set types (warm-up/drop/failure), per-set RPE column (opt-in), notes
  (routine-level, live, and pinned), clickable video links per exercise.
- Supersets with "smart superset scrolling"; warm-up set calculator with
  adjustable formula; plate calculator launched from the set row
  (calculator button above the keyboard) using your bar/plates.
- **Live PR notifications** mid-workout the moment a set completes a
  record (1RM, most reps, duration) — the motivational core of the app.

**Finish/save flow:** name, volume, sets, editable duration/start time,
up to 3 photos/2 videos, private-by-default options; then a celebratory
summary graphic: ordinal workout number ("472nd workout"), active streak,
PR highlights, last-7-days consistency, shareable in transparent/light/
dark variants.

**Analytics (deepest of the three):** per-exercise page with heaviest
weight, projected/true 1RM, best set/session volume, most reps, set
records per rep target, Strength Level percentile (big-3, by age/weight/
sex), tap-any-PR-to-jump-to-that-workout; muscle-group set counts
(30d/3mo/1yr/all-time), muscle distribution chart + body diagram, main
exercises, calendar with streaks and year/multi-year zoom, monthly
report + Year in Review, progress photos + 14 circumference measurements.
Plus widgets, Live Activities, watch apps (Apple + WearOS), Strava,
public API.

**Signature patterns:** live PR pops; previous-values tab; finish-screen
celebration card; calendar+streaks; monthly recap; per-exercise record
tables (best weight at 1/3/5/8/10… reps).

## 4. Pattern matrix (Overload included)

| Pattern | MacroFactor | Strong | Hevy | Overload today |
|---|---|---|---|---|
| Set logging loop | Table + check; auto-advance | Prefilled fields + check | Row check + set types | Stepper pods + effort tiles + big CTA |
| Previous performance visible | Column in table | Prefilled fields | PREVIOUS tab | Only inside card caption ("Last time …") in some states |
| Effort logging | RIR 0–6+, central | RPE optional | RPE column optional | RIR 0–6, central, pre-selected to target |
| Rest timer | Dual-timer header, ±10s tap | Auto-start on check | Auto-start, per-exercise | Docked panel after logging + notification |
| Leave workout & browse | **Minimize (timer continues)** | Live Activity | Live Activity/widgets | Trapped in workout route; resume card on Today |
| Progression guidance | Smart Progression (trended e1RM) | None | Trainer (Pro) | Engine + "Why this target?" (explainability lead) |
| Supersets | Yes | Yes (grouped) | Yes (smart scroll) | **No explicit pairing** (strip approximates switching) |
| Warm-up handling | Smart warm-up planner | Warm-up calculator | Warm-up calculator (formula) | Warm-up sets exist; no ramp generator |
| Plate calculator | From gym profile | Yes | From set row | Standalone screen + in-workout sleeve visual |
| Finish summary | Body map + PRs + volume | Simple | Ordinal/streak/PR share card | Volume/time/sets stat tiles |
| Live PR feedback | Summary highlights | — | **Live mid-workout pops** | None in-workout (PRs live in Progress) |
| Analytics | Per-muscle volume, PR tracker, dashboard | Volume/1RM graphs, heat map | Deepest: records table, strength level, calendar, monthly/yearly | Per-exercise charts + PR tiles; no muscle volume/calendar |
| Programs/templates | Generated + custom + Nippard import | Templates | Routines/folders + library + community | Custom + seeded Nippard/FitnessFAQ |
| Technique help | 600+ Nippard videos | Exercise library | Illustrations/animations | Notes field only |
| Platforms | iOS/Android | + Watch, Siri, Live Activities | + Watch (incl. WearOS), widgets, web | Android only |
| Account/cloud | Account (nutrition sync) | Account + cloud | Account + social | **None — local-first (positioning strength)** |
| Price | $71.99/yr, no free tier | Free + PRO $49.99/yr | Free + Pro $2.99/mo | Free (no monetization) |

## 5. Where Overload already leads

- **Explainability:** "Why this target?" with benchmark math, warnings and
  equipment notes — stronger than MacroFactor's wand warnings and far
  beyond Strong/Hevy. Keep and surface it more (see previous-performance
  item below — it's the same trust pattern).
- **Equipment honesty:** ladders from your actual plates/pairs/stack,
  sleeve visual, loadability warnings with nearest-loadable chips.
  MacroFactor reviewers still flag "suggested weights clash with my
  equipment"; yours can't by construction.
- **Periodization:** planned block deloads + RIR ramp (per Pelland 2024,
  hypertrophy rewards proximity-to-failure work with fatigue managed).
  Neither MacroFactor nor Hevy publishes automatic deload/volume
  periodization (Mesostrength, a smaller paid app, is the exception).
- **Privacy/positioning:** no account, no feed, no ads — MacroFactor
  markets the same stance but still requires an account/subscription.

## 6. Gaps ranked against Overload's current screens

### P0 — adopt next (data already in Overload)
1. **Previous-performance reference in the log flow.** All three
   competitors show it at the point of logging (MF column, Strong
   prefill, Hevy PREVIOUS tab); Overload buries it in a caption.
   `lastSetsProvider` already exists — surface a compact
   "Last time: 40 × 8 @RIR2" line in the target card / set table.
   (Strong's 2025 backlash lesson: always *most recent*, predictable.)
2. **Live PR feedback.** Hevy pops PRs mid-workout; MF highlights them in
   the summary. Overload computes records (`personalRecordsProvider`)
   only in Progress. Flag a PR on the set that sets it (subtle badge,
   no interruption) and list session PRs in the finish summary.
3. **Minimize workout instead of trapping the user.** MF keeps the
   workout alive while browsing the app. Overload's workout is a pushed
   route; closing it forces finish/discard decisions. A persistent
   mini resume bar (or shrinking to the Today resume card pattern)
   removes a real friction point during long rests.
4. **Richer finish summary:** session PRs + per-exercise highlights +
   volume-by-muscle line (muscleGroup already exists on Exercise) —
   halfway to MF's body-map summary without needing a body map asset.

### P1 — next tier (small feature builds)
5. **Supersets.** Every competitor has them; Overload's strip allows fast
   switching but no pairing/next-up ordering. Needs a grouping flag on
   routine exercises + strip ordering by pair.
6. **Warm-up ramp generator.** MF smart warm-ups / Hevy warm-up formula /
   Strong warm-up calculator all synthesize ramp sets from the working
   weight. Overload has warm-up sets but no generator; the ladder makes
   this a 5-line % ramp (e.g. 40/60/80% × 5).
7. **Per-exercise performance page.** Hevy's exercise page (bests table,
   weight-for-rep records, tap-through history) vs Overload's chart-only
   Progress. `getPersonalRecords` + `getExerciseHistory` already supply
   the data; add best-set-per-rep-target table.
8. **Muscle-group volume + calendar.** Hevy/Strong/MF all chart sets per
   muscle (Strong heat map; Hevy calendar+streak). Overload has
   `muscleGroup` seeded per exercise — a weekly sets-per-muscle chart and
   a History calendar strip are pure presentation wins.

### P2 — deliberate skips / later
9. **Technique videos** (MF's 600+ Nippard videos): licensing/effort;
   notes field covers the text version. Revisit only via importable
   program media.
10. **Widgets / Live Activities / watch apps:** real engagement wins for
    Hevy/Strong, but WearOS + widgets are new native surface; the
    rest notification already covers phone-locked rest. Revisit after P0.
11. **Progress photos / body measurements:** new domain (photos on a
    local-first app is fine storage-wise); only if you want the
    transformation-journey loop Hevy/MF sell.
12. **Social/templates/community (Hevy) and paywalls (MF/Strong PRO):**
    explicitly *not* copying — they conflict with Overload's
    no-account, local-first positioning, which the research framing
    above treats as a feature, not a gap.

## 7. Second wave — additional popular apps surveyed

### Alpha Progression (closest analog to Overload)
Equipment-aware auto-progression like Overload: recommendations use your
previous workouts *and* sets logged today, respect your configured weight
increments (per equipment, even per exercise), and "suggest more reps when
the next weight is too big a jump" — the same coarse-jump expansion
Overload implements. Optional RIR targets with periodization and deloads
(Pro). Plan generator from goals/equipment/muscle priorities; 795 real-gym
exercise videos; PRs, streaks, achievements and strength rating made
visible ("charts for pretty much anything"); multiple gym profiles;
offline logging; **no account required** (guest = on-device, optional sync)
— the same privacy stance as Overload. Free tier is generous (logging +
videos); Pro ($12.99/mo, $79.99/yr) gates recommendations, charts and
generators. Logging mockups show per-set weight/rep rows with the
recommendation inline. *Lesson for Overload:* per-exercise increment
overrides and an "achievements/streaks made visible" layer are the two
things Alpha surfaces that Overload doesn't.

### Fitbod (recovery-driven generation)
The design centre is a **muscle-recovery heat map**: every muscle group
carries a 0–100% recovery score (fully recovered ≈ up to 7 days) that
drives exercise selection, so you never hit the same tissue two days
running. Workouts are generated from goals + equipment + recovery, with
like-for-like exercise swaps mid-workout (a significant swap can cascade
to other exercises). Per-muscle strength scores and volume/intensity/
recovery insights are the analytics layer. *Lesson:* a recovery/readiness
visual on Today is cheap for Overload — `muscleGroup` and session history
already exist — and it makes the "Change" routine decision explainable.

### Boostcamp (free-first library + builder)
14,000+ programs (130+ coach-designed) free; the design centre is the
**program builder**: multi-week mesocycles with phases, supersets/drop
sets, customizable warmup templates, intensity targets as RPE, RPE range,
or %1RM. Logging: RPE 6–10 with plain-language hints ("Could do 2 more
reps") — Overload's "N reps in reserve" caption already matches this
pattern. Signature analytics: **live PR badges + Lifetime/This Week PR
boards** (free), a free **Weekly Report** recap, and a free **Strength
Score** (0–100, DOTS-based vs bodyweight/sex/age across 13 lifts).
Auto Progression (reads every set, sets next weight/reps) is Pro
($4.99/mo) — i.e. Boostcamp free = logger, Pro = coach, the inverse of
MacroFactor. Lock-screen Live Activity shows exercise/set/rest.
*Lessons:* weekly recap card (Overload has the 7-day data; packaging it as
a "report" is presentation only) and a bodyweight-relative strength score
(needs a bodyweight input Overload doesn't collect).

### RP Hypertrophy (mesocycle/volume-landmark coach)
Built around Israetel's volume landmarks (MV/MEV/MAV/MRV): start near the
low end, add sets weekly while feedback (pump, soreness, workload,
recovery prompts after sessions) permits, RIR targets per set, deload at
MRV. The only surveyed app that **auto-adjusts weekly set counts**, not
just loads. Trade-offs users report: rigid structure, starting volume
feels insultingly low, exercise picking can be fiddly. *Lesson:* the
feedback-prompt loop (30-second post-set soreness/pump taps) is the
unique mechanism; Overload's blocks ramp RIR but never sets. Adopting
even a passive version (log soreness, show volume landmarks per muscle)
is a bigger domain change — P2.

### JEFIT (the OG power logger)
Oldest of the set (2010), still positioned on "deepest training analysis":
1,400+ exercise HD videos, prefill-last-time logging, session summaries,
cloud backup, routine database/sharing; Elite ($12.99/mo) unlocks longer
graph ranges and swap exercises. UI is denser and more dated than the
field, but retention comes from data depth and history completeness.
*Lesson:* analytics depth and a trustworthy exercise database are moats
that survive dated visuals — Overload's seeded program/exercise data and
history tap-throughs are the right assets; don't chase visual churn at
their expense.

### Nike Training Club / Gymshark Training (consumer content)
The opposite pole: photography-led, editorial design (bold imagery,
confident oversized typography, trainer video with timed cues and
progress chrome), free guided-workout libraries and multi-week plans for
general audiences. Gymshark Training's shutdown (covered by 2026
roundups) is the cautionary tale: content-led apps churn; tools that
log/coach retain. *Lesson:* Overload's "precision instrument" direction
is correctly *not* this — but NTC's hero typography/image hierarchy is
worth studying for the Today screen's first viewport.

### What the second wave changes in the Overload gap list
- **New P1:** muscle-recovery % heat strip on Today (Fitbod pattern;
  data exists via `muscleGroup` + session dates).
- **New P1:** weekly recap packaging of the existing 7-day stats +
  streak (Boostcamp Weekly Report pattern; data exists).
- **New P1:** mid-workout exercise swap that carries the prescription
  targets to the substitute (Boostcamp/Fitbod pattern).
- **New P2:** strength score vs bodyweight (needs bodyweight logging);
  per-exercise increment overrides (Alpha pattern; inventory is already
  per-denomination, so this is config depth, not new math).
- **Confirmed skips:** video libraries (Alpha/MF/NTC content spend),
  community/program marketplaces (Hevy/Boostcamp/JEFIT networks) —
  both conflict with the local-first, single-user design.

## Sources

- MacroFactor Workouts: product page (macrofactor.com/workouts), help
  center articles 305 (Smart Progressions), 310 (How to Log a Workout),
  372 (Progressive Overload), 373 (Lowering Weight/Reps), 385 (RIR),
  392 (Very High Reps).
- Strong: strong.app + features copy; App Store listing; reviews
  (Lifehacker, The Verge via strong.app testimonials; griptapp/repreturn/
  appcomrade logging-speed analyses).
- Hevy: hevyapp.com feature pages (Log & Track Workouts, Gym Progress,
  Exercise Performance), Play/App Store listings, help guide 2026.
- Head-to-head: Mesostrength "Hevy vs MacroFactor Workouts" (Nov 2026) —
  logger-vs-programmer spectrum, logging comparison table, pricing.
- Science (from the companion research pass): Pelland et al. 2024
  (PMID 38970765); Schoenfeld et al. 2017 (PMID 28834797); Helms et al.
  2016 (PMID 27531969).
- Second wave: Alpha Progression (alphaprogression.com product/guide/
  fact sheet), Fitbod (fitbod.me algorithm + insights articles, help
  center recovery docs), Boostcamp (boostcamp.app/features + program
  library), RP Hypertrophy comparisons (Mesostrength, Gript, JEFIT blog),
  JEFIT (jefit.com features/log-track), Nike Training Club (nike.com/ntc-app)
  and Gymshark Training sunset coverage (Peak BFF, 2026).
