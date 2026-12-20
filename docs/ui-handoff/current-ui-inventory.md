# Overload — Current UI and Feature Inventory

**Handoff purpose:** describe the app exactly as it exists today — every screen, sheet, state, interaction and data rule — so an external designer or LLM can redesign it without losing features or changing product semantics by accident. This is an inventory, not a redesign proposal.

**Snapshot:** 20 December 2026 · Overload `1.2.0` build `3` · Android package `com.homegym.overload` · Flutter.

Current screenshots live in [`screenshots/`](screenshots/):

- [`01-today.png`](screenshots/01-today.png)
- [`02-routines.png`](screenshots/02-routines.png)
- [`03-progress-empty.png`](screenshots/03-progress-empty.png)
- [`04-settings.png`](screenshots/04-settings.png)
- [`05-active-workout.png`](screenshots/05-active-workout.png)

| Screenshot | Screen and state shown |
|---|---|
| `01-today.png` | Today tab in dark theme, no completed workouts: dashboard header, block pill, empty “Last 7 days” card, next-workout card for Full Body A with six unset targets, and the bottom navigation. |
| `02-routines.png` | Routines tab in dark theme: search, Routines/Programs segment, “Your routines” panel with five routines and play buttons, and the Programs section. |
| `03-progress-empty.png` | Progress tab in dark theme with the empty state: ghost trend line, “No progress yet”, and the Progress/History segment. |
| `04-settings.png` | Settings tab in dark theme: Appearance/theme, Workout defaults/rest, Health Connect, and the start of Training block. |
| `05-active-workout.png` | Active workout in dark theme on a fresh workout: exercise strip, timer, first-time target card, exercise animation, set table, effort selector and the “Set starting weight” bottom action. |

The screenshots cover only the dark theme and the empty-dashboard/first-workout states. Populated charts, history, the routine editor, sheets, dialogs and the light theme are documented below from source.

---

## Contents

1. [Product summary](#1-product-summary)
2. [Information architecture and navigation](#2-information-architecture-and-navigation)
3. [Design system](#3-design-system)
4. [Screen-by-screen inventory](#4-screen-by-screen-inventory)
5. [End-to-end flows](#5-end-to-end-flows)
6. [Data, rules and domain behaviour](#6-data-rules-and-domain-behaviour)
7. [State, feedback and copy patterns](#7-state-feedback-and-copy-patterns)
8. [What the app does not have](#8-what-the-app-does-not-have)
9. [Semantics a redesign must preserve](#9-semantics-a-redesign-must-preserve)
10. [Source map](#10-source-map)

---

## 1. Product summary

Overload is a **local-first strength-training tracker** built around **deterministic, equipment-aware autoprogression**. Targets are written by the app, not typed by the user: they enter a starting weight once, log what they actually lift and how many reps they had left (RIR), and the app writes the next target from that performance. A deliberate manual override exists during a workout.

The primary loop:

1. **Today** shows the next workout, every exercise's prescribed target, and a plain-language reason for each target.
2. The user starts the workout and logs each set: weight, reps, RIR, optional set type.
3. A rest timer runs between sets, with optional Android notification actions.
4. Finishing the workout writes the next targets for every exercise.
5. **Progress** and **History** show strength trends, records, bodyweight, photos and past sessions.

### Product promise

- **Automatic targets.** The engine writes load, reps and RIR from logged performance; starting weight is the only setup input. A manual override is available but never required.
- **Respect the equipment the user actually owns.** Loads snap to owned plates, dumbbell pairs or a 2.5 kg stack ladder. The bar is ignored; barbell numbers mean plates only.
- **Show the reasoning.** Every target can open a “Why this target?” sheet with the calculation, warnings and equipment note.
- **Change a live target only with explicit acceptance.** In-session suggestions are offered, never silently applied.
- **Stay private.** No account, cloud, analytics or ads. Data stays on the phone.

### Constraints and non-goals

| Constraint | Detail |
|---|---|
| Platform | Flutter, phone-first; Android release. iOS paths exist in shared widgets (Cupertino sheets, Health Connect is Android-specific). |
| Storage | Local Drift/SQLite database; progress photos stored in app storage via `path_provider`. |
| Account | None. No login, cloud sync, analytics, telemetry or ads. |
| Units | Kilograms only, fixed `kg` label. No lb/kg toggle. |
| Theme | Light, dark or system. |
| Type | Inter for all text; tabular figures everywhere. |
| Icons | Vendored Phosphor regular/fill/bold glyphs. No Material icons in product surfaces. |
| Charts | `fl_chart` only. |
| Layout | Single-column phone layout; no tablet-specific breakpoints. |
| Text scaling | Clamped at `1.1×`; layouts truncate rather than reflow into alternate arrangements. |
| Orientation | No orientation-specific layouts observed. |

### Audience

A home-gym lifter who wants a serious, low-friction progression tool: they own a bench, rack, barbell, plates and dumbbells; they care about load, reps, RIR and plate math; they do not want to configure a coach or maintain a spreadsheet.

### Product vocabulary

| Term | Meaning in the app |
|---|---|
| **Target** | The prescribed weight, reps and RIR for one set. |
| **RIR** | Reps in reserve: how many reps were left before failure (0–6). |
| **Set type** | Normal, Warm-up, Failure or Drop. |
| **Routine** | An ordered list of exercises with sets, rep range and rest. |
| **Program** | A seeded collection of routine “days” grouped by name prefix (`JN ` / `FF `). Not a separate database entity. |
| **Block** | A 4–8-week calendar-based RIR ramp ending in a planned deload. |
| **Deload** | A planned easy week: bottom of rep range, RIR 4, same load. |
| **Max load** | The heaviest load currently achievable with the user's equipment. Progression then moves through reps and effort. |
| **Re-entry** | A conservative mode after an 8+ day break: RIR 4, ≤8 reps, first load stepped down. |

---

## 2. Information architecture and navigation

### Navigation map

```
HomeShell (bottom nav, 4 tabs)
├── Today                         index 0
│   ├── Plate calculator           full-screen push
│   ├── Choose workout             bottom sheet
│   ├── Why this target?           bottom sheet
│   └── Active workout             full-screen push
├── Routines                      index 1
│   ├── Program detail             full-screen push
│   ├── Routine editor             full-screen push
│   ├── Exercise library           full-screen push
│   │   └── Exercise editor        full-screen push
│   └── Active workout             full-screen push
├── Progress                      index 2
│   ├── Progress | History         segmented control
│   ├── Why this target?           bottom sheet
│   └── Session detail             full-screen push
│       └── Progress (exercise)    full-screen push
└── Settings                      index 3
    ├── Equipment                  full-screen push
    ├── Exercise library           full-screen push
    └── Plate calculator           full-screen push

Global overlays
├── What's new                     bottom sheet, once per release
├── Mini resume bar                above nav bar on Routines / Progress / Settings
└── Active workout                 also reachable from the mini bar and session flows
```

### Screen/route inventory

| Screen | Entry points | Primary job |
|---|---|---|
| Startup | App launch | Initialize data; show dark skeleton or recovery error. |
| Home shell | After startup | Four-tab persistent shell; changelog; mini resume bar. |
| Today | Tab 0 | Show next workout, weekly state and last workout; start/resume/discard. |
| Routines | Tab 1 | Browse personal routines and programs; search/filter; start/edit/create. |
| Program detail | Tap a program row | Show a program's days, exercises and start/edit actions. |
| Routine editor | Create routine; tap routine; program day “Edit workout” | Edit routine summary, exercise order, sets/reps/rest, supersets. |
| Exercise library | Routines app-bar action; Settings → Gym | Browse/search/filter exercises; create/edit/archive/reset. |
| Exercise editor | Library plus; library row; add-exercise picker “Create new exercise” | Create or edit one exercise, defaults, starting weight, notes. |
| Active workout | Today start/resume; Routines play; program day play; mini resume bar | Log sets, rest, adjust, review, finish/discard/leave. |
| Progress | Tab 2 | Per-exercise target, trend chart, records, recent sessions. |
| History body | Progress → History segment | Session list/calendar, bodyweight, strength score, photos, volume landmarks. |
| Session detail | Today last workout; Progress recent session; History tile/calendar day | Read-only completed-session summary and set-by-set detail. |
| Settings | Tab 3 | Theme, rest defaults, notifications, Health Connect, block, gym, about. |
| Equipment | Settings → Gym → Equipment; plate calculator “Edit plates” | Edit plate counts and dumbbell sizes. |
| Plate calculator | Today header; Settings → Gym | Convert a plates total into per-side plates and nearest loads. |

### Shell behaviour

- **Four tabs**, in this order: **Today** (`calendarDots` regular/fill), **Routines** (`barbell`), **Progress** (`chartLineUp`), **Settings** (`gear`).
- Bottom bar is docked, not floating: `surface` background, 1 px top border in `outlineVariant`, `SafeArea(top: false)`, Material `NavigationBar` 64 px high, selected destination has a stadium `primaryContainer` pill, labels always shown at 12 px.
- Tabs are kept alive in an `IndexedStack`; unvisited tabs start empty and are prewarmed after startup. Each has its own primary scroll controller and a `RepaintBoundary`.
- Tapping the already-selected tab scrolls that tab to the top over 300 ms with a selection haptic; tapping another tab switches instantly with a selection haptic.
- A **mini resume bar** appears above the nav bar on Routines, Progress and Settings whenever a workout is unfinished. It is hidden on Today because Today has the full resume card. Tapping it opens the active workout.
- System status/navigation bar icon brightness follows the app brightness (dark icons in light theme, light icons in dark theme).
- **What's new** is shown once per release on first frame if the stored seen version is older. It is a draggable bottom sheet with a bullet per change and a single **Got it** button; closing it marks the release seen.
- **Startup** uses a dark-only skeleton even if the saved theme is light, then swaps to the saved theme.

---

## 3. Design system

### 3.1 Visual language

The app calls its visual system “a precision gym instrument”:

- **Flat, bordered surfaces.** Cards are 1 px `outlineVariant` outlines on neutral fills, with no shadows, elevation or tint.
- **One signal colour.** Green is reserved for the primary action, the current selection, success and progress. Blue is informational, amber is a warning, red is an error.
- **Tight, engineered geometry.** 16 px card radii, 12 px inputs, 14 px buttons, 24 px dialogs/sheets, 999 px pills.
- **Numbers are the interface.** Every number is tabular; weights, reps, RIR, timers, totals and chart axes align.
- **Uppercase micro-labels** carry structure (`TODAY'S TARGET`, `SET`, `EFFORT`, `WHAT YOU DID`, `UP NEXT`).
- **Quiet chrome.** App bars are page-coloured, left-aligned, 18 px bold, no shadow; the content is the visual event.
- **Green-tinted active states** use `primaryContainer` fills rather than saturated green blocks, except the main CTA.

### 3.2 Colour

| Token | Light | Dark |
|---|---|---|
| Background / page | `#F5F6F8` | `#0A0C12` |
| Surface / card | `#FFFFFF` | `#131722` |
| Ink / primary text | `#0D1015` | `#F4F6FA` |
| Muted text | `#5A6270` | `#9BA7BC` |
| Line / `outlineVariant` | `#E2E5EB` | `#212A3D` |
| Fill / `surfaceContainer` | `#ECEEF2` | `#1B2231` |
| `outline` | `#CBD1DC` | `#33415C` |
| Primary | `#0B7F48` | `#34D399` |
| On primary | `#FFFFFF` | `#05291B` |
| Primary container | `#E3F6EC` | `#0B2A20` |
| On primary container | `#064E2B` | `#6EE7B7` |
| Secondary | `#0D1015` | `#F4F6FA` |
| Tertiary / info blue | `#2456D6` | `#6EA8FE` |
| Tertiary container | `#E8EEFF` | `#16294F` |
| Error | `#D92D20` | `#FF6B61` |
| Error container | `#FEE4E2` | `#3A1714` |
| Warning | `#D97706` | `#FBBF24` |
| Warning container | `#FEF3C7` | `#2E230B` |
| Elevated sheet surface | `#FFFFFF` | `#1C2434` |

Dark surface containers ascend monotonically: `#0C0F16` lowest → `#10141E` low → `#171D2B` container → `#1D2536` high → `#263146` highest.

**Semantic use**

- **Green**: primary CTA, selected filters/segments, next-workout markers, completed checks, positive deltas, PR trophies, current set highlights.
- **Near-black / near-white secondary**: selected metric pills and the selected theme/rest segments; deliberately distinct from green action.
- **Blue / tertiary**: informational banners, adjustment banners, “info” tones, lower/upper program tags.
- **Amber**: target warnings (`CHECK TARGET`), deload status, unprescribed warnings, plate-loading warnings.
- **Red**: validation, destructive confirmations, errors, missed targets, plate-loading failures.
- **RIR scale** 0→6: `#EF4444`, `#F97316`, `#F59E0B`, `#FACC15`, `#22C55E`, `#16A34A`, `#3B82F6`. Used as dots, chips and the effort selector.
- **Plate colours**: 10 kg red `#E24A4A`, 5 kg blue `#3E7BFA`, 2.5 kg green `#2FA36B`, 2 kg yellow `#F2C14E`, 1.25 kg purple `#9B6BD6`, everything else grey `#6B7280`.

### 3.3 Typography

Inter throughout, all styles carry tabular figures.

| Style | Size / weight / notes |
|---|---|
| `displayLarge` | 38, w700, h1.05, ls −0.8 |
| `displayMedium` | 30, w700, h1.1, ls −0.6 |
| `displaySmall` | 26, w700, h1.15, ls −0.5 |
| `headlineLarge` | 26, w700, h1.15, ls −0.6 |
| `headlineMedium` | 20, w700, h1.2, ls −0.3 |
| `headlineSmall` | 18, w700, h1.22, ls −0.3 |
| `titleLarge` | 18, w700, h1.25, ls −0.2 |
| `titleMedium` | 16, w600, h1.3, ls −0.1 |
| `titleSmall` | 14, w600, h1.35 |
| `bodyLarge` | 15, w500, h1.4 |
| `bodyMedium` | 14, w400, h1.5 |
| `bodySmall` | 12.5, w500, h1.4, muted |
| `labelLarge` | 14, w600, h1.2 |
| `labelMedium` | 12, w600, h1.2, ls 0.1 |
| `labelSmall` | 11, w600, h1.15, ls 0.4, muted |

Screen-local overrides are common: numeric hero values 26–34 px w700–w800, card/section titles 14–20 px w700–w800, uppercase micro-labels 10–11 px w700–w800 with 0.5–1.1 letter-spacing.

### 3.4 Spacing, shape and surfaces

- **Page gutters**: 16 px on all tabs and most secondary screens.
- **Card padding**: typically 14–18 px; list panels 16 px; compact stat tiles 11–13 px.
- **Gaps**: 6–12 px between list rows, 10–14 px between cards, 20–28 px between major sections.
- **Bottom list padding**: `max(system bottom inset, minimum)` with minimums of 28–100 px depending on screen (100 on Routines to clear the FAB and nav; 28 on Settings/Progress/Plate calculator; 30 on Today).
- **Radii**: cards 16; feature cards 22; dialogs 24; sheet top 24; inputs 12; buttons 14; icon tiles 10–16; pills/stadium 999; play buttons circular 48.
- **Borders**: 1 px `outlineVariant` on cards; 1.5 px on focused inputs and selected workout cards; 2 px on selected photo thumbnails; 3 px left bar on the current set row; 3 px top accent on the next-workout card.
- **Shadows**: none on cards, app bars or nav; tooltip/popup menu elevation only.

### 3.5 Recurring components

| Component | Description |
|---|---|
| **Card / `calmCardDecoration`** | Surface fill, 1 px outline, radius 16, no elevation. |
| **SectionHeader** | `titleSmall` w600, padding `(2, 28, 2, 10)`, optional trailing action. |
| **InfoPill** | Stadium pill, 10×5 padding, optional 12 px icon, `labelSmall` w600 ls 0.3; neutral or accent-tinted at 10% alpha. |
| **BlockPill** | Stadium, bordered, shows block week/RIR, `PAUSED` or `DELOAD`. |
| **StatTile** | `surfaceContainer`, radius 12, 1 px outline, icon + label, 22 px w700 value. |
| **EmptyState** | 64 px circle, 28 px icon, 18 px w800 title, muted message, optional CTA. |
| **ErrorState** | 42 px warning icon, “Something went wrong”, error text (4 lines max), optional “Try again”. |
| **CountStepper** | Minus/plus 48×48 icon buttons, 52 px value slot, optional suffix, disabled at bounds. |
| **Segmented control** | Stadium track `surfaceContainer`, raised selected segment `secondary`/`surfaceElevated` (or white), 13 px w600, animated 160 ms. |
| **Filter/choice chips** | Stadium, fill background, selected `primaryContainer`, min 44 px touch height. |
| **Search field** | Filled input, min height 48, magnifier prefix, clear suffix only when non-empty. |
| **List panel row** | 1 px hairline divider inset 16, title 15 w700, muted subtitle, trailing caret or action. |
| **Sheet** | Draggable, 24 px top radius, opaque elevated surface, drag handle, max height 85–90%. |
| **Dialog** | 24 px radius, 19 px w800 title, 15 px muted body, text + filled actions. |
| **Snackbar** | Floating, inverse surface, radius 14, w600 text; error variant uses heavy haptic. |
| **Chart** | Primary curved line, dashed horizontal grid, gradient area fill, 1 px tooltip border, tabular labels. |
| **Exercise animation** | Code-drawn thick-stick figure on a card; no images or video. |
| **Plate stack** | Barbell sleeve drawing with coloured per-side plates. |

### 3.6 Iconography

Phosphor glyphs, vendored as `IconData`. Common glyphs:

- Navigation: `calendarDots`, `barbell`, `chartLineUp`, `gear`.
- Workout: `play`, `timer`, `check`, `checkCircle`, `caretRight`, `caretDown`, `dotsThreeVertical`, `slidersHorizontal`, `arrowsLeftRight`, `trash`, `x`, `floppyDisk`.
- Targets: `sparkle`, `lightning`, `trendUp`, `target`, `chartLine`.
- Equipment: `barbell` (barbell and dumbbell), `faders` (machine), `lineSegments` (cable), `personSimple` (bodyweight), `calculator`, `ruler`.
- Feedback: `warningCircle`, `warning`, `info`, `lightbulb`, `bookOpen`, `archive`, `arrowCounterClockwise`, `plusCircle`, `minusCircle`, `link`.

Icons default to 22 px, ink colour; controls use 18–20 px; micro-labels use 12–16 px.

### 3.7 Motion and haptics

- **Page transitions**: Android uses `FadeForwardsPageTransitionsBuilder`; other platforms keep their default.
- **Sheets**: draggable app sheets (`stupid_simple_sheet`; Cupertino sheet on iOS), opaque `surfaceElevated`, 24 px top radius, modal barrier black at 45%.
- **Micro-motion**: segmented selection 160 ms `easeOutCubic`; RIR cells 150 ms; set rows/effort notes 160 ms; hero values cross-fade 180 ms; exercise strip auto-centres over 200 ms; routine detail expansion 200 ms; scroll-to-top 300 ms.
- **Exercise animation**: one rep 1700 ms each direction, `repeat(reverse: true)`, ease-in-out; tap pauses/plays; pause/slow-lowering variants reshape the curve; reduced motion holds a mid-rep pose and hides the play control.
- **Haptics**:
  - `tap()` → `selectionClick`: tab switches, chips, metric pills, set selection, RIR taps, dialog confirm, photo compare selection, snackbars.
  - `light()` → `lightImpact`: opening sheets, superset success.
  - `medium()` → `mediumImpact`: starting/saving/finishing a workout, pull-to-refresh, exercise save.
  - `success()` → `mediumImpact`: bodyweight save.
  - `warning()` → `heavyImpact`: error snackbars, rest timer completion.

### 3.8 Accessibility and platform behaviour

- **Text scale** is clamped at 1.1; long names truncate with ellipsis instead of reflowing.
- **Touch targets**: 44–48 px minimum; play buttons 48; chips wrapped to 44; TextButtons 44; search fields 48.
- **Semantics**: segmented options expose button/selected/label; exercise animation exposes a description; icon buttons have tooltips; RIR dots expose “RIR n”.
- **Keyboard**: `ScrollViewKeyboardDismissBehavior.onDrag` on all long forms; dropdowns and popup menus explicitly unfocus; sheets and save bars add keyboard/view insets.
- **Scrollbars**: a 4 px ink-at-32% scrollbar is forced on every vertical scrollable on Android/iOS; desktop/web use platform defaults.
- **Edge-to-edge**: content draws under system bars; top `SafeArea` on Today; app bars elsewhere; bottom padding reserves gesture/nav space.
- **Wakelock**: enabled for the duration of an active workout.
- **Notifications**: rest-timer completion only; scheduled while the app is backgrounded; actions “Next set” and “+30s”.
- **Health Connect**: one-way export of bodyweight entries and finished workouts on Android.
- **Local data**: Android backup is disabled to keep the local-only promise.

## 4. Screen-by-screen inventory

Each screen below records: purpose and entry points, layout from top to bottom, interactive states, exact user-facing copy, and the sheets/dialogs it owns. Copy is quoted from source; preserve its meaning unless the redesign deliberately changes product language.

### 4.1 Startup

**Purpose:** open the local database and show the first frame quickly without a white flash.

- `main()` enables edge-to-edge mode and installs a friendly error widget, then runs a startup shell.
- **Loading:** a dark-theme `MaterialApp` with a static three-bar skeleton (200×22, 150×14, 176×14, rounded, white at 12% alpha) centred on a dark scaffold. No logo, animation or progress indicator.
- **Failure:** dark-theme screen with a 48 px warning icon, “Overload could not open your training data.”, the raw error underneath, and a `FilledButton.icon` “Try again” that re-runs initialization.
- **Success:** swaps to the normal `OverloadApp` with the saved theme, clamped text scale and `HomeShell`.
- Startup also initializes notification plumbing after the first frame; this is invisible unless a rest notification action needs it.

### 4.2 Home shell and “What's new”

**Purpose:** persistent four-tab frame, cross-tab resume affordance, and release notes.

**Layout**

- Body is a four-child `IndexedStack`; only visited tabs are built, then all tabs are prewarmed shortly after startup.
- Bottom navigation is docked: `surface` fill, 1 px top border, 64 px `NavigationBar`, selected stadium `primaryContainer` indicator, regular/fill Phosphor icons, always-visible 12 px labels.
- **Mini resume bar** sits directly above the nav bar when a workout is unfinished and the current tab is not Today:
  - 44 px primary circle with a play glyph.
  - Routine name (or “Workout in progress”), then “`done` of `total` sets · in progress” or “In progress”.
  - Trailing green “Resume”.
  - Tapping opens `ActiveWorkoutScreen` for the unfinished session.
- Tapping the current tab scrolls it to the top if it is scrolled; tapping another tab switches with a selection haptic.

**“What's new” sheet**

- Shown on first frame when the stored seen version is older than the installed version.
- Light haptic; draggable sheet; title “What's new” at 18 px w800.
- One bullet row per unseen release note (`•  ` plus text), then a full-width “Got it” button.
- Closing marks the current version seen. It does not block the app.
- 1.1.0 notes cover: rest notification actions; bodyweight/strength charts; photo comparison/calendar; Health Connect; set types/duration/distance/unilateral; routine search and folders.

### 4.3 Today

**Purpose:** the daily dashboard and launch point. Shows what to train next, what happened recently, and the current block.

**Entry:** tab 0. **Exits:** plate calculator, choose-workout sheet, active workout, session detail.

**Shell and states**

- Nested `Scaffold`, `SafeArea(bottom: false)`.
- Loading: centred spinner.
- Error: shared `ErrorState` with “Try again” invalidating `todayProvider`.
- Data: pull-to-refresh (medium haptic) invalidating today, week history and active block. The list is always scrollable, padded `(0, 8, 0, max(system bottom, 30))`; cards use 16 px side gutters.
- A 26 px page-coloured gradient sits at the very top so content fades under the status bar while scrolling.

**Layout, top to bottom**

1. **Dashboard header** (no app bar)
   - Uppercase weekday date, e.g. “TUESDAY, 15 DECEMBER” (11–12.5 px, muted).
   - “Today's training” in 26 px w700.
   - Context subtitle:
     - Unfinished workout: “Workout in progress — pick up where you left off”.
     - Workouts in the last 7 days: “N sessions in the last 7 days — keep it rolling” (singular “session”).
     - No recent history: “Log your first session today”.
   - Right: 48×48 rounded-square icon button, `calculator`, tooltip “Plate calculator”, `surfaceContainer` fill → plate calculator.
2. **Block pill** if a block exists: left-aligned standard `BlockPill` (`Block 1 · Week 2 of 6 · RIR 2`), or `PAUSED` / `DELOAD`.
3. **Recovery strip** — a silent, horizontally scrolling row of muscle-group chips with faded edges.
   - Built from the last-trained date per muscle group, sorted most recent first; groups touched within 14 days, otherwise the six most recent.
   - Chip: timer icon + “Quads · 57%” or “Quads · today”.
   - Recovery = `round(days since × 100 / 7)`, clamped 0–100.
   - At ≥80% the chip is green (`primaryContainer`); below that it is neutral (`surfaceContainer`).
   - Hidden entirely if no muscle has ever been trained.
4. **“Last 7 days” card** — bordered card, title 14 px.
   - Three equal metrics separated by hairlines: **Workouts**, **Sets**, **kg lifted** (compact volume).
   - Window is today plus the previous six calendar days.
   - If zero sets: “No sets logged in the last 7 days.”
   - If the current Monday-start week and the previous one both contain a workout: green lightning + “N-week streak”. Streak counts consecutive Monday-start weeks ending now with at least one workout.
5. **Weekly recap card** — hidden if neither this week nor last week has a workout.
   - Title “Weekly recap”.
   - Two rows, “This week” and “Last week”: “2 workouts · 14 sets · 3,250 kg”.
   - The previous-week row carries a small delta pill versus last week's volume: “+12%”, “−8%” or “—”; green text for positive, muted otherwise. Hidden if last week's volume is zero.
   - Optional “Most trained: Chest · 9 sets”, chosen by highest weekly volume.
6. **Primary action card** — exactly one of the following.

   **A. Resume card** (unfinished workout)
   - White surface, 1.5 px blue (`tertiary`) border, radius 16.
   - 38 px primary play tile; uppercase green “WORKOUT IN PROGRESS”; routine name; right-aligned “8/18”.
   - 5 px progress bar; “Started 2h ago · 8 of 18 sets logged”.
   - Primary “Resume” (play icon) and outlined “Discard”.
   - Discard opens a dialog: “Discard workout?” / “All sets logged in this workout will be lost and your targets will stay the same.” / Keep · Discard. Failure snackbar: “Could not discard workout: …”.
   - Resume opens the active workout; returning refreshes the dashboard.

   **B. Preview loading card** — three grey skeleton bars while a chosen routine's targets load.

   **C. Next workout card** — the normal state.
   - 3 px primary accent strip across the top.
   - Green “NEXT WORKOUT” pill with lightning; right-side tonal “Change” button with left/right arrows.
   - Routine name in 20 px w700; “6 exercises · 18 sets”.
   - Full-width primary “Start workout” (disabled with “Add exercises first” and helper copy when the routine has zero sets).
   - Hairline; then one exercise row per exercise.
   - **Exercise row**:
     - 40 px muscle-tinted tile with equipment icon.
     - Name (16 px w600, max 2 lines).
     - “3 × 8-12 · 2 min rest”.
     - Optional pills: “MAX LOAD · REPS” (green, trend icon) when the target is the top of the equipment ladder; “CHECK TARGET” (amber, sparkle) when the stored explanation contains warnings.
     - Right: “40 kg × 8” or “+10 kg × 8” or “BW × 8”, then a coloured RIR dot + “RIR 2”; if weight is not yet set, “· set at workout”.
     - Tapping the row opens the shared **Why this target?** sheet for that exercise.
   - If any exercise is new: a lightbulb note, “One exercise is new. Set its starting weight during the workout and Overload remembers it.” (or “N exercises are new…”).
   - Change opens the routine picker sheet. Start begins the session.
   - On finish, returning shows “Workout saved. Next targets are ready.” On start failure: “Could not start workout: …”.

   **D. No-routines card** (no preview at all)
   - Barbell tile, “Build your first routine”, explanatory body, “Open routines” button that switches to the Routines tab.
7. **Last workout** (if any)
   - Section header “Last workout”.
   - Tappable bordered row: check tile, routine name, “Yesterday · 18/18 sets · 4,120 kg · 52 min”, caret.
   - Opens session detail.
8. **Progression tip**
   - Neutral rounded box, green sparkle: “Targets are automatic. Hit the prescribed reps at the target effort and Overload adds a rep. Two genuine misses in a row trigger a deload. Tap any target to see the math.”

**Choose workout sheet**

- Draggable app sheet; title “Choose workout” (18 px w800).
- Subtitle: “Pick any routine for today. Progression is tracked per exercise, so the order does not matter.”
- Loading spinner, error with retry, or empty state “No routines / Create a routine first.”
- Personal routines appear first under “YOUR ROUTINES” (header only when programs also exist), then one section per program.
- Program rows use the day label as the title and the full routine name as the subtitle; personal rows use the routine name.
- Selected row: `primaryContainer`, green check. Others: `surfaceContainerLow`, caret.
- Tapping pops the routine id; Today loads that preview without starting.

**Why this target? sheet (Today preview)**

- Shared auto-explanation sheet, title = exercise name, subtitle “Next target”.
- Headline and summary come from the stored explanation, or a fallback:
  - “Set a starting weight” when no load exists; copy explains that the weight is entered once during the workout.
  - Otherwise a load summary such as “30 kg × 10 @ 2 RIR” with copy that the target was written from logged sets.
- Reasons include rep range, effort, block context, equipment maximum, deload or re-entry when applicable.
- Ends with an equipment note and a tonal “Got it” button.

### 4.4 Routines

**Purpose:** browse, search and organise personal routines and seeded programs; start or edit them.

**Entry:** tab 1. **Exits:** program detail, routine editor, exercise library, active workout.

**App bar**

- Title “Routines”.
- Action: `bookOpen`, tooltip “Exercise library”.
- Extended FAB: plus + “New routine”.
- Creating a routine opens a text prompt: title “New routine”, hint “e.g. Full Body A”, Cancel / Create. Creating pushes the routine editor. Failure: “Could not create routine: …”.

**States**

- Loading: centred spinner.
- Error: `ErrorState` with “Try again” invalidating routines.
- Empty: `EmptyState` with barbell icon, “No routines yet”, “A routine is an ordered list of exercises with sets, rep ranges and rest. Overload uses it to prescribe each workout.”, and “Create a routine”.
- Data: pull-to-refresh (medium haptic), always-scrollable list, side padding 16 for controls, bottom padding 100.

**Layout, top to bottom**

1. **Search** — “Search routines and programs”, magnifier prefix, clear `x` suffix when non-empty. Case-insensitive match against routine name or program display name.
2. **Folder chips** — only if at least one personal routine has a folder. Horizontally scrolling row with faded edges: “All” plus sorted folder names. Selected chip is `primaryContainer`; tapping scrolls it into view. If the selected folder disappears, selection resets to “All”.
3. **Routines / Programs segmented control** — only when programs exist. Stadium track, “Routines” | “Programs”, 44 px high.
4. **“Your routines” panel** (when Routines is selected and at least one personal routine matches)
   - Bordered card with a header title and a trailing count.
   - One hairline-divided row per routine:
     - 15 px w700 name, ellipsized.
     - Green “NEXT” pill when this routine is Today's next workout.
     - Subtitle: first three exercise names joined by ` · `, then “N ex · N sets”. Example: “Barbell Back Squat · Barbell Bench Press · Barbell Row · 6 ex · 18 sets”.
     - Right: circular 48×48 play button; green-tinted when NEXT, neutral otherwise; tooltip “Start <name>”. Shows a spinner while starting.
     - Tapping the row opens the routine editor.
5. **Programs section** (when at least one program matches; shown below “Your routines” in Routines mode, and on its own in Programs mode)
   - Header “Programs” plus the total workout-day count, e.g. “31 workouts”.
   - One bordered row per program:
     - Code badge such as “JN·UL” on a neutral tile.
     - Program name 15 px w700.
     - Subtitle “3 days/wk · Full Body split”.
     - Trailing workout count such as “3 wo” and a caret.
   - Tapping opens program detail.
6. **Footer** — “Routines rotate in the order shown on the Today screen. Tap a program to open its days, or tap a routine to edit it.”
7. **Start flow**
   - Guard duplicate starts with a busy set.
   - If another unfinished session exists: snackbar “A workout is already in progress. Resume it from Today first.”
   - Otherwise starts the session, pushes the active workout, and on return bumps the workout version.
   - If the workout finished: “Workout saved. Next targets are ready.”
   - Failure: “Could not start workout: …”.

**Programs**

Seeded programs are virtual groups of routines whose names start with `JN ` or `FF ` and contain ` — `. There is no enrollment, schedule or program-level progress; each day is an ordinary routine and participates in Today's rotation.

| Program | Code | Days | Meta |
|---|---|---|---|
| JN Fundamentals | JN·F | 3 | Full Body split |
| JN Essentials | JN·E | 3 | FB / Upper / Lower |
| JN Upper/Lower | JN·UL | 6 | Size & Strength |
| JN Full Body 4x | JN·FB4 | 4 | High Frequency |
| JN Min-Max | JN·MM | 5 | 2 hard sets/exercise |
| FF Full Body | FF·FB | 4 | Hybrid program |
| FF Push/Pull/Legs | FF·PPL | 6 | Hybrid program |

### 4.5 Program detail

**Purpose:** show one program's week-1 days and let the user inspect, start or edit a day.

**Layout**

- App bar: program display name.
- Scrollable list, side padding 16, bottom max(system, 32).
- Eyebrow (10–11 px, green w600):
  - Fitness FAQ programs: “Fitness FAQ · Week 1”.
  - Jeff Nippard programs: “Jeff Nippard · Wave 1 · Week 1”.
  - Other groupings: omitted.
- Title: display name, 20 px w800, tight leading.
- Subtitle: “4 days/wk · 4 workouts · Week 1”.
- **“Workouts” panel** with trailing day count.
  - Each day row:
    - Optional “LOWER” / “UPPER” tag if the day label starts with lower/upper; blue tint.
    - Title is the part after “ — ”, e.g. “Lower 1”.
    - Subtitle “6 exercises · 18 sets” (or “Loading exercises…”).
    - Circular 48×48 play button; tooltip “Start <label>”.
    - Tapping the row expands/collapses it; the first day starts expanded.
  - Expanded content: hairline, then exercise rows: name (14 px w600) and “3 × 8–12” (or fixed “3 × 8”) on the right.
  - “Edit workout” text button with pencil pushes the routine editor for that day.
- Footer: “Week 1 starting workouts. Overload progresses each exercise from here — add load or reps as your sets improve. Tap ▶ to start a day now.”
- Starting a day uses the same duplicate-session guard and snackbars as Routines.

### 4.6 Routine editor

**Purpose:** edit one routine's name/folder, exercise order, per-exercise prescription and supersets.

**Entry:** create routine, tap a routine row, program day “Edit workout”. **Exits:** add-exercise picker, exercise editor, active workout not directly.

**App bar**

- Title = routine name, or “Routine” while loading.
- Trailing `dotsThreeVertical`, tooltip “Routine options”: “Rename routine” (pencil), “Delete routine” (trash). Hidden until loaded.
- FAB: plus + “Add exercise”.

**States**

- Loading spinner.
- Error `ErrorState` retrying the routine detail.
- Null: “Routine not found” / “This routine has been deleted.”
- Data: pull-to-refresh (medium haptic), bottom padding max(system, 100).

**Layout**

1. **Summary card**
   - 44 px green-tinted `listBullets` tile.
   - “6 exercises · 18 sets” (16 px w700).
   - “About 42 min including rest”, calculated as `(totalSets × 45 s + Σ rest × sets) / 60`, rounded; or “Add exercises to shape this session.” when zero sets.
2. **Empty routine** — “This routine is empty” / “Add a few exercises. Each one gets its own sets, rep range and rest timer.” + “Add exercise”.
3. **Exercise list** — reorderable; long-press drag anywhere on a card. Each card:
   - 34 px circular index badge.
   - Name 15 px w700.
   - “Superset” pill with link icon when grouped.
   - Subtitle “3 × 8–12 · rest 2 min · Barbell”.
   - Trailing `dotsThreeVertical` menu, tooltip “Exercise options”:
     - “Sets & reps”
     - “Move up” / “Move down” (disabled at ends)
     - “Superset with next” / “Remove superset”
     - “Remove from routine”
   - Tapping the card opens “Sets & reps”.
4. **Footer** — “Tap an exercise to change its sets, rep range or rest. Use the menu to reorder or remove it.”

**Interactions**

- Reorder or move up/down → selection haptic; failure “Could not reorder exercise: …”.
- Superset: groups this exercise and the next under the first exercise's id; “Remove superset” clears the group on all members. Light haptic on success; failure “Could not update exercise: …”. No superset name or editor.
- Remove: confirmation “Remove exercise?” / “<name> will be removed from this routine. Logged history stays intact.” / Remove (destructive). Failure “Could not remove exercise: …”.
- Rename: dialog “Rename routine” with autofocused name field (hint “Routine name”) and “Folder (optional)” field; Cancel / Save. Empty name is ignored; blank folder clears it. Failure “Could not rename routine: …”.
- Delete: “Delete routine?” / ““<name>” will be removed. Workout history and exercise progression are kept.” / Delete. Pops the editor. Failure “Could not delete routine: …”.

**“Sets & reps” sheet**

- Draggable sheet with 20 px side padding and keyboard-aware bottom padding.
- “Sets & reps” 18 px w800; exercise name muted underneath.
- Fields:
  - “Sets” (helper “Working sets”) and “Rest (sec)” (helper “0 = no timer”).
  - “Rep min” and “Rep max”.
- Helper: “Equal min and max means fixed reps. Top of the range triggers more load; at equipment max, reps keep climbing.”
- Rest chips: 1 min, 1:30, 2 min, 2:30, 3 min; tapping fills the rest field.
- Switch: “Warm-up sets” / “Auto-generate a ramp before this exercise”.
- Inline validation:
  - “Sets must be between 1 and 20.”
  - “Rep minimum must be between 1 and 100.”
  - “Rep maximum must be at least the minimum.”
  - “Rest must be between 0 and 900 seconds.”
- Full-width “Save” button. Saves sets, rep range, rest and auto-warmups, preserving superset membership; medium haptic. Failure “Could not update exercise: …”.

**Add-exercise sheet**

- 88%-height modal; title “Add exercise”; search field “Search exercises” (matches name or muscle group).
- Existing routine exercises are excluded.
- Rows: equipment icon, name 15 px w700, “Barbell · 3 × 8–12 · rest 2 min”, plus icon.
- Empty states:
  - All exercises already added: “All exercises added” / “Every exercise is already in this routine. Create a new exercise to add more.”
  - No search match: “No matching exercises” / “Try another search, or create a new exercise.”
  - Both offer “Create exercise”.
- Bottom: “Create new exercise” → exercise editor; if it returns an id, the picker immediately returns it and the routine adds it.
- Loading spinner / error with retry.

### 4.7 Exercise library

**Purpose:** the catalogue of all exercises, including archived ones, with search/filter and per-exercise actions.

**Entry:** Routines app-bar action; Settings → Gym → Exercise library. **Exit:** exercise editor.

**App bar**

- “Exercises”.
- Archive toggle: tooltip “Show archived” / “Hide archived”, regular/fill archive icon.
- Plus icon, tooltip “New exercise”.

**Fixed header**

- Search field “Search exercises” (name or muscle group), no clear button.
- Horizontally scrolling equipment chips with faded edges: All, Barbell, Dumbbell, Bodyweight, Machine, Cable. Selected chip `primaryContainer`; tapping the selected chip again returns to All; selection scrolls into view.

**List**

- Loading spinner; error with retry.
- Archived items hidden unless toggled.
- Empty:
  - No filters: “No exercises” / “Add exercises once, then reuse them in any routine. Overload tracks progression per exercise.” + “Create exercise”.
  - Filter/search with no match: “No matching exercises” / “Try a different search term.”
- Data: pull-to-refresh (medium haptic), separated list, 7 px gaps, keyboard dismiss on drag.
- **Exercise card**:
  - 42 px rounded tile tinted by muscle group; archived uses a neutral tile and muted icon.
  - Name 15 px w700, ellipsized; “Archived” neutral pill when archived.
  - Subtitle “Barbell · 3 × 8–12 · rest 2 min”.
  - If a starting weight exists: “Starting 20 kg plates” / “Starting 10 kg per hand” / “Starting 40 kg stack” / “Starting Bodyweight + 5 kg” / “Starting Empty bar”.
  - Trailing menu, tooltip “Exercise options”: “Edit exercise”, “Archive”/“Restore”, “Reset progression”.
- **Actions**
  - Archive: “<name> archived. Existing routines are unchanged.”; restore: “<name> restored.” Failure “Could not update exercise: …”.
  - Reset progression: confirmation “Reset progression?” / “<name> will start over from its starting weight on the next workout. Logged history and personal records are kept.” / Reset. Snackbar “<name> progression reset.” Failure “Could not reset progression: …”.

### 4.8 Exercise editor

**Purpose:** create or edit one exercise, its equipment, progression profile, default prescription, starting weight and notes.

**Entry:** library plus; library row; picker “Create new exercise”. **Exit:** save or back.

**App bar**

- “New exercise” or “Edit exercise”.
- Editing: overflow menu, tooltip “Exercise options”: Archive/Restore, Reset progression. Opening it unfocuses.

**Bottom bar**

- Safe-area bottom bar with full-width “Create exercise” / “Save changes” (check icon; spinner and disabled while saving).
- Saving trims notes, defaults the muscle group to “Full body”, snaps the starting weight to the equipment ladder (or null), fires a success haptic and pops with the exercise id.

**Layout**

1. **Movement preview** — shown when editing or once a name exists. `ExerciseAnimation.preview` at 190 px, live-updating with name, equipment and muscle group.
2. **Basics card**
   - “Exercise name” (hint “e.g. Barbell row”, word capitalization).
   - “Equipment” dropdown: Barbell, Dumbbell, Machine, Cable, Bodyweight, each with icon. Changing it clears starting weight and errors.
   - “Muscle group” (hint “Full body”).
   - “Exercise type” dropdown:
     - Auto-detect from name
     - Compound
     - Isolation
     - Machine
     - Unilateral
     - Standard
   - Helper: “How Overload tunes progression for this exercise. Auto-detect guesses from the name; pin a type if the guess is wrong.”
   - “Metric” segmented control: “Load × Reps” | “Duration” | “Distance”.
3. **Default prescription card**
   - Sets and Rest (sec); Rep min and Rep max.
   - Helper: “These defaults pre-fill new routines. Equal min and max means fixed reps. Top of the range adds load; at equipment max, reps keep climbing.”
   - Defaults: 3 sets, 8–12 reps, rest from settings (fallback 120 s).
4. **Starting weight card**
   - Numeric decimal field; label depends on equipment: “Plates (kg)”, “Per hand (kg)”, “Stack (kg)”, “Added (kg)”.
   - Hint “0” for bodyweight, otherwise “e.g. 20”. Clear `x` when non-empty.
   - Equipment-specific hint:
     - Barbell: “Optional. Plates only — bar weight is ignored. Leave blank to enter it during your first workout.”
     - Dumbbell: optional, per hand.
     - Machine/cable: optional stack load.
     - Bodyweight: optional added weight; blank or 0 = pure bodyweight.
   - Validation/feedback:
     - Unparseable: “Enter a number of kilograms, or leave the field blank.”
     - Bodyweight: “Pure bodyweight — progression will add reps.” or “Bodyweight + X kg added.”
     - Exact ladder load: “Loadable with your equipment. This is the only weight you set by hand — Overload takes over from the next workout.”
     - Snapped: “Will save as X kg plates/per hand/stack/added — the nearest achievable load. Your equipment decides the jumps.”
     - Unachievable: “No loadable weight matches — leave blank and Overload will prompt during your first workout.”; for dumbbells below the lightest pair, “Below your lightest pair (X kg). Leave blank, or enter at least that much.”
5. **Notes card** — multiline 3–5 lines, hint “Setup cues, seat height, grip… (optional)”, sentence capitalization.
6. **Error banner** — `errorContainer`, warning icon, inline message.
7. **Footer** — “Overload never asks for a target again. Starting weight is a one-time input — after that the progression engine chooses the load and reps.”

**Validation messages**

- “Give the exercise a name.”
- “Sets must be between 1 and 20.”
- “Rep minimum must be between 1 and 100.”
- “Rep maximum must be at least the minimum.”
- “Rest must be between 0 and 900 seconds.”
- “Starting weight must be a number of kilograms, or blank.”
- “Dumbbell starting weight must be above 0 kg per hand, or blank.”

**Archive / reset from the editor**

- Archive confirmation: “Archive exercise?” / “<name> disappears from the exercise picker. Routines and logged history are unchanged.” / Archive. Restore has no confirmation. Pops with the exercise id.
- Reset confirmation: “Reset progression?” / “<name> will start over from its starting weight. Logged history and personal records are kept.” / Reset.

### 4.9 Active workout

**Purpose:** the in-gym logging surface. It shows one exercise and one set at a time, explains the target, captures actual performance, runs rest, and finishes or reviews the session.

**Entry:** Today start/resume; Routines play; program day play; mini resume bar. **Exit:** finish, discard, or leave (back to the shell with the session still open).

**Shell**

- Full-screen `Scaffold`, two-line app bar, mode-swapped body, sticky bottom action bar.
- `PopScope` intercepts system back until “Leave workout?” is confirmed.
- Wakelock is enabled on entry and disabled on dispose.

**App bar — leading icon by mode**

| Mode | Leading | Tooltip | Action |
|---|---|---|---|
| Logging | `X` | “Leave workout” | Opens leave dialog. |
| Rest | `caretDown` | “Back to set” | Skips rest and returns to the set. |
| Review | `arrowLeft` | “Back to summary” | Leaves review and returns to the completion summary. |

**App bar — title and subtitle**

| Mode | Title | Subtitle |
|---|---|---|
| Logging | Exercise name | “Set 3 of 4 · <routine>” |
| Rest | “Resting” | “<exercise> · set 3 logged” |
| All done / summary | Routine name | “All 12 sets logged” |
| Review | “Review set” | “<exercise> · set 3” (or “Logged set”) |
| Fallback | Routine name | “Workout” |

A compact `BlockPill` sits under the subtitle when a block exists: `W2/6 · RIR 2`, `DELOAD`, or `PAUSED`.

**App bar — overflow menu** (`dotsThreeVertical`, tooltip “Workout options”)

- “Workout overview” — opens the overview sheet.
- “Edit today's target” — disabled while resting, with no selected set, after the set is completed, or when all sets are done outside review.
- “Replace exercise” — enabled only when the current exercise has no completed working set.
- “Finish workout” — opens the finish confirmation.
- “Discard workout” — opens the discard confirmation.

**Bottom action bar**

- Hidden while loading/error.
- Surface fill, padding 16/10/16/12, safe-area bottom plus `max(gesture inset, 32)`.
- Full-width 52 px primary button, radius 14, 15 px w800 label.
- Actions by mode:
  - No starting weight: “Set starting weight” (sliders icon) → starting-weight sheet.
  - Editing a logged set: “Save set changes” (floppy icon).
  - Normal, rest > 0: “Log set · rest 2 min” (check icon).
  - Normal, rest = 0: “Log set”.
  - All sets done: “Finish workout” / “Finishing…” with spinner.
  - Rest: “Start set 3 now”, “Start <exercise>”, “View workout summary”, or “Continue workout” (play icon), depending on whether more sets remain.
- Hints below the button:
  - Starting weight: “Enter it once — Overload remembers it.”
  - Editing: “Changes update the saved set. Rest does not restart.”
  - Changed target: “Logging 40 kg × 8 @2 RIR · prescribed 40 kg × 8 @2 RIR”.
  - Completion: “12 sets logged · targets update on finish”.
  - Rest complete: “Rest complete — start when ready.”

#### 4.9.1 Logging body, top to bottom

1. **Exercise strip** — only when the workout has more than one exercise.
   - 52 px horizontal list of 122 px cards with faded edges.
   - Current card: `primaryContainer` fill plus 1.5 px primary border; others: muscle-group tint plus `outlineVariant`.
   - Each card: equipment icon, “3/4” done/total, green check dot when complete, ellipsized name, optional superset link pill.
   - The selected card auto-centres over 200 ms.
   - Tapping selects that exercise's first incomplete working set (or last working set).
2. **Progress row** — timer icon, elapsed `mm:ss` / `h:mm:ss`, right-aligned “8/12 sets”, 4 px rounded progress bar.
3. **Deload banner** — when the block is in a deload week: “Planned deload — same load, rep min, RIR 4, no progression this week.”
4. **Review banner** — in review mode: eye icon; “Reviewing a logged set from this workout.” when all sets are done, otherwise “Reviewing a logged set. Tap any set to log or edit.”; “Back” action.
5. **Adjustment banner** — when a live in-session adjustment belongs to the current set: tertiary container, “!” circle, generated headline/detail, caret. Opens the adjustment sheet.
6. **Target hero** — bordered card.
   - “TODAY'S TARGET” in green uppercase micro-type; right tag “AUTO” or amber “Check target”.
   - Large “40 kg × 8” plus a RIR badge; optional PR trophy pill.
   - First-time state: “Set starting weight” and “Enter it once. Overload remembers it and builds every later target from it.”
   - Previous line with clock icon, e.g. “Last time 40 kg × 8, 8, 8 @RIR 2”, plus a delta pill (“+2 rep”, “−1 rep”, “same reps”).
   - Optional “MAX LOAD · PROGRESSING REPS” pill and plate cue, e.g. “10 + 5 per side”.
   - Footer buttons: sparkle “Why this target?” and “Edit target”.
7. **Exercise animation** — 150 px card with a code-drawn thick-stick figure and a one-line coaching cue.
8. **Set table**
   - Header: SET / TARGET / YOU / RIR.
   - One row per working set. Circle number or green check; target “40 × 8 @2”; subline “last 40 × 8” or “—”; “YOU” “40 × 8”; RIR dot.
   - Current row: primaryContainer at 40% plus a 3 px primary left bar; minimum row height 44.
   - Tapping a row selects that set; completed sets open review.
9. **Effort card**
   - “EFFORT” and “How many were left?”
   - Seven RIR cells 0–6 with semantic colours; selected has a border/tint; the prescribed RIR carries a small primary dot.
   - Live note: “2 reps in reserve, right on target.”
   - Variants: “…, harder than target. The next set may trim a rep.” / “…, easier than target. The next set may add a rep.”
10. **Set-type chips** — Normal, Warm-up, Failure, Drop; 44 px pill chips; selected `primaryContainer`.
11. **“WHAT YOU DID” stepper card** with a right-side “TARGET 8–12”.
    - Weight pod: label “Weight”; caption by equipment (“Plates (kg)”, “Per hand (kg)”, “Stack (kg)”, “Added (kg)”); large value; unit “kg”, “kg/hand”, “kg added”; step caption e.g. “±2.5 kg”.
    - Reps pod: “Reps” (or “Seconds” / “Meters”); caption “target 8–12”; range 1–50.
    - Buttons 48×48, radius 12; tooltips “Decrease Weight”, “Increase Weight”, etc.
    - Unilateral exercises replace the weight pod with Left / Right rows; each `−`/`+` requests 2.5 kg, then snaps to the owned ladder.
12. **Plate breakdown**
    - Barbell: sleeve drawing, “Per side”, coloured plate chips.
    - Dumbbell: “Pair: 2 × 20 kg”; warning “Not one of your dumbbell pairs.” with nearest lower/next.
    - Barbell empty: “Empty bar — no plates”; unloadable: “Not loadable with your plates.”
    - Machine/cable: “30 kg stack”.
    - Bodyweight: “Bodyweight” / “Bodyweight + 5 kg”.
13. **Target-diff note** — when inputs differ from the prescription: pencil icon, “Logging … · prescribed …”.
14. **Exercise notes** — read-only notes card; there is no per-set notes field.

#### 4.9.2 Rest mode

- Optional adjustment banner at the top.
- Rest card:
  - “SET 2 OF 4 COMPLETE”.
  - Headline: “Breathe. Set 3 is ready.” / “Breathe. <exercise> is next.” / “That was the last set.”
  - Subtitle: “Rest complete — start when you are ready.” or “Rest is optional. Start early if you feel ready.”
  - 44 px progress ring, 34 px tabular countdown, “REST” or “REST COMPLETE”, set dots.
  - Buttons “− 15 sec”, “+ 30 sec”, “Skip rest”. After the timer ends, the add/subtract buttons disable but “Skip rest” remains.
- Up-next card: “UP NEXT · SET 3” or “UP NEXT · <NAME>”, “Auto target”, summary, footer “<exercise> · 2 min rest”.
- Logged-set card: “Set 2: 40 kg × 8 @2 RIR”.
- Footnote: “The timer keeps running if the app sleeps.”
- Behaviour: rest starts automatically after logging, using the exercise's rest seconds; if rest is 0 it advances immediately. It never auto-advances at zero. A heavy haptic fires on completion.
- If notifications are enabled and permission is granted, a high-importance notification is scheduled: “Rest complete” / “Time for your next set of <exercise>.” with actions “Next set” and “+30s”.
- The app-bar caret skips rest.

#### 4.9.3 Completion / summary

When all working sets are done, the body becomes the completion view:

- 76 px ink-coloured tile with a check.
- “Workout complete” and the routine name.
- Three `StatTile`s: **Sets** “12/12”, **Volume** “1,234 kg”, **Time** “42 min” / “1h 05m”.
- Optional **“New PRs”** card with primary border, trophy and exercise names.
- **“Volume by muscle group”** card: top six groups, bars relative to the largest.
- Info card: “Next targets are written from the sets you just logged. Finish the workout to save them.”
- Outlined “Review every set” button → opens the workout overview.
- Bottom bar finishes the workout. There is no auto-finish.

#### 4.9.4 Review mode

- Reuses the logging body with the review banner.
- A completed set's bottom action becomes “Save set changes”.
- Saving shows “Set updated.” and advances to the first incomplete set, or exits review if all sets are done.
- Original targets remain the grading benchmark; edits show “Logged …” in the overview.

#### 4.9.5 Sheets and dialogs

**Workout overview**

- Max 90% height, draggable.
- Title “Workout overview”; subtitle “<routine> · 12:34 · 3 / 12 sets”; progress row.
- Per-exercise cards, radius 22:
  - Equipment tile, name, superset pill, “3/4 sets · 8–12 reps”.
  - “Max load” pill when applicable.
  - Replace icon only when zero sets are done.
  - Warm-up timer icon only when the exercise has no warm-up sets.
  - Notes.
  - Divider, then working-set rows: target, “Logged …” when different, check / “NEXT” pill / caret.
- Tapping a set row closes the sheet, stops rest without advancing, and selects that set (review if all sets are done).
- Footer “Finish workout”.

**Replace exercise**

- 85% height, search autofocus, “Search exercises”.
- Copy: “Smart picks match the muscle and movement with your kit. Sets and rest stay the same; load and reps come from the new exercise.”
- “Suggested” rows with reason chips; the first is tagged “Recommended”; optional “Next: …”.
- “All exercises” below.
- No match: “No exercises match your search.”

**Starting weight**

- “Set a starting weight”; exercise name.
- “Enter it once. Overload remembers it and builds every later target from the load you actually use.”
- Large numeric field; label e.g. “PLATES ONLY”; suffix “kg”.
- Snap note: “Will save as … — the closest load you own. Overload never rounds a starting weight up.”
- “COMMON LOADS” chips: barbell 20/24/30/34/40/44/49 where available; dumbbell sizes; otherwise 0/2.5/5/10.
- Equipment note.
- “Use this starting weight”.

**Target editor**

- “Edit today's target”; Weight and Reps stepper rows.
- “REPS IN RESERVE” and “target effort”; compact RIR selector.
- Note: “The new weight fills the remaining sets of this exercise. Reps and RIR apply to this set only.”
- “Save target”.
- Weight propagates to uncompleted sibling sets; reps/RIR apply only to this set. Completed sets are refused: “Logged sets keep their original target. Edit what you did instead.”

**Adjustment sheet**

- “!” badge; generated headline (“Set 3 trimmed to 7 reps”, “Set 3 raised to 9 reps”); exercise/set subtitle.
- Detail box; PLANNED → SET 3 NOW target boxes.
- “WHY THIS, NOT LESS WEIGHT?” with three reasons:
  - “The load is still productive.”
  - “Fatigue is local, not global.”
  - “This is a one-set change.”
- Note: “Need the original? Keep it and log what actually happens. The engine learns either way.”
- Buttons “Use 40 × 7 for set 3” and “Keep the original 40 × 8”.
- Accept writes the adjusted reps to the next set target; keep restores the original and shows “Keeping the original target.”

**Why this target?**

- Max 86%; sparkle tile; exercise name / “Set 3 · 40 kg × 8 @2 RIR”; headline; summary.
- “NEEDS ATTENTION” warning cards with fix chips.
- “THE MATH” benchmark box.
- “WHAT DECIDED IT” reason rows.
- Equipment note.
- “Got it”.
- Tones: blue info, amber caution, red equipment, green positive.

**Dialogs**

- **Finish workout?**
  - All done: “All 12 sets are logged. Overload will update your targets for the next session.”
  - Partial: “You logged 8 of 12 sets. Exercises without all sets completed keep their current targets. Finish anyway?”
  - Cancel / Finish or Finish anyway.
- **Discard workout?**
  - “Every set logged in this workout will be deleted and your targets will stay the same.”
  - Keep / Discard.
- **Leave workout?**
  - “Your logged sets are saved. Overload keeps the workout open on the Today screen so you can resume it later.”
  - Stay / Leave.

#### 4.9.6 States and data behaviour

- **First-time weight**: hero prompt; bottom action opens the sheet. The saved weight fills uncompleted sets without targets and becomes the exercise's starting weight.
- **Normal / completed / review**: each set stores target and actual weight/reps/RIR. Original targets remain the grading benchmark.
- **Warm-up sets**: added from the overview as an auto-generated ramp. Excluded from working-set counts, focus navigation, the main set table, volume and completion totals; shown as “W” rows in the overview and session detail.
- **Set types**: normal, warmup, failure, drop; persisted and reloaded.
- **PR**: a live hero PR pill when the current RIR-adjusted e1RM beats the stored best; session PR list on completion.
- **Deload**: banner plus `DELOAD` block pill.
- **Auto-adjustment**: only offered when the next same-exercise set's reps would change. Banner appears in set and rest modes; the sheet explains why reps rather than load.
- **Supersets**: link pill; logging advances to the partner's next incomplete set; no superset editor inside the workout.
- **Unilateral**: profile-driven; Left/Right loads are saved separately and the mean is saved as the actual weight.
- **Exercise switching**: selects the first incomplete set, else the last working set.
- **Volume**: completed working sets only, `weight × reps`; muscle volume grouped by `muscleGroup`, top six.
- **Loading/error**: spinner; “Something went wrong” + “Try again”; “Workout not found” / “This workout is no longer available.”; “No sets in this workout” / “This workout does not contain any working sets.”
- **Persistence errors** use warning-haptic snackbars: “Could not save this set: …”, “Could not log this set: …”, “Some sets could not be saved. Workout was not finished.”
- **Stepper autosave**: edits save after a 400 ms debounce.

### 4.10 Progress

**Purpose:** per-exercise forward view: next target, trend chart, records, best-by-reps and recent sessions.

**Entry:** tab 2; also pushed full-screen from a session detail with a preselected exercise. **Exit:** session detail, why sheet.

**Shell**

- App bar “Progress”.
- A 52 px bottom strip under the app bar holds a `SegmentedButton` “Progress” | “History”, no selected icon. Selection fires a tap haptic and swaps the body. There is no separate History tab.
- When History is selected, the body is `HistoryBody` under the same app bar.

**States**

- Loading: skeleton blocks (76 px card, 220 px card, two 76 px tiles) on the page background; no shimmer.
- Error: shared `ErrorState` retrying tracked exercises.
- No tracked exercises: full-bleed ghost trend curve behind “No progress yet” / “Finish a workout and this tab will chart your estimated 1RM, top weight, volume and reps over time.”

**Populated layout**

- Pull-to-refresh (medium haptic) invalidates tracked exercises, active block, exercise history/progress, effective target, records, best sets, and awaits history.
- Always-scrollable list, side padding 16, top 6, bottom max(system, 28).

1. **Exercise selector**
   - Bordered card with a 48 px green chart tile and a borderless dropdown labelled “Exercise”.
   - Items are exercise names; changing selection resets the metric to its default (1RM, or total reps for bodyweight).
2. **Next-target card**
   - Header: green “Next target” pill with lightning; right “Why” text button with sparkle.
   - Conditional pills: “MAX LOAD · PROGRESSING REPS” (green trend) when the normalized load is the top of the equipment ladder; amber “Check target” when the stored explanation has warnings.
   - Weight headline 28 px w800, plus “N sets” on the right.
   - Weight copy by equipment:
     - Barbell: “Starting weight” / “Empty bar” / “40 kg”.
     - Dumbbell: “Starting weight” / “Bodyweight” / “20 kg per hand”.
     - Machine/cable: “Starting weight” / “40 kg”.
     - Bodyweight: “Bodyweight” / “Bodyweight + 5 kg”.
   - If no reps yet: “Progression starts after the first completed session.”
   - Otherwise a per-set list: SET 1, “8 reps”, RIR label + coloured dot. Missing RIR falls back to 3.
   - If the last session missed targets: amber note “Last session fell short. Repeat this target — one more under-target session triggers a deload.”
   - **Why** opens the shared explanation sheet, title = exercise, subtitle “Next target”. It decodes the stored explanation and prepends block context: week/RIR/deload countdown, planned deload reason, and an “RIR 0 target” warning. Fallback reasons cover rep range, effort and equipment maximum; fallback summary explains the first-session behaviour or that the target came from logged sets.
3. **Block line** — if a block exists: `BlockPill` left; right muted “Planned deload this week” or “Deload in N weeks”.
4. **History block** — loading skeleton / error card with retry / empty card (“No completed sessions” / “Complete this exercise in a workout to start the trend line.”) / data below.

**Trend card**

- Last 12 sessions maximum.
- Metric model:
  - Estimated 1RM — pill “1RM”, unit kg, trend icon.
  - Top weight — pill “Weight”, kg, barbell icon.
  - Volume — pill “Volume”, kg, bar icon.
  - Total reps — pill “Reps”, reps, repeat icon.
- Default metric: total reps for bodyweight, otherwise estimated 1RM.
- Header: metric icon + full label; dated label when a point is touched; “N sessions”.
- Large current value; delta pill versus the previous non-zero point (green for positive/zero, neutral for negative).
- Metric pills sit in a full-width `surfaceContainer` track with faded horizontal edges:
  - 44 px min height, radius 9, animated 160 ms.
  - Selected = near-black in light / near-white in dark (`secondary`), with contrast content.
  - Unselected transparent/muted; icon 14 + short label 11 px w700.
  - Tapping fires a tap haptic, changes metric, then centres the pill over 200 ms.
- Single-session state: no chart; “First session logged” / “Log one more session to start the trend line.”
- Chart (≥2 points): 200 px `LineChart`.
  - Curved primary line, width 2.5, round caps; area gradient primary 20% → 0%.
  - Dots radius 3.5 with surface stroke.
  - Dashed horizontal grid in `outlineVariant` at 60%; no border or vertical grid.
  - Y axis at right, four levels; X axis dates at first, last and every `ceil(n/4)`.
  - Touch: vertical dashed guide + highlighted dot + tooltip with date and value; the header also switches to the touched point's date/value/delta. No haptic.
  - Footnote: “Total working reps per session” for reps; otherwise “All values in kg”.

**Records card** — 2×2 stat tiles:

| Tile | Definition |
|---|---|
| Heaviest / Most added | Heaviest completed working weight; for bodyweight, “Most added” or “Bodyweight” when ≤0. |
| Best 1RM | Best estimated 1RM. |
| Most reps | Highest rep count in one set. |
| Best volume | Highest session volume, compact kg. |

Before records load, values show “—”.

**Best by reps card** — only when data exists. Rows such as “8RM — 40 kg — ~52 kg” (rep count, best weight, estimated 1RM).

**Recent sessions card**

- Up to six newest sessions; title “Recent sessions”, caption “Tap a session to see every set.”
- Row: 36 px day-number tile, date “Tue, 15 Dec”, “18 sets · 142 reps · 4,120 kg”, trailing “80 kg” over “× 8”, caret.
- Opens session detail.

### 4.11 History

**Purpose:** reverse view of completed training, bodyweight and photos. It is a segment inside Progress, not a tab.

**States**

- Loading: centred spinner (no skeleton).
- Error: shared error state retrying history.
- Empty: “No completed workouts yet” / “Finish a workout from the Today screen and it will show up here with all of its sets.”
- Data: pull-to-refresh (medium haptic) resets paging and invalidates history.

**Layout**

- A List/Calendar segmented control at the top (40 px, no selected icon, tap haptic).
- **Summary card**:
  - 46 px primary chart tile.
  - “RECENT TRAINING” green micro-label.
  - “N workouts” 20 px w800.
  - “N completed sets · 4,120 kg volume”.
  - Totals include every loaded page.
- **Body card**:
  - Header “Body” and latest weight (“78.4 kg” or “—”); “No entries yet” or “last logged 3d ago”.
  - **Strength score**: uses the first alphabetical barbell exercises matching “squat” (excluding “split”), “bench”, and “deadlift” (excluding “romanian”/“stiff”). Score = sum of each lift's best e1RM / latest bodyweight. Shown when a weight and at least one lift exist.
    - Line 1: “Strength score 4.2× · Intermediate” (bands: <2 Beginner, <3 Novice, <4 Intermediate, <5 Advanced, else Elite).
    - Line 2: “Squat 1.4× · Bench 1.1× · Deadlift 1.8×”.
    - No weight: “Log bodyweight to see your strength score”.
  - **Weekly average bodyweight** (≥2 Monday-start weeks): 110 px sparkline, no axes except month labels; header shows signed change.
  - **Strength score trend** (≥2 points): 90 px sparkline, no axes; caption “3.8× → 4.2×”. Only bodyweight entries with weight >0 and at least one lift best on/before that date.
  - Buttons: “Log weight” (tonal) and “Add photo” (outlined).
  - **Photos strip**: “No progress photos yet.” when empty; 72×72 thumbnails, newest first, faded horizontal scroll; tap opens viewer; “Compare photos” appears with ≥2 photos.
- **Weekly volume by muscle** card (hidden if no sets this week):
  - Title “Weekly volume by muscle”; subtitle “Sets this week vs guide landmarks (MEV–MRV).”
  - Last seven days, completed non-warm-up sets, grouped by trimmed muscle group, sorted by sets, top eight.
  - Row: name + “N sets”; 8 px bar track; fill to `sets / MRV`; fill grey below MEV, green at/above; MEV and MRV ticks. Landmarks: Quads 8/20, Hamstrings 6/20, Glutes 8/20, Calves 8/16, Chest 10/22, Back 10/22, Shoulders 8/20, Rear Delts 8/20, Biceps 8/20, Triceps 6/18, Traps 8/20, Core 8/16; fallback 8/20.
- **List view**:
  - Grouped by month (“December 2026”), in arrival order.
  - Session tile: date badge (month abbreviation + day), routine name or “Workout”, “18 of 18 sets · 4,120 kg · 52 min”, caret. Opens session detail.
  - “Load older workouts” outlined button when more pages exist; fetches 60 more before the oldest date; spinner + “Loading…”; failure “Could not load older workouts: …”.
  - Footnote “History is stored only on this phone. Nothing is uploaded.”
- **Calendar view** (replaces the month list; summary/body/landmarks stay above):
  - Month header with previous/next arrows; next disabled in the current month.
  - Monday-first grid; weekday header M T W T F S S.
  - Workout day: filled green circle with white day number, tappable to session detail.
  - Today without a workout: 1.5 px outline ring.
  - Other days plain; only workout days are tappable; multiple sessions on one day use the first indexed session.
  - No monthly summary, legend or empty-month copy.

**Dialogs**

- **Log weight**:
  - Title “Log weight”; autofocused decimal field with hint “kg”, prefilled with the latest weight; commas accepted.
  - Valid range >20 and <500; otherwise “Enter a weight between 20 and 500 kg.” and the dialog stays.
  - Save stores an entry now, success haptic, refreshes; failure “Could not save weight: …”.
  - Cancel / Save.
- **Add photo**:
  - Opens the gallery picker; the selected photo is copied into app storage with the current date and latest weight attached.
  - Failure “Could not add photo: …”; cancel does nothing.
- **Photo viewer**:
  - Image capped at 60% screen height; caption date or “date · weight kg”.
  - Cancel / red “Delete” (no additional confirmation); failure “Could not delete photo: …”.
- **Compare photos**:
  - Two 200 px side-by-side images with captions.
  - “Tap thumbnails to choose the pair.”
  - 56 px thumbnail strip with faded edges; selected left/right have a 2 px primary border.
  - Initial pair: oldest left, newest right. Tapping a new thumbnail alternates which side it replaces; tap haptic.
  - Done.

### 4.12 Session detail

**Purpose:** read-only summary of one completed (or in-progress) workout.

**Entry:** Today last workout; Progress recent session; History tile or calendar day. **Exit:** exercise Progress, why sheet.

**States**

- Loading spinner; error with retry; not found “Workout not found” / “This workout is no longer available.”
- App bar title = routine name or “Workout”.
- Date = completed time, else start; duration = completed − started; null duration shows “in progress”.

**Header card**

- `primaryContainer`, radius 22, padding 18.
- 46 px primary tile with check (finished) or timer (unfinished).
- Weekday date “Tuesday, 15 December” 14 px w800.
- “18:42 · 52 min” or “18:42 · in progress”.
- “In progress” pill when unfinished.
- Compact block pill if attached.
- Two stat tiles: “Sets” completed/total, “Volume” formatted kg.

**Exercise cards**

- Section header “Exercises”; 10 px gaps; empty “No exercises were recorded in this workout.”
- Card header:
  - 36 px equipment tile.
  - Exercise name 14 px w800; subline “3/3 sets · 3 × 8–12”.
  - Optional “Max load — progressing reps” pill.
  - Sparkle “Why this target?” and chart “View progress” icon buttons. “View progress” pushes a full-screen Progress screen preselected to that exercise.
- Why sheet: stored explanation or fallback headline (load summary), summary “This was the target Overload prescribed for this exercise. The next target is calculated from what you actually logged.”, reasons for rep range/effort/equipment maximum, equipment note. Subtitle “Target used in this workout”.
- Divider, then set rows (min 44 px):
  - Index: “W” or set number.
  - Load by equipment: “—”, “Empty bar”, “40 kg plates”, “20 kg / hand”, “40 kg”, “Bodyweight”, “+5 kg”.
  - Reps: “8 reps” / “30s” / “20m”.
  - Effort: RIR dot + “RIR 2”; optional “Failure” or “Drop”.
  - Warm-up pill, or completed check / empty circle.
  - Completed values are ink w700; uncompleted are muted w600.

**Not present here:** PR badges, per-exercise notes, per-set notes, per-side plate breakdown, RPE, tempo, rest times.

### 4.13 Settings

**Purpose:** app-wide preferences, integrations and gym setup.

**Layout:** `ListView` with side padding 16, top 6, bottom 28; section headers.

1. **Appearance**
   - Card: “Theme”; “Follow the phone, or keep Overload light or dark.”
   - Segmented System (half-circle), Light (sun), Dark (moon). Selection saves immediately.
2. **Workout defaults**
   - “Default rest”; “Used as the starting rest for new exercises and routines.”
   - Segmented 1 min / 1:30 / 2 min / 2:30 / 3 min, plus the current custom value if different.
   - Divider.
   - “Rest notifications” switch with bell icon; “Notify you when the rest timer finishes, even when the phone is locked.”
   - Enabling requests Android permission; denial snackbar: “Android is blocking notifications. Allow them in system settings to hear the rest timer.”
3. **Health Connect**
   - “Sync to Health Connect” switch, chart icon; “Write bodyweight and finished workouts to Health Connect on this phone. Nothing is uploaded.”
   - “Sync now” row with reset icon; subtitle “Not synced yet” or “Last synced Tue, 15 Dec 2026”; spinner while busy; disabled when sync is off.
   - Enabling checks availability:
     - Unavailable/unsupported: “Health Connect is not available on this device.”
     - Needs install: “Update Health Connect from the Play Store to enable sync.” then opens the store.
     - Permission denied: “Permission denied. Allow Health Connect access to turn this on.”
     - Success: saves the preference and syncs immediately.
   - Sync success: “Synced N weigh-ins and M workouts.”; failure “Sync failed: …”.
4. **Training block**
   - Card “Current block” with spinner when busy.
   - Loading “Loading the current block…”; error “Could not load the training block.” + “Retry”; no block “No active block yet.”
   - `BlockPill` + status badge “Active” (green), “Deload” (amber) or “Paused” (neutral).
   - Description:
     - Paused: “Week 3 of 6 is paused. Resume to keep the remaining days.”
     - Otherwise: “6-week block · target RIR 2 · 3 weeks to deload.”
   - Buttons: “Pause”/“Resume” and “Start new block”.
   - Start new block confirmation: “Start a new block?” / “This ends the current block today. Your exercise weights and reps are kept, and the new block starts at week 1.” / Start new block.
   - Snackbars: “Training block paused.”, “Training block resumed.”, “New block started at week 1.”; failure “Could not update the training block: …”.
5. **Gym**
   - Card rows:
     - “Equipment” — “Barbell up to 49 kg of plates · 6 pairs · 6 dumbbell sizes” → equipment screen.
     - “Exercise library” — “Edit exercises, starting weights and archived items”.
     - “Plate calculator” — “Find the plates for any loadable weight”.
6. **About**
   - 46 px green lightning tile; “Overload”; “Version 1.1.0 (2) · kg only”.
   - “Everything stays on this phone. No account, no cloud and no manual target entry — your logged sets decide the next load. Barbell weights are plates only; the bar weight is ignored.”
   - “Equipment: flat bench, squat rack and pull-up/dip station.”

### 4.14 Equipment

**Purpose:** tell Overload exactly which plates and dumbbell pairs exist. This drives every load target and plate breakdown.

**Entry:** Settings → Gym → Equipment; plate calculator “Edit plates”. **Exit:** back; changes persist only on Save.

**App bar**

- “Equipment”.
- Overflow menu, tooltip “Equipment options”: “Reset to home gym defaults”.

**Bottom bar**

- Safe-area; full-width “Save equipment” with check icon; spinner and disabled while saving.

**Layout**

1. **Summary banner** — `primaryContainer`, radius 22:
   - “49 kg of plates”.
   - “Barbell max 49 kg · Dumbbell max 20 kg per hand”.
   - 46 px primary barbell tile.
2. **Barbell plates card**
   - Copy: “Total plates you own, both sides. Overload pairs them automatically — one count of 2 gives you one plate per side. Bar weight is ignored.”
   - Rows for 10, 5, 2.5, 2, 1.25, 0.5 kg plus any existing custom sizes:
     - Coloured 12 px dot.
     - “10 kg plate”.
     - Minus / count / plus stepper; 48×48 buttons; range 0–24.
   - Summary: “Loadable barbell maximum — 49 kg”; “Plate combinations — N steps”.
   - Odd-count warning: “Odd counts for 5, 2.5 kg: one plate is left unused because both sides must match.”
3. **Dumbbells**
   - Header with “Add size”.
   - Copy: “Sizes you own, per hand. Each pair is one size; dumbbell exercises use the load in each hand.”
   - Empty: “No dumbbell sizes yet. Add one below.”
   - Rows: 36 px tile, “10 kg per hand”, remove button, tooltip “Remove 10 kg”.
   - “Add dumbbell size” outlined button.
4. **Error banner** for add/save errors.
5. **Footer** — “Changes take effect for the next prescribed workout. Existing targets stay the same until you save a session.”

**Add dumbbell prompt**

- “Add dumbbell size”; hint “Weight in kg per hand”; decimal keyboard; Cancel / Add.
- Valid 0 < value ≤ 200; duplicates rejected at 0.001 tolerance.
- Error copy: “Enter a dumbbell weight between 0 and 200 kg per hand.” or “X kg is already in your dumbbell list.”

**Reset**

- “Reset equipment?” / “Your plate counts and dumbbell sizes will go back to the home gym defaults: 49 kg of plates and 2-20 kg pairs.” / Reset.
- Reset only stages the values; the user still presses Save.

**Defaults**

- Plates: two 10 kg, four 5 kg, two 2.5 kg, two 2 kg = 49 kg.
- Dumbbells: 2, 2.5, 6, 10, 15, 20 kg per hand.

### 4.15 Plate calculator

**Purpose:** turn a total plates weight into per-side plates and nearest loadable alternatives.

**Entry:** Today header; Settings → Gym. **Exit:** equipment editor.

**Layout**

- App bar “Plate calculator”; keyboard dismiss on drag; side padding 16.
- Input card:
  - Autofocused numeric field “Plates weight”, hint “e.g. 40”, suffix “kg”.
  - Error “Enter a number of kilograms.” when unparseable.
  - Clear button when non-empty.
  - Helper: “Total plates on both sides. The bar is not counted and is never shown.”
  - Quick chips: 20 kg, 30 kg, 40 kg, Max 49 kg. Tapping fills the field.
- **Result**:
  - Invalid: “Check the weight” / “Use digits and a decimal point, for example 42.5. Negative numbers are not loadable.”
  - Empty: “Enter a weight” / “Type the total weight of the plates you want on the bar. Overload will show the plates for each side.”
  - Zero: “Empty bar” / “0 kg means no plates. Add plates on both sides for any weight above zero.”
  - Loadable: green-tinted card with “Loadable” pill, “40 kg”, “total plates”, plate sleeve visual, “10 + 5 per side”, “Each side of the bar. The bar itself is ignored.”
  - Not loadable: amber card “No exact combination” / “42 kg is not loadable with your current plates.”; nearest lower/upper rows with “Use” buttons that fill the field.
- **Your barbell** card: “Up to 49 kg of plates. Pairs must match on each side, so some weights cannot be loaded exactly.”; “Edit plates” → equipment.

## 5. End-to-end flows

### 5.1 First launch

1. Startup initializes the local database and seeds exercises, five starter routines (Full Body A/B/C, Session P — Push, Session Q — Delts & Arms) and seven programs (31 program days).
2. Home shell opens on Today. If release notes are unseen, the “What's new” sheet appears once.
3. Today shows the first routine in rotation, or the no-routines card if everything was deleted.
4. The user can start immediately; no onboarding, account or tutorial exists.

### 5.2 Start the next workout

1. Today shows “NEXT WORKOUT”, the routine name, exercise count and targets.
2. Tap “Start workout” → creates a session and pushes the active workout.
3. The active workout opens on the first exercise and first incomplete set, with target, last performance, animation and steppers.
4. A duplicate-start guard blocks starting another session while one is unfinished; Routines shows “A workout is already in progress. Resume it from Today first.”

### 5.3 Start a different routine

- **From Today:** “Change” → choose-workout sheet → pick a personal routine or program day. Today loads that preview; the routine does not start until “Start workout”.
- **From Routines:** tap the play button on a personal routine row or program day.
- **From Program detail:** tap the play button on a day.
- **From the mini resume bar:** opens the already-open workout, not a new one.

### 5.4 Log a set and rest

1. Confirm or edit weight and reps with the steppers; tap an RIR 0–6 cell; optionally choose Normal / Warm-up / Failure / Drop.
2. The plate breakdown updates to the owned equipments' achievable loads.
3. If the values differ from the prescription, a note shows “Logging … · prescribed …”.
4. Tap “Log set · rest 2 min” (or “Log set” when rest is 0).
5. The set is saved, a medium haptic fires, and rest mode opens (or the next set opens immediately if rest = 0).
6. Rest can be extended, shortened or skipped. At zero the timer stops but does not advance; the user starts the next set explicitly.
7. If notifications are enabled, a high-importance notification with “Next set” and “+30s” actions is scheduled.

### 5.5 First-time starting weight

1. If an exercise has never had a load target, the target hero says “Set starting weight” and the bottom action becomes “Set starting weight”.
2. The sheet explains the one-time model and offers common loads.
3. The value is snapped down to the nearest load the user owns; the UI states the saved value before confirmation.
4. Saving fills all uncompleted sets that lack a target and stores the exercise's starting weight.
5. From then on the engine owns the load.

### 5.6 In-session rep adjustment

1. After a set, the engine may decide the next same-exercise set should change reps (not load).
2. A tertiary banner appears in set or rest mode; the sheet shows planned → suggested targets and explains why reps rather than less weight.
3. “Use … for set 3” writes the adjusted reps to the next set and shows a confirmation; “Keep the original …” restores the original target and shows “Keeping the original target.”
4. No change is applied without one of those actions.

### 5.7 Finish, partial finish, discard, leave

- **Finish (all sets done):** bottom “Finish workout” → confirmation “All 12 sets are logged. Overload will update your targets for the next session.” → finish. Targets update, PRs are recorded, Today shows “Workout saved. Next targets are ready.”
- **Finish (partial):** confirmation explains that exercises without all sets keep current targets; “Finish anyway”. Completed sets still count for history.
- **Discard:** removes the session and all its sets; targets stay unchanged.
- **Leave:** keeps the session open, returns to the shell and shows the mini resume bar on the other tabs / the resume card on Today.
- **System back** in the active workout is intercepted by the leave dialog.

### 5.8 Review and edit a logged set

1. Tap a completed row in the set table or overview, or finish all sets and tap “Review every set”.
2. Review mode shows the logged set with a review banner.
3. Edit weight/reps/RIR/set type; “Save set changes” updates the saved set without restarting rest.
4. Saving shows “Set updated.” and moves to the first incomplete set or exits review.
5. Original targets remain the benchmark; edited actuals are labelled “Logged …”.

### 5.9 Create and edit a routine

1. Routines → “New routine” → name prompt → routine editor.
2. “Add exercise” → picker; existing exercises are excluded; choose one or create a new exercise inline.
3. Tap an exercise → “Sets & reps” sheet; set sets, rep range, rest, warm-up ramp.
4. Reorder by long-press drag or the menu. Group adjacent exercises into a superset with “Superset with next”.
5. Rename/delete via the app-bar menu. Deleting keeps history and progression.
6. The routine is immediately available to Today's rotation and the choose-workout sheet.

### 5.10 Create and edit an exercise

1. Exercise library → plus, or routine picker → “Create new exercise”.
2. Name the movement; the animation preview classifies it from name/equipment/muscle group.
3. Choose equipment, muscle group, exercise type and metric.
4. Set default sets/rep range/rest, optional starting weight, optional notes.
5. Save. Starting weight is snapped down to the equipment ladder; blank means “prompt during the first workout”.
6. Edit later from the library. Archive hides it from pickers but keeps routines/history. Reset progression starts it over from its starting weight while keeping history/PRs.

### 5.11 Browse a program and start a day

1. Routines → Programs → tap a program.
2. Program detail lists Week 1 days; the first is expanded.
3. Expand a day to see exercises and prescriptions; “Edit workout” opens that day as a routine.
4. Play starts the day exactly like any routine.
5. There is no enrollment, week 2 content, schedule or program completion state; autoprogression drives progression from the week-1 starting points.

### 5.12 Review progress and history

- **Progress:** choose exercise → read next target → open “Why” → switch metric → touch chart → scan records/best-by-reps → open recent session.
- **History:** switch segment → scan summary/body/landmarks → list or calendar → open session → optionally “View progress” for an exercise.
- **Body metrics:** History → Body → “Log weight” or “Add photo”; photos can be viewed, compared and deleted.
- **Volume landmarks:** read weekly sets versus MEV/MRV guide bars; no editing or configuration.

### 5.13 Manage the training block

1. Settings → Training block shows current week, target RIR and deload countdown.
2. Pause stops the block's calendar progression; resume continues.
3. “Start new block” ends the current block today, keeps exercise weights/reps and starts at week 1.
4. Block context appears on Today, Progress, active workout and session detail.

### 5.14 Manage equipment and plate math

1. Settings → Equipment or Plate calculator → “Edit plates”.
2. Adjust plate counts and dumbbell sizes; press “Save equipment”.
3. All future targets use the new ladders; existing targets stay until a session is saved.
4. Plate calculator converts any plates total into per-side plates; if not loadable, offers nearest lower/upper values.

---

## 6. Data, rules and domain behaviour

### 6.1 Core entities

| Entity | Fields the UI depends on |
|---|---|
| **Exercise** | Name, equipment, muscle group, exercise type/profile, metric (load×reps / duration / distance), default sets, rep min/max, rest seconds, starting weight, notes, archived flag. |
| **Routine** | Name, folder, ordered routine exercises; each has sets, rep min/max, rest, auto-warmups, superset group. |
| **Program** | Virtual grouping derived from routine name prefixes `JN ` / `FF ` and ` — `; no separate table, schedule or enrollment. |
| **Workout session** | Routine id/name, started/completed timestamps, block id, per-exercise snapshot including stored explanation JSON, sets. |
| **Set** | Set number, target weight/reps/RIR, actual weight/reps/RIR, set type, completed flag, warm-up flag, optional left/right loads for unilateral exercises. |
| **Exercise progress** | Next weight, next reps per set, next RIR per set, failure count, effort phase, deload cooldown, re-entry sessions remaining. |
| **Training block** | Start date, length 4–8 weeks, RIR ramp, paused state. |
| **Bodyweight entry** | Date, kg. |
| **Progress photo** | Local file path, date, optional bodyweight at capture. |
| **Settings** | Theme mode, default rest, notifications enabled, Health Connect enabled/last sync, equipment inventory, changelog seen version. |
| **Personal records** | Derived best e1RM, heaviest load, most reps, best volume, best set by rep count. |

### 6.2 Equipment model

| Equipment | Load ladder | UI language |
|---|---|---|
| **Barbell** | Every achievable pair combination from owned plates; both sides must match; bar weight ignored. | “Plates (kg)”, “40 kg plates”, per-side breakdown. |
| **Dumbbell** | Owned pairs, per hand; snaps down to the closest owned pair; no heavier pair = max. | “Per hand (kg)”, “20 kg per hand”, “Pair: 2 × 20 kg”. |
| **Machine** | Fixed 2.5 kg steps from 0–200. | “Stack (kg)”, “30 kg stack”. |
| **Cable** | Fixed 2.5 kg steps from 0–200. | “Stack (kg)”, “30 kg stack”. |
| **Bodyweight** | Fixed 2.5 kg added-load steps; 0 = pure bodyweight. | “Added (kg)”, “Bodyweight”, “Bodyweight + 5 kg”. |

- Loads normalize **down**, never up. A requested load below the lightest owned load has no valid snap and triggers the starting-weight prompt instead of silently using the lightest.
- At the top of a ladder, progression moves through reps and then effort; the UI labels this “MAX LOAD · PROGRESSING REPS” / “Max load — progressing reps”.
- Deloads step to the next lighter achievable load when one exists; otherwise the load stays and reps/effort reset.
- Plate colours and the sleeve drawing are used in the active workout, previews and plate calculator.

### 6.3 Autoprogression behaviour

The engine is deterministic and offline. Targets are automatic by default; the only manual override is the deliberate “Edit today's target” action in the active workout, which changes today's target without rewriting the original benchmark.

- **Initial prescription**: middle of the rep range, RIR 3, starting weight normalized to the ladder. Bodyweight starts at 0 added load.
- **Subsequent prescription**: based on the actual sets, target vs actual, RIR, failure count, effort phase, history and block context. It chooses one action: add load, add reps, hold, repeat, reactive deload or planned deload.
- **Per-set targets**: each set has its own rep and RIR target, not one number for the whole exercise.
- **Failure handling**: repeated genuine misses raise the failure count; two genuine misses in a row trigger a deload. UI copy states this on Today.
- **Max load**: when no heavier load exists, the engine adds reps up to the rep max, then reduces RIR.
- **Reactive deload**: steps down one achievable load when possible; otherwise keeps the load and resets reps/effort.
- **In-session adjustment**: only changes reps for the next same-exercise set, and only with explicit acceptance.
- **Manual override**: “Edit today's target” can change the weight, reps and RIR of an uncompleted set. A new weight also fills the remaining uncompleted sets of that exercise; reps/RIR affect the selected set. Completed sets keep their target and are refused. The original prescribed target is never rewritten and remains the grading benchmark.
- **Explanations**: each target stores a JSON explanation with headline, summary, reasons, warnings, benchmark and equipment note. The same sheet is used on Today, Progress, active workout and session detail.
- **First session**: starting weight + middle-of-range reps; the first completed session builds the next target.
- **No assumed 1RM**: targets come from logged performance, not a tested max.

### 6.4 Training blocks

- Length 4–8 weeks; default 6.
- Default RIR ramps end in a deload at RIR 4:
  - 4 weeks: 3, 2, 1, 4
  - 5 weeks: 3, 2, 1, 1, 4
  - 6 weeks: 3, 2, 2, 1, 1, 4
  - 7 weeks: 3, 2, 2, 1, 1, 1, 4
  - 8 weeks: 3, 3, 2, 2, 1, 1, 1, 4
- The final week is always a planned deload at RIR 4.
- Planned deload: bottom of the rep range, RIR 4, same load, no progression that week.
- Pausing freezes the block's week progression; the UI shows “PAUSED” and “Resume to keep the remaining days.”
- Starting a new block resets to week 1 but keeps exercise weights and reps.
- Block state appears as a pill and context line on Today, Progress, active workout, session detail and Settings.

### 6.5 Re-entry after a break

- Triggered when an exercise has not been completed for **8 or more days**, or by the stored re-entry counter armed by the first date-triggered session.
- The first two graded sessions use:
  - RIR 4.
  - At most 8 reps.
  - The first session's load stepped down one achievable step.
- The why sheet includes a caution reason “Return after a break” explaining the conservative heuristic and its limits.
- Repeat/ungraded sessions do not consume re-entry.

### 6.6 Volume, reps, duration and PRs

- **Volume** = actual weight × actual reps for completed non-warm-up sets. Warm-ups are excluded everywhere volume is shown.
- **Working sets** exclude warm-ups for completion, progress bars, focus navigation and session totals.
- **Total reps** = sum of actual reps on completed working sets.
- **Duration** = completed − started; if not completed, “in progress”.
- **PRs**: best estimated 1RM, heaviest load, most reps, best volume, best set by rep count. A live PR pill appears in the active target hero when the current RIR-adjusted e1RM beats the stored best.
- **Strength score** (History): sum of best e1RM for the first matching barbell squat/bench/deadlift divided by latest bodyweight. Bands: <2 Beginner, <3 Novice, <4 Intermediate, <5 Advanced, ≥5 Elite.
- **Best by reps** uses the best weight lifted for each rep count and its estimated 1RM.

### 6.7 Warm-ups and set types

- Warm-up ramps are auto-generated from the overview and carry set type `warmup`.
- Warm-up rows appear in overview/session detail but are excluded from the main logging set table, working-set counts, focus navigation, volume and completion.
- Normal, Failure and Drop are persisted set types; Failure and Drop are shown as small labels in session detail.
- Drop sets are a label only; the app does not auto-generate drop sequences.

### 6.8 Supersets and unilateral exercises

- A superset is an adjacency group: “Superset with next” groups the current exercise and the next; the group is stored as the first exercise's id.
- The UI shows a “Superset” / link pill in the routine editor, active workout exercise strip and overview.
- Logging a set advances to the partner's next incomplete set; there is no rest override or superset-specific timer.
- Unilateral exercises replace the single weight pod with Left and Right rows. Each side is adjusted independently, snapped to the owned ladder; the mean is saved as the set's actual weight for volume and history.

### 6.9 Rest notifications

- Only rest-timer completion notifications exist; no daily reminders, streaks or marketing notifications.
- Permission is requested when the user enables “Rest notifications”.
- The timer keeps running if the app sleeps; the notification is scheduled for the remaining rest.
- Notification title “Rest complete”; body “Time for your next set of <exercise>.”; actions “Next set” and “+30s”.
- A heavy haptic fires when the in-app timer completes.

### 6.10 Health Connect

- One-way export: bodyweight entries and finished workouts.
- Nothing is uploaded by Overload; Health Connect stores the data on the phone/account according to the platform.
- Enabling requires availability + authorization; failure states are surfaced as snackbars.
- “Sync now” writes current data and records the last sync time.
- No import from Health Connect, no Apple Health, no other integrations.

### 6.11 Rotation and scheduling

- Today's next routine = the routine after the last completed session's routine in the full routine list, wrapping to the first.
- The full list includes personal routines and program days, so program days participate in rotation.
- There is no calendar schedule, rest-day planner, “today is push day” assignment, or skip/move workout action. “Change” lets the user override today's routine manually.
- The Today header and weekly cards are calendar-derived; the training block is calendar-week based.

### 6.12 Seed content

- **Exercises**: 126 seeded movements in total — 33 base movements, 70 introduced by the Jeff Nippard programs and 23 by the Fitness FAQ programs. Defaults cover barbell, dumbbell, bodyweight, machine and cable.
- **Personal routines**: Full Body A, Full Body B, Full Body C, Session P — Push, Session Q — Delts & Arms.
- **Programs**: 7 programs / 31 days (5 Jeff Nippard, 2 Fitness FAQ), seeded as ordinary routines whose names carry the program prefix.
- **Equipment defaults**: 49 kg of plates, dumbbells 2–20 kg.
- Seeded once on a fresh install. The Jeff Nippard plan, Fitness FAQ plan and Session P/Q additions are each applied once to existing installs via stored markers, so deleted routines are never resurrected.

---

## 7. State, feedback and copy patterns

### 7.1 Loading, empty and error patterns

| Context | Pattern |
|---|---|
| First app load | Dark three-bar skeleton; no spinner. |
| Tab screen load | Centred `CircularProgressIndicator` (Today, Routines, Settings, Progress, Session detail). |
| Progress first load | Static skeleton cards (no shimmer). |
| Changelog | No loading state; silently skipped if none. |
| Empty list | Centred 64 px icon circle, title, explanatory paragraph, optional CTA. |
| No search results | Same empty pattern with search-specific copy and usually no CTA. |
| Error | `ErrorState`: warning icon, “Something went wrong”, truncated error, “Try again”. Inline cards use the same block with a card wrapper. |
| Missing entity | Specific empty state, e.g. “Routine not found”, “Workout not found”. |
| Mutation failure | Floating snackbar with the action and error; heavy haptic. |
| Inline form validation | Red helper text under the field or an error banner at the bottom of the form. |
| Destructive confirmation | 24 px dialog, neutral cancel, destructive filled action. |

### 7.2 Feedback and confirmation inventory

- **Snackbars** are used for completed mutations, start/finish confirmation, sync results, permission failures and persistence errors. They are floating, inverse-surface and short.
- **Confirmation dialogs** exist for: discard workout, finish partial workout, leave workout, delete routine, remove exercise from routine, archive exercise, reset progression, reset equipment, start new block.
- **No confirmation** for: delete progress photo, remove dumbbell size, archive from some menus (library archive is immediate with snackbar; editor archive confirms), restore.
- **Haptics** reinforce selection, sheet opening, save/start/finish, errors and rest completion. There is no sound.

### 7.3 Formatting conventions

- Weights: `formatWeight` with up to one decimal, no unnecessary `.0`; `kg` suffix.
- Volume: rounded integer with grouping + ` kg`; compact numbers on crowded cards.
- Reps: integer + “ reps”; duration “30s”; distance “20m”.
- Dates: “Tue, 15 Dec” (short), “15 Dec” (day), “December 2026” (month), “Tuesday, 15 December” (weekday), “Tue, 15 Dec 2026” (full).
- Times: 24-hour `HH:mm`.
- Duration: “—”, “<1 min”, “42 min”, “1h 05m”.
- Relative days: “Today”, “Yesterday”, “3d ago”.
- Deltas: explicit `+` for non-negative; `−` for negative; “same reps” where relevant.
- RIR: “RIR 2”; dots use the semantic scale.

### 7.4 Copy voice

- Direct, second person, calm and specific. No hype, jokes, emoji or coach-persona roleplay.
- Explains *why* in plain language: “The load is still productive.” “Fatigue is local, not global.” “This is a one-set change.”
- Uses honest uncertainty where relevant: “This is a conservative re-entry heuristic, not a tested detraining formula.”
- Prefers short labels and sentence fragments for controls, full sentences for explanations.
- Reassures about privacy and data ownership: “Everything stays on this phone.” “History is stored only on this phone. Nothing is uploaded.”
- Uses “Overload” as the agent in explanations (“Overload remembers it”, “Overload will update your targets”).
- Never shames a missed session; missed targets are framed as information (“Last session fell short. Repeat this target…”).

### 7.5 Content density

- Today: high density, but one primary action.
- Active workout: highest density; the set stepper and primary button dominate, explanation is progressively disclosed.
- Progress: analytical density with one chart and one metric switch.
- History: list/calendar plus body metrics; long scrolling but sectioned.
- Settings: low density, grouped lists.
- Sheets: explanation-heavy, scrollable, with one clear close/accept action.

---

## 8. What the app does not have

Useful boundaries for a redesign — these are not hidden behind a menu:

- No onboarding, tutorial, account, login, subscription, paywall or social features.
- No cloud sync, backup/export/import, or cross-device restore. Android backup is disabled.
- No analytics, telemetry, ads or crash reporting.
- No lb/kg or cm/in unit toggle; kilograms only.
- No Apple Health, Google Fit, wearable or watch app; Health Connect export only on Android.
- No workout calendar scheduling, rest-day planner, program enrollment, week 2+ program content or “skip workout” action.
- No per-set notes, RPE, tempo, velocity, heart rate or cardio machine integration. Duration and distance metrics exist for exercises, but there is no cardio session type.
- No exercise video or photo demonstrations; the only motion is a code-drawn stick figure.
- No exercise deletion; archive only.
- No routine duplication, template marketplace or sharing.
- No history editing after a session is finished; set edits happen only during the workout.
- No search in History, no history filters beyond list/calendar.
- No body measurements beyond bodyweight, and no progress-photo metadata editing.
- No charts on Today; no bodyweight on the Progress tab.
- No widgets, live activities, watch complications or home-screen shortcuts.
- No dark/light accent customisation beyond the three theme modes.
- No alternate layouts for tablets, landscape or split screen.

---

## 9. Semantics a redesign must preserve

These are product behaviours, independent of visual style. A redesign can change layout, type, colour and motion, but breaking these would change what Overload *is*:

1. **Automatic target ownership.** The engine prescribes load, reps and RIR; starting weight is the only setup input. Manual target edits are deliberate per-workout overrides and must stay secondary to the automatic path.
2. **Equipment truth.** Loads must remain achievable with the owned plates/pairs; barbell numbers mean plates only; the bar is never counted.
3. **Per-set targets.** Each set can have a different rep/RIR target; targets are not a single exercise-level number.
4. **RIR is the effort input.** The UI must keep RIR legible, selectable and tied to the prescription.
5. **Explicit acceptance.** Any in-session change to a target must be accepted or rejected; never silently applied.
6. **Original target vs actual.** Review and history must show what was prescribed separately from what was logged.
7. **Warm-ups are separate.** Warm-up sets must not inflate working-set counts, volume or completion.
8. **Transparent reasoning.** “Why this target?” must remain reachable wherever a target is shown, with the block/equipment/re-entry context intact.
9. **Local-first privacy.** No account, upload, analytics or cloud requirement.
10. **kg only** until a unit system is deliberately introduced everywhere (targets, history, charts, equipment, Health Connect).
11. **Rest is optional.** The timer must not force the next set; the user starts when ready.
12. **Finish vs leave vs discard.** Leaving preserves the session for resume; discarding deletes it; finishing writes targets.
13. **Block context.** Planned deloads and RIR ramps must remain visible where they affect the target.
14. **Re-entry honesty.** The conservative post-break behaviour and its limits should remain explainable.
15. **Data continuity.** Archived exercises, deleted routines and reset progression keep history and PRs.

---

## 10. Source map

For maintainers or an agent with repository access:

| Area | File |
|---|---|
| App shell, theme mode, text clamp | `lib/app.dart`, `lib/main.dart` |
| Design tokens, type, component themes | `lib/core/theme.dart` |
| Haptics, formatting, changelog, notifications, Health Connect | `lib/core/haptics.dart`, `lib/core/format.dart`, `lib/core/changelog.dart`, `lib/core/notification_service.dart`, `lib/core/health_connect_service.dart` |
| Four-tab shell, changelog, mini resume bar | `lib/ui/home_shell.dart` |
| Today dashboard | `lib/ui/today_screen.dart` |
| Routines and program detail | `lib/ui/routines_screen.dart` |
| Routine editor and sheets | `lib/ui/routine_editor_screen.dart` |
| Exercise library/editor | `lib/ui/exercise_library_screen.dart`, `lib/ui/exercise_editor_screen.dart` |
| Active workout | `lib/ui/active_workout_screen.dart` |
| Active workout cards, steppers, rest, completion | `lib/ui/widgets/focus_workout_views.dart` |
| Starting weight, target editor, adjustment sheets | `lib/ui/widgets/focus_sheets.dart` |
| RIR colours/selector, load summaries | `lib/ui/widgets/focus_controls.dart` |
| Exercise animation | `lib/ui/widgets/exercise_animation.dart` |
| Auto explanation sheet | `lib/ui/widgets/auto_explanation_sheet.dart` |
| Progress | `lib/ui/progress_screen.dart` |
| History body, body metrics, photos | `lib/ui/history_screen.dart` |
| Session detail | `lib/ui/session_detail_screen.dart` |
| Settings | `lib/ui/settings_screen.dart` |
| Equipment | `lib/ui/equipment_screen.dart` |
| Plate calculator | `lib/ui/plate_calculator_screen.dart` |
| Shared empty/error/pill/header/stat widgets | `lib/ui/widgets/common.dart` |
| Block pill and block explanation merge | `lib/ui/widgets/block_pill.dart` |
| Plate drawing/chips | `lib/ui/widgets/plate_breakdown.dart` |
| Program grouping | `lib/ui/widgets/program_groups.dart` |
| Seed data | `lib/data/seed.dart` |
| Progression engine | `lib/domain/autoprogression.dart` |
| Equipment ladders | `lib/domain/equipment.dart` |
| Training blocks | `lib/domain/training_block.dart` |
| Persistence/repository | `lib/data/repository.dart`, `lib/data/database.dart` |
| Providers | `lib/state/providers.dart` |

---

**End of inventory.** This document describes the app as built at version 1.1.0. Any redesign should be checked against the screens, states, copy and invariants above before implementation.

---

## 11. Redesign delta (20 December 2026)

This section records UI changes made after the December redesign pass. The inventory above still describes the product semantics; where they disagree, this delta wins for presentation only.

### Design system
- Motion tokens (`AppMotion`): fast 120 ms, base 180 ms, slow 280 ms, enter 420 ms, with standard/exit/spring curves. Every new animation is gated on the platform reduced-motion flag (`MediaQuery.disableAnimationsOf`).
- New per-brightness keycap edge tokens replace hard-coded orange edges; `labelMedium` is 11 px and `labelSmall` 10.5 px as the functional label floor.
- New primitives: `KeycapButton`/`EngageButton` press physics, `PressableScale`, `SkeletonBox`/`ScreenSkeleton`, and a code-drawn recovery figure.

### Today
- Dashboard order: header, first-run welcome card, `Last 7 days` telemetry, resume/next-workout hero, block strip, recovery strip with body map, weekly recap (hidden when there is no data), last workout and a dismissible "How targets work" tip.
- The block strip is tappable and opens a block/RIR explanation sheet.
- The weekly recap card adds six-week volume bars.

### Active workout
- Docked action deck keeps the steppers, RIR selector and primary action visible without scrolling.
- The movement panel is collapsible, shows the detected pattern label, and offers 0.5x/1x/2x playback.
- The exercise animation is repaint-only, with auto-framing, a velocity-aware ghost trail, plate-coloured equipment, a labeled tempo bar, blueprint mode when paused/reduced motion, drag-to-scrub and long-press slow motion.
- The set/rest/completion views cross-fade (instant under reduced motion); the rest view is a large centered dial with the next exercise animated above it.
- The completion view has a staggered entrance and a "Drives your next targets" card listing the best working set per exercise.

### Other screens
- Routines: inline set steppers per exercise row; skeletons while loading.
- Exercise library: muscle-group filter chips and a clear-filters empty action.
- Exercise editor: movement preview with a detected caption and a template picker (stored in `exercises.motion_override`, schema v14), plus a starting-weight plate preview.
- History: PR badges on session rows, month grouping, calendar view, and a Hero transition into session detail.
- Session detail: repeat-workout action and kg wording fix.
- Plate calculator: "Plates only" vs "With 20 kg bar" toggle, tappable nearest-loadable rows, and copy breakdown.
- Settings: JSON backup export and restore, a "How Overload works" sheet, and a restyled "What's new".

### Data
- Schema v14 adds `exercises.motion_override` (nullable text).
- `WorkoutSummary` gains `prCount`.





