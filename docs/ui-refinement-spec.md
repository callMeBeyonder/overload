# Overload UI Refinement Spec (Handoff Brief)

## 1. Critique of the Current UI

### What looks dated
1. **Borderless "Card Soup" & Nested Dual-Tone Blobs (2019–2021 health-app trope):**
   - Light mode (`#FFFFFF` cards on `#F4F5F7` canvas, no border) and dark mode (`#131519` cards on `#0A0B0D` canvas, no border) lack crisp structural edges. In dark mode especially, cards visually melt into the canvas.
   - Large `22px` card radii combined with hybrid two-tone surfaces (the Today hero card's soft-green upper half glued to a white exercise list, plus the sage-tinted programs panel on Routines) read soft and template-like rather than like a precision strength tool.
2. **Dated Colour Calibration in Dark Mode & Chromatic Noise:**
   - Dark mode `#4ADE80` (stock Tailwind `green-400`) on `#0A0B0D` feels glaring and generic in a dim home gym, while `#14432A` hero fills feel muddy.
   - Showing 7 saturated RIR colours (`0–6`), emerald primary, info blue (`#2456D6`), and plate colours simultaneously creates visual clutter.
   - Using a solid black tile in the Focus exercise strip for "selected" conflicts semantically with `primary` green as the selection/active colour.
3. **Typography Weight Overload & ALL-CAPS Fatigue:**
   - Using `w800` with aggressive negative tracking (`-1.6` to `-0.6`) for headlines and `20px w800` AppBars makes Inter look heavy and cramped. Relying on uppercase micro-labels for every section header makes screens feel bureaucratic rather than cleanly scannable.
4. **Floating Shadowed Bottom Pill:**
   - A `radius: 28` floating bottom bar casting the app's only drop shadow wastes ~16–24dp of vertical screen height and leaves an awkward scrolling gap underneath on Android gesture navigation.
5. **Focus Screen Split Ergonomics & RIR Tap-Target Risk:**
   - Splitting Target, Set Table, Effort (RIR 0–6), Steppers, and the Sticky Bottom CTA into separate stacked cards forces eye ping-ponging and vertical scrolling between sets.
   - **Constraint risk:** 7 RIR tiles across a 360dp phone (`360 - 32 outer - 24 inner = 304dp`; `304 / 7 = 43.4dp` even before gaps) either wrap onto two tall rows or drop **below the mandatory 44dp tap target** for sweaty thumbs.
6. **Dated `fl_chart` Defaults & Dead Empty States:**
   - Colour-only updates leave `fl_chart` looking boxy (outer borders, dense gridlines, floating dot clutter on every session, raw axis numbers, no scrub KPI readout).

### What works well (keep and sharpen)
- **Horizontal exercise strip in Focus mode:** Fast, one-handed switching between exercises/supersets.
- **"Why this target?" explainability:** Overload's strongest differentiator—just needs cleaner inline placement.
- **Collapsing 31 built-in workouts into program summary rows:** Prevents routine list bloat.
- **Tabular numerals (`tnum`), clamped `1.1×` text scale, `IndexedStack` lazy tabs, wakelock, haptics, and local rest notifications:** Strong technical ergonomics.

---

## 2. Visual Direction: "Precision Gym Instrument"

Shift from *pastel wellness cards* to **high-contrast architectural minimalism** (closer to Strong/Hevy meets Linear/Nothing):
- **Crisp 1px `outlineVariant` borders** on all cards and tonal elevation steps instead of borderless white/black islands.
- **Tighter, sharper radii** (`16` cards, `14` buttons, `12` inputs/rows, `24` sheets) instead of puffy `22/28` bubbles.
- **Surgical accent colour:** Reserve saturated green strictly for the primary next action, active focus states, and progression gains—stop flooding giant hero panels with mint/sage tint.
- **Tactile RIR encoding:** Keep the exact 0–6 hue meanings, but render unselected RIR cells neutrally with a `6px` semantic dot and only tint the selected cell (`14–22%` alpha fill + `1.5px` semantic border + high-contrast `ink` numeral).

---

## 3. Prioritized Improvements by Screen (`P0` / `P1` / `P2`)

### Global Chrome (`home_shell.dart`, `lib/core/theme.dart`, `lib/ui/widgets/common.dart`)
- **P0 — Add `1px` `outlineVariant` borders + 3-tier surface hierarchy:** Replace `calmCardDecoration` with a bordered precision card (`surface` fill + `1px outlineVariant` border, `radius: 16`). Introduce `surfaceElevated` for sheets, tooltips, and active segmented thumbs.
- **P0 — Fix Light/Dark token contrast & refine Dark primary:** Swap `#4ADE80` in dark mode for `#34D399` (`onPrimary: #05291B`) and raise dark cards to `#11141A` with `#232833` borders.
- **P1 — Replace floating shadowed bottom nav with a docked hairline bar (`home_shell.dart`):** Full-width docked bar (`64dp` + bottom system gesture inset), `1px` top `outlineVariant` border, subtle pill indicator (`primaryContainer`). Keeps `IndexedStack`, existing 5 tabs/icons/labels, and tap-to-scroll-top. Reclaims vertical workout space.
- **P1 — Fix typography hierarchy:** Drop `w800` headers to `w700` with moderate tracking (`-0.8` max on display, `-0.2` on titles). Convert section headers from uppercase micro-caps to clean `14px w600` sentence case (keep uppercase only for short status tags like `NEXT`, `DELOAD`, `RIR 1`).

### Screen 1: Active Workout / Focus Mode (`active_workout_screen.dart`, `widgets/focus_*.dart`)
*Context: One-handed, sweaty, elevated heart rate, 90–150s rest window.*

- **P0 — Consolidate into 3 ergonomic zones (eliminate scrolling between target & logging):**
  1. **Top Strip (fixed):** Slim AppBar (`Close` | workout name + compact `tnum` elapsed timer + `8/18` set counter | menu) + horizontal exercise strip (`48–52dp` height). **Fix selection state:** Active exercise uses `primaryContainer` fill + `1.5px primary` border + `onPrimaryContainer` text (not solid black); completed exercises show a subtle checkmark badge.
  2. **Middle Context Zone (scrollable):**
     - **Compact Set Table (`SET | TARGET | YOU | RIR`):** Highlight the active row with a `3px` left `primary` bar and subtle `primaryContainer` tint (`40%` alpha), removing the need for a giant redundant Target card above the table. Completed rows stay compact (`≥44dp` height) and tap-to-edit.
     - **Inline Target & Explainability Row:** Compact pill showing target + equipment cue (`40 × 8 @ RIR 2`) alongside a `≥44dp` tappable `"Why this target?"` chip. In-session adjustment prompts render as an unmistakable `tertiaryContainer` + `1px tertiary` banner with large side-by-side `Accept` / `Keep` buttons (`48dp` height).
  3. **Bottom Thumb-Zone "Action Deck" (sticky, `12dp` side padding):**
     - **Unified 50/50 Weight & Reps Stepper Pods:** Large `26–28px w700 tnum` central readout (tapping opens fast numeric input / equipment ladder picker) flanked inside the pod by integrated **`48×48dp` `−` and `+` buttons** (stepping by the valid equipment load ladder increment, subtly shown as `±2.5 kg` beneath the label).
     - **7-Segment Tactile RIR `0–6` Strip (guaranteed ≥44dp targets):** Span full Action Deck width (`360 - 24 = 336dp` → `48dp` per cell × `52dp` height, `1px` internal dividers, no outer margin loss; fall back cleanly to a `4+3` wrap only if viewport `< 340dp`). Mark the prescribed target RIR with a small top indicator triangle/dot.
     - **Sticky Primary CTA (`54dp` tall, `radius: 14`):** `"Log set · rest 2:30"` / `"Set starting weight"`. Drop multi-line hint captions once the user has logged a set.
- **P0 — Non-Blocking Docked Rest Timer:**
  - When a set is logged, dock the Rest Timer cleanly as an elevated bar/compact panel at the top of the Action Deck (not pushing the whole screen around): sleek `44dp` countdown ring + large `tnum` timer (`02:14`) + **three `48dp`-tall one-handed buttons** (`-15s`, `+15s`, `Skip`). The lifter can still scroll the exercise strip or edit the just-logged set while resting.
- **P1 — Equipment-type badge inside Weight Pod:** Show `BW + added`, `Dumbbell/side`, or `Stack` compactly inside the Weight pod header so `+ / −` behaviour is unmistakable.

### Screen 2: Today Dashboard (`today_screen.dart`)
*Context: Quick pre-workout orientation and 1-tap launch.*

- **P0 — Replace the split green/white Hero blob with crisp layered cards:**
  - **Header:** Date eyebrow (`12.5px w500 muted`), clean `26px w700` title, right-aligned `48×48dp` tonal Plate Calculator icon button. Below: crisp **Training Block Pill** (`Block 1 · Week 4 of 6 · RIR 1`) with an optional `3px` progress track or `warningContainer` badge when in deload/paused state.
  - **Resume Unfinished Session Card (if active):** Top-most priority card with `1.5px tertiary` border, elapsed time, and direct `48dp` `Resume` CTA.
  - **Hero "Next Workout" Card:** Standard `surface` card (`1px outlineVariant` border, subtle `3px` top or left `primary` accent strip—NO giant `#D5F3E1` / `#14432A` fill). Top row: `NEXT WORKOUT` pill + `44dp` `"Change"` tonal button. Title (`20px w700`), concise meta (`5 exercises · kg plates`), full-width `54dp` primary `"Start workout"` button, followed by a `1px outlineVariant` divider and the exercise preview rows inside the card.
  - **Exercise Preview Rows (`minHeight: 56dp`):** `40×40dp` `fill` icon tile, exercise name (`15px w600`), single-line prescription (`3 × 6–10 · 2:30`), right-aligned `16px w700 tnum` target (`40 × 8`) + `RIR 1` muted badge. Remove repetitive `"kg plates"` text on every row when redundant with the header.
- **P1 — Upgrade "Last 7 days" into a Hairline-Divided Bento Row:**
  - Single card split into 3 equal columns via vertical `1px outlineVariant` dividers (`Workouts` | `Sets` | `kg lifted`), `22px w700 tnum` numbers over `12px w500` sentence-case labels.

### Screen 3: Routines & Routine Editor (`routines_screen.dart`)
*Context: Fast switching on gym floor or pre-session editing.*

- **P0 — Unify Routines & Programs visual language:**
  - Remove the muddy sage-tinted container around built-in programs. Style built-in program cards (`JN-FB` etc.) with the same `surface` + `1px outlineVariant` border as user routines, using a crisp `fill` monospace/tabular code badge (`JN-·`).
  - Upgrade the `Routines / Programs` segmented control (`44dp` height, `fill` track, `surfaceElevated` active pill).
  - Enlarge routine **Play buttons to `48×48dp`** (`primaryContainer` on the `NEXT` routine, `fill` on others) so launching any routine one-handed is effortless.
- **P1 — Program Detail & Routine Editor:**
  - Program detail day rows: clean `DAY 1` / `UPPER` / `LOWER` pills in `tertiaryContainer`/`fill`, smooth `AnimatedSize` expanders with tabular `3 × 8–10 · RIR 2` rows.
  - Routine editor: explicit `48×48dp` drag handles (`ReorderableListView`), `HapticFeedback.selectionClick()` on reorder + `mediumImpact()` on save, compact inline pill steppers for Sets / Reps / Rest / RIR.
- **P2 — Search/filter within 31 built-in workouts or program days** if jumping straight to a specific split day.

### Screen 4: Progress, History & Session Detail (`progress_screen.dart`)
*Context: Post-workout review and progression confidence.*

- **P0 — Modernize `fl_chart` styling:**
  - **KPI Summary Header inside chart card:** Display selected metric title + large `28px w700 tnum` current/latest value (`112.5 kg`) + delta chip (`+5.0 kg`) above the plot; update dynamically while scrubbing.
  - **Clean axes & grids:** `FlBorderData(show: false)`. Vertical gridlines OFF; 3–4 horizontal dashed gridlines (`outlineVariant` at `0.6` alpha, `dashArray: [4, 4]`). Move Y-axis labels to `rightTitles` (`reservedSize: 40`, `11px tnum muted`, strip trailing `.0` on whole numbers). Limit X-axis date ticks dynamically so labels never collide.
  - **Line/Area polish:** `2.5px` `primary` line (`isCurved: true, preventCurveOverShooting: true, curveSmoothness: 0.25`) + vertical gradient fill (`primary` `0.20` alpha → `0.0`). Hide point dots when `spots.length > 12`, showing a ringed dot only on the touched spot (or PR spot).
  - **Tooltip:** High-contrast `surfaceElevated` pill with `1px outlineVariant` border and dashed vertical crosshair.
  - **Bar chart polish:** Top-rounded rods (`BorderRadius.vertical(top: Radius.circular(6))`) with subtle `fill` background track (`BackgroundBarChartRodData`).
- **P1 — Progress Controls & Empty State:**
  - Tappable exercise dropdown pill (`48dp` height) + horizontal scrollable metric pills (`Est. 1RM`, `Top weight`, `Volume`, `Reps`, `44dp` height).
  - **Empty State:** Render a muted `0.25`-alpha ghost chart curve behind a concise message + tonal CTA (`"Start a workout"`).
- **P1 — History & Session Detail:**
  - Group History by month subheaders (`May 2026`). Use structured `44×44dp` tabular date tiles (`MAY` / `12`), workout title, and a single stat line (`18 sets · 6,420 kg · 52m`).
  - Session detail: per-exercise card with aligned tabular set rows (`Set 1   40 × 8   RIR 1   ✓`).

### Screen 5: Plate Calculator, Equipment, Exercise Library & Settings
- **P0 — Fix missing haptic feedback on Save in Exercise Editor** (explicitly noted gap—match `HapticFeedback.mediumImpact()` used elsewhere).
- **P1 — Plate Calculator:**
  - Top input card with `48dp` `±` steppers + direct entry + tappable barbell selector chip (`20 kg bar`).
  - **Custom-painted Barbell Sleeve Visual:** Draw colour-coded proportional plate rectangles per side onto a clean metallic sleeve (`#8A94A6`), paired with a crisp chip list (`2× 20 kg · 1× 5 kg / side`).
  - **Loadability Warning Card:** When un-loadable, render `warningContainer` + `1px warning` border with **1-tap nearest loadable chips** (e.g., `Try 92.5 kg` / `Try 95.0 kg`).
- **P1 — Equipment Editor & Exercise Library:**
  - Equipment: plate rows with denomination colour dot + `48×48dp` pair-count `− / +` steppers.
  - Exercise library: `48dp` search bar + horizontal equipment filter chips (`All`, `Barbell`, `Dumbbell`, `BW`, `Machine`, `Cable`).
- **P1 — Settings (`settings_screen.dart`):**
  - Align all rows to `1px`-bordered `surface` grouped cards (`radius: 16`, `1px outlineVariant` internal dividers), `44–48dp` segmented controls, clear Training Block status badge (`Active` / `Paused` / `Deload`), and `24px`-radius `What's new` sheet.

---

## 4. Concrete Design Tokens (Light & Dark)

### Colour Tokens (`lib/core/theme.dart`)

| Token Role | Light Hex | Dark Hex | Usage |
| :--- | :--- | :--- | :--- |
| `background` | `#F5F6F8` | `#090B0E` | Scaffold page canvas |
| `surface` | `#FFFFFF` | `#11141A` | Primary cards, list containers |
| `surfaceElevated` | `#FFFFFF` | `#181C24` | Bottom sheets, tooltips, active segmented thumb |
| `fill` | `#ECEEF2` | `#1D222B` | Input fields, chip fills, icon tiles, track bases |
| `ink` (`onSurface`) | `#0D1015` | `#F3F5F8` | Primary text, primary icons, RIR numerals |
| `muted` (`onSurfaceVariant`) | `#5A6270` | `#949DAA` | Secondary text, axis labels (≥5.1:1 on `fill`) |
| `line` (`outlineVariant`) | `#E2E5EB` | `#232833` | Mandatory `1px` card borders, row dividers |
| `lineStrong` | `#CBD1DC` | `#313846` | Slider tracks, barbell graphic outline |
| `primary` | `#0B7F48` | `#34D399` | Primary CTAs, focus rings, active indicators |
| `onPrimary` | `#FFFFFF` | `#05291B` | Text/icons on solid `primary` (≥5.0:1 / 9.7:1) |
| `primaryContainer` | `#E3F6EC` | `#102B20` | Selected nav pill, selected exercise, subtle gain tint |
| `onPrimaryContainer` | `#064E2B` | `#A7F3D0` | Text/icons inside `primaryContainer` |
| `tertiary` | `#2456D6` | `#7CA4FF` | Block pills, info accents, adjustment banners |
| `tertiaryContainer` | `#E8EEFF` | `#172546` | Info/day badge fills |
| `onTertiaryContainer` | `#17368A` | `#C7D8FF` | Text on `tertiaryContainer` |
| `warning` | `#D97706` | `#FBBF24` | Deload badges, loadability alerts |
| `warningContainer` | `#FEF3C7` | `#2E230B` | Warning banner backgrounds |
| `error` | `#D92D20` | `#FF6B61` | Validation errors, destructive actions |
| `errorContainer` | `#FEE4E2` | `#361515` | Error banner fills |

**RIR `0–6` Semantic Colours (Preserve Exact Hue Meanings):**
- `0`: `#EF4444` · `1`: `#F97316` · `2`: `#F59E0B` · `3`: `#FACC15` · `4`: `#22C55E` · `5`: `#16A34A` · `6`: `#3B82F6`
- **Rendering rule:** Never use `#FACC15` as text colour on light/tinted surfaces. Always render RIR numerals in `ink` (`#0D1015` / `#F3F5F8`), using the semantic colour only for the `6px` dot, `1.5px` active border, and `14%` (light) / `22%` (dark) active fill.

### Typography (`Inter` Bundled Only — Tabular Figures Forced Everywhere)
Stay on **bundled `Inter`** rather than adding a second font: `Inter` with `FontFeature.tabularFigures()` aligns set tables/timers cleanly, adds zero binary bloat or line-height regression at `1.1×` scaling, and already covers your weight range in `assets/fonts/`. (Only add a monospace font like `JetBrains Mono` as an optional `P2` if you specifically want mechanical styling on the rest timer and barbell readouts.)

| Style | Size | Weight | Line Height | Tracking | Notes |
| :--- | :--- | :--- | :--- | :--- | :--- |
| `displayLarge` | `38` | `w700` | `1.05` | `-0.8` | Rest timer, workout hero KPIs |
| `displayMedium` | `30` | `w700` | `1.10` | `-0.6` | Progress KPI readout |
| `displaySmall` | `26` | `w700` | `1.15` | `-0.5` | Page greeting/headers (`Today`) |
| `headlineMedium` | `20` | `w700` | `1.20` | `-0.3` | Hero card workout title |
| `titleLarge` | `18` | `w700` | `1.25` | `-0.2` | AppBar titles (left-aligned; down from `20 w800`) |
| `titleMedium` | `16` | `w600` | `1.30` | `-0.1` | Card headers, exercise names, targets |
| `titleSmall` | `14` | `w600` | `1.35` | `0.0` | Section headers (sentence case) |
| `bodyLarge` | `15` | `w500` | `1.40` | `0.0` | Primary body copy |
| `bodyMedium` | `14` | `w400` | `1.45` | `0.0` | Descriptions, explainability body |
| `bodySmall` | `12.5` | `w500` | `1.35` | `0.0` | Prescriptions (`3 × 6–10 · 2:30`), metadata |
| `labelLarge` | `14–15` | `w600` | `1.20` | `0.0` | Primary buttons |
| `labelMedium` | `12` | `w600` | `1.20` | `0.1` | Table headers, filter chips |
| `labelSmall` | `11` | `w600` | `1.15` | `0.4` | Micro-badges (`NEXT`, `DELOAD`, `RIR 1`) |

### Radii, Spacing & Borders
- **Radii:** `card: 16`, `tile/row: 12`, `button: 14`, `input: 12`, `sheet (top): 24`, `pill: 999`.
- **Spacing (4dp grid):** `4, 8, 12, 16, 20, 24`. Page side padding: `16dp` (`12dp` permitted on Active Workout bottom Action Deck to guarantee ≥44dp RIR segments). Section spacing: `20dp`.
- **Shadows:** `none` on standard cards in both modes (`1px outlineVariant` defines edges). Only sticky Action Deck / elevated rest banner in light mode may use `BoxShadow(color: Color(0x0D0D1015), blurRadius: 12, offset: Offset(0, -2))`.

---

## 5. Flutter 3.44 / Dart 3.12 Implementation Notes

### Theme & Component Architecture (`lib/core/theme.dart`)
1. **Add a `ThemeExtension<OverloadTokens>`** containing `surfaceElevated`, `fill`, `lineStrong`, `warning`, `warningContainer`, and `List<Color> rirColors` so widgets access tokens cleanly via `Theme.of(context).extension<OverloadTokens>()!` rather than `brightness == Brightness.dark` ternaries.
2. **Update `ThemeData` component themes (Flutter 3.44 exact types):**
   - `cardTheme: CardThemeData(elevation: 0, margin: EdgeInsets.zero, color: surface, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: BorderSide(color: line, width: 1)))`
   - `appBarTheme: AppBarTheme(elevation: 0, scrolledUnderElevation: 0, backgroundColor: background, surfaceTintColor: Colors.transparent, centerTitle: false, titleTextStyle: ...)`
   - `filledButtonTheme: FilledButtonThemeData(style: FilledButton.styleFrom(minimumSize: const Size(48, 54), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))))`
   - `outlinedButtonTheme` / `textButtonTheme`: enforce `minimumSize: const Size(44, 44)`.
   - `inputDecorationTheme`: `filled: true`, `fillColor: fill`, `enabledBorder` with `1px line` (`radius: 12`), `focusedBorder` with `1.5px primary` (`radius: 12`).
   - `dividerTheme: DividerThemeData(color: line, thickness: 1, space: 1)`.
   - `bottomSheetTheme: BottomSheetThemeData(backgroundColor: surfaceElevated, surfaceTintColor: Colors.transparent, shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))))`.
3. **Avoid deprecated APIs:** Use `.withValues(alpha: ...)` everywhere instead of `.withOpacity(...)`.
4. **Android Edge-to-Edge (`main.dart` / `home_shell.dart`):** Configure `SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge)` and update `AnnotatedRegion<SystemUiOverlayStyle>` per theme brightness so the docked bottom bar and Action Deck respect gesture navigation insets via `SafeArea` / `MediaQuery.paddingOf(context)`.

### Shared Widgets (`lib/ui/widgets/common.dart` & `widgets/focus_*.dart`)
- Refactor `calmCardDecoration` (keeping backwards-compatible signature if widely called) to add `border: Border.all(color: line, width: 1)` and `borderRadius: BorderRadius.circular(16)`.
- Extract four dedicated reusable primitives:
  - `StepperPod`: unified card for Weight/Reps with `48×48dp` `−`/`+` `InkWell` buttons + `tnum` central trigger.
  - `RirScaleBar`: 7-segment tactile `0–6` selector using `LayoutBuilder` to guarantee ≥44dp cell width (single row at width `≥308dp`, automatic `4+3` wrap fallback below `308dp` so narrow displays never violate 44dp).
  - `StatBentoStrip`: hairline-divided 3-metric container.
  - `PrecisionChartCard`: wraps `fl_chart` with KPI header, touch-scrub state, dashed horizontal gridlines, and ghost empty state.

### Packages Guidance
- **Recommended: Add ZERO new packages.** Everything above is native Flutter 3.44 + `fl_chart` + `stupid_simple_sheet` + vendored `lib/core/phosphor_icons.dart`.
- **DO NOT ADD:**
  - `phosphor_flutter` (breaks compilation on Dart 3.12 / Flutter 3.44 because `IconData` is `final`).
  - `google_fonts` (conflicts with offline bundled `assets/fonts/` architecture).

---

## 6. Constraint & Test-Impact Guardrails (Critical)

1. **Icons (`lib/core/phosphor_icons.dart`):** Only use the 69 vendored `IconData` constants already defined in `lib/core/phosphor_icons.dart` (plus existing Material icons if already used). Do **not** assume arbitrary Phosphor glyph names exist without checking `phosphor_icons.dart`.
2. **Widget Test Text/Icon Anchors:** Because widget tests query visible text and icon constants:
   - **Preserve verbatim in P0/P1 visual refactors** unless you explicitly update `test/` in the same commit: `"Start workout"`, `"Last 7 days"`, `"NEXT WORKOUT"`, `"Change"`, `"TODAY'S TARGET"` (or `"Why this target?"`), `"Log set"`, `"Set starting weight"`, and the 5 bottom-nav tab labels/icons (`Today`, `Routines`, `Progress`, `History`, `Settings`).
   - If simplifying copy (e.g., shortening `"TODAY'S TARGET"` or changing `"Last 7 days"`), grep `test/` first and update affected finder assertions atomically.
3. **Layout & Scaling Invariants:**
   - Test every updated card/row at **360dp width** and **1.1× text scale** (`MediaQuery` override in tests). Never use fixed pixel heights on text rows (`SizedBox(height: 64)`); use `ConstrainedBox(minHeight: 64)` + `Expanded`/`Flexible` + `TextOverflow.ellipsis` so `1.1×` scaling never overflows.
   - Maintain `IndexedStack` lazy tab construction in `home_shell.dart`.
   - Maintain `FontFeature.tabularFigures()` on all `TextStyle` definitions in `lib/core/theme.dart`.
4. **Contrast Audit Checklist before finalizing:**
   - Verify `muted` (`#5A6270` / `#949DAA`) passes ≥4.5:1 on **both** `surface` and `fill`.
   - Verify no RIR `3` (`#FACC15`) text appears directly on light backgrounds.
   - Verify dark mode `primary` (`#34D399`) with `onPrimary` (`#05291B`) passes ≥4.5:1 across all buttons and pills.
