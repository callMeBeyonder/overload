# Overload — UI/UX improvement brief for another LLM

Copy everything below the line to the other model, plus attach the screenshots
listed at the end if your tool supports images. The goal: critique the
current UI and propose concrete, prioritized improvements (visual design,
layout, and UX) that can be implemented in Flutter.

---

## 1. Product overview

**Overload** is a local-first Android workout tracker (Flutter/Dart). No
account, no cloud sync, no analytics — all data stays on the phone (Drift /
SQLite). Its differentiator is deterministic, equipment-aware
**autoprogression**: instead of manually calculating weights, the app computes
per-set targets (weight × reps at a target RIR) from the user's logged
history and the equipment they actually own.

**Target user:** a serious home/gym lifter mid-workout, often one-handed,
sweaty, in a hurry between sets. Glanceability and big tap targets matter
more than decoration.

## 2. Features (what the UI must serve)

- **Today dashboard** — date header, active training-block pill
  (e.g. "Block 1 · Week 4 of 6 · RIR 1"), last-7-days stats
  (workouts / sets / kg lifted), a hero card for the next workout with
  exercise preview rows showing targets (e.g. "40 × 8", "RIR 1 · kg plates"),
  a "Start workout" button, resume card for unfinished sessions, and a
  routine-picker sheet ("Change").
- **Routines** — the user's own routines (play button per routine, NEXT
  badge) plus built-in Jeff Nippard / Fitness FAQ programs (31 workouts)
  collapsed into program rows ("3 days/wk · Full Body split · 3 wo") that
  open a day-by-day detail screen. Routine editor: add/remove/reorder
  exercises, sets × rep-range, rest duration, target RIR per exercise.
- **Exercise library** — search, custom exercises with equipment type
  (barbell, dumbbell, bodyweight, weighted bodyweight, machine, cable),
  starting weights, notes, archive/unarchive/reset.
- **Active workout (focus mode)** — the core screen. Exercise strip across
  the top (horizontal, edge-faded) to jump between exercises; elapsed timer;
  per-set target card ("TODAY'S TARGET — 40 × 8 @ RIR 2"), a "Why this
  target?" explanation sheet (shows the progression reasoning + warnings),
  weight/reps steppers and numeric entry, an **effort (RIR 0–6) selector**
  with a colour scale, rest-timer ring countdown after logging a set,
  in-session adjustment suggestions that require explicit acceptance,
  edit-completed-set, finish flow with a summary. Screen stays awake
  (wakelock); a local notification fires when rest ends.
- **Autoprogression engine** (drives most UI copy): targets come from
  equipment load ladders (plate increments per side, dumbbell pair sizes,
  machine stack steps, bodyweight/added-weight steps). Hitting the top of
  the rep range at/below target RIR increases load next time; a break from
  training triggers a conservative re-entry. Every target can explain
  itself ("Why this target?").
- **Training blocks** — calendar blocks (typically 6 weeks) with a weekly
  RIR ramp and a planned deload week; block state (active/paused/deload)
  surfaces in pills and the Today screen.
- **Progress** — fl_chart line/bar charts of estimated 1RM, top weight,
  volume and reps over time; per-metric selector; personal records section;
  recent sessions.
- **History** — past workouts list (date tile, sets, volume, duration) and
  a session-detail screen (per-exercise sets with weight × reps and RIR
  check state).
- **Plate calculator** — enter a target weight, get a per-side plate
  breakdown visual and loadability warnings based on the user's inventory.
- **Equipment** — gym inventory editor: barbell + plate pairs per
  denomination, dumbbell sizes, machine/cable stack steps. This data drives
  all progression math.
- **Settings** — theme mode (System/Light/Dark segmented control), default
  rest time, rest-notifications toggle, training-block card, links to
  Equipment / Exercise library / Plate calculator, About card with app
  version + build number.
- **Details:** haptic feedback on key actions; a "What's new" changelog
  sheet shown after updates; friendly error view; Android rest
  notifications via `flutter_local_notifications`.

## 3. Tech stack & hard constraints

- Flutter 3.44 / Dart 3.12, Material 3, Riverpod state, Drift DB, fl_chart.
- Android-first (package `com.homegym.overload`); iOS sheet style exists
  but Android is the tested platform. No web build.
- **Do not re-add the `phosphor_flutter` package** — its latest release
  (2.1.0) extends `IconData`, which is a final class in current Flutter and
  breaks compilation. Icons are vendored Phosphor fonts (see §4).
- Fonts are bundled static files (`assets/fonts/`), declared in pubspec.
- Accessibility/perf invariants to preserve: tap targets ≥ 44dp; system
  text scale clamped to 1.1×; tabular figures for numbers; tabs are lazily
  built (IndexedStack) so first frame stays fast.
- Widget tests find widgets by visible text and a few icon constants
  (`lib/core/phosphor_icons.dart`), so copy changes have test impact.

## 4. Current design system (as implemented in `lib/core/theme.dart`)

### Colour

| Role | Light | Dark | Use |
|---|---|---|---|
| background | `#F4F5F7` | `#0A0B0D` | page canvas |
| surface (card) | `#FFFFFF` | `#131519` | cards, sheets, nav |
| ink / onSurface | `#0E1116` | `#F2F4F7` | primary text, icons |
| muted / onSurfaceVariant | `#5C6370` | `#9AA2AF` | secondary text (≥4.5:1) |
| line / outlineVariant | `#E3E6EB` | `#242830` | hairlines, dividers |
| fill (inputs, chips) | `#EFF1F4` | `#181A1F` | fields, chip background |
| primary | `#0B7F48` | `#4ADE80` | actions, focus, selection rings |
| onPrimary | `#FFFFFF` | `#052E16` | text on primary |
| primaryContainer | `#D5F3E1` | `#14432A` | selected nav pill, hero tint |
| onPrimaryContainer | `#053F24` | `#BBF7D0` | text on primaryContainer |
| tertiary (info blue) | `#2456D6` | `#8FB2FF` | calendar/info accents |
| tertiaryContainer | `#DDE7FF` | `#1B2F63` | info fills |
| error | `#D92D20` | `#FF6B61` | errors, destructive |
| secondary | ink | `#F2F4F7` | selected segmented segments |

Semantic colours that must keep their meaning: **RIR/effort scale**
0 `#EF4444` (red) → 1 `#F97316` → 2 `#F59E0B` → 3 `#FACC15` →
4 `#22C55E` → 5 `#16A34A` → 6 `#3B82F6` (blue); plate colours per
denomination in the plate breakdown.

### Typography — Inter everywhere (bundled)

One family for everything; tabular figures are forced on all styles.
Display/headline are w800 with tight tracking (−1.6…−0.6); titles w700;
body w400/w500; labels w600. Scale: display 40/34/28, headline 26/22/19,
title 18/16/14, body 16/14/12.5, label 14/12.5/11. AppBar titles are 20px
w800, left-aligned. Section headers are small uppercase muted labels.

### Shape, icons, components

- Radii: cards 22, buttons 18, tiles/rows 16, inputs 14, sheets 28 (top),
  nav container 28, pills fully rounded. Cards are flat surface colour with
  no border (`calmCardDecoration`); only the floating bottom nav casts a
  soft shadow.
- Icons: **Phosphor** glyphs (regular weight; filled when selected/done),
  declared as plain `IconData` constants in `lib/core/phosphor_icons.dart`
  (69 glyphs). Equipment mapping: barbell & dumbbell → barbell glyph,
  bodyweight → person, machine → faders, cable → line segments.
- Bottom nav: floating rounded bar (own container in `home_shell.dart`
  with a soft green stadium indicator), 5 tabs — Today (calendar),
  Routines (barbell), Progress (chart line), History (clock-ccw),
  Settings (gear); filled icon + bold label when selected; re-tapping the
  current tab scrolls it to top.
- Primary buttons: filled green, 54px tall, radius 18; FABs and secondary
  actions are tonal/stadium. Inputs: filled neutral, radius 14, green
  1.5px focus ring. Sheets: draggable bottom sheets (stupid_simple_sheet),
  drag handle, radius 28.
- Motion: FadeForwards page transitions (Android), InkRipple splash,
  ~160ms easeOutCubic container animations, animated rest ring.
- Page rhythm: 16px side padding, section-header labels, stat-tile rows
  (big number + uppercase micro-label), exercise rows with a 44px tonal
  icon tile, exercise name (w600/700), prescription caption
  ("3 × 6–10 · 2:30 rest"), and a large tabular target at the right
  ("40 × 8") with an RIR caption beneath.

## 5. Screen-by-screen current layout

- **Today** (`today_screen.dart`): scrollable column (header inside the
  scroll): date eyebrow + big title + subtitle, block pill, "Last 7 days"
  stat card, then a large soft-green hero card with NEXT WORKOUT chip,
  workout title, exercise count, full-width Start button, and the exercise
  preview list continuing on white inside the same card. Calculator icon
  button top-right. Pull-to-refresh.
- **Routines** (`routines_screen.dart`): AppBar + library icon; Routines /
  Programs segmented toggle; white card list of your routines with NEXT
  badge and round play buttons; sage-tinted programs panel with JN-· code
  chips, workout counts, chevrons; green extended "New routine" FAB.
  Program detail: day rows (UPPER/LOWER chips) that expand to exercise
  lists with sets × reps.
- **Active workout** (`active_workout_screen.dart` + `widgets/focus_*.dart`):
  AppBar with close/menu; horizontal exercise strip (selected = black
  filled tile, others white, edge fade mask); elapsed time + progress;
  target card; set table (SET / TARGET / YOU / RIR columns); effort
  selector 0–6 as large tiles with colour dots; weight & reps stepper
  cards; sticky bottom action bar button ("Log set · rest 2:30" / "Set
  starting weight") with hint caption. Rest timer appears as a ring +
  big countdown.
- **Progress** (`progress_screen.dart`): metric selector, large line/bar
  chart card (estimated 1RM etc.), records/PR tiles, recent sessions list.
  Empty state with chart icon when no data.
- **History / Session detail**: summary card (sets, volume, duration),
  session rows with date tiles; detail shows exercises and per-set
  completion checks with RIR captions.
- **Editors** (routine/exercise/equipment): grouped cards, filled fields,
  segmented option rows, icon list tiles; picker sheets with search.
- **Settings**: Appearance segmented (System/Light/Dark with icons), rest
  defaults segmented, notification switch tile, Training block card, Gym
  link tiles, About card (accent icon tile, name, version).

## 6. Known issues / open questions for critique

- The user feels the UI still looks "dated" despite the token refresh
  above — please identify what specifically reads dated (hierarchy,
  density, card monotony, chart styling, empty states?) and propose a
  stronger visual direction, not just token tweaks.
- One-handed mid-workout usability of the focus screen (stepper sizes,
  effort selector, bottom bar) — is anything mis-scoped?
- Dark mode is the device default for the owner; ensure light/dark parity.
- Known small gap: saving in the exercise editor has no haptic feedback
  (everywhere else does).
- Charts (fl_chart) have had only colour-role updates; critique readability.

## 7. What I want from you

1. A short critique of the current UI (what looks dated, what works).
2. Prioritized improvements (P0/P1/P2) per screen, with the *why* tied to
   the workout-between-sets context.
3. Concrete design tokens if you propose changes: exact hex colours,
   font sizes/weights (Inter only, or argue for a different bundled font),
   radii, spacing — for both light and dark.
4. Flutter implementation notes: which widgets/themes to change
   (`ThemeData` component themes, existing files), any packages worth
   adding (and their maintenance risk), and accessibility checks
   (contrast, 44dp targets, text scaling).
5. Call out anything that would break the constraints in §3.

## 8. Reference material in the repo

- Screenshots of the current build: `build/visual_check/`
  (`today_light.png`, `today_dark.png`, `routines_light.png`,
  `workout_light.png`, `settings_light.png`, `progress_light.png`, …)
  plus on-device captures (`device_today.png`, `device_routines.png`).
- Older redesign explorations (HTML): `mockups/` and `mockups/redesign/`.
- Theme source of truth: `lib/core/theme.dart`; icons:
  `lib/core/phosphor_icons.dart`; shared widgets: `lib/ui/widgets/common.dart`.
