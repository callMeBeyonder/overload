# Visual UI/UX design teardown — popular lifting apps vs Overload

Scope: **visual design only** — layout, typography, colour, components,
density, imagery, motion. (Progression logic was covered in
`docs/competitor-ui-analysis.md` and `docs/autoprogression.md`; Overload's
logic is assumed correct here, per owner direction.)

Evidence: official product screenshots inspected directly (MacroFactor
dark logger + light program views, Alpha Progression logger/charts/
exercise pages, Hevy logging + routines home), official help docs for
Strong/Boostcamp/Fitbod/RP/JEFIT patterns, and Overload's own device
screenshots (`build/visual_check/`). Researched Dec 2026.

---

## 1. MacroFactor Workouts — "the spreadsheet, perfected"

**Dark logging screen (their signature surface):**
- True-black canvas; the UI is monochrome — greys for chrome, white type,
  and colour reserved *only* for semantics (RIR dots) and imagery.
- Top dual timers (duration left, rest right) in tabular numerals.
- **Exercise video thumbnail carousel** directly under the timers —
  form reference without leaving the logging screen.
- Pill action bar (Info / Warm Up / Swap / Note) in dark grey.
- Set table: circled set numbers, muted "Auto" target text
  ("171 lbs × 4+"), filled pill inputs, square outline checkboxes, and a
  **white focus ring** on the active cell.
- **Custom numeric keypad** replaces the system keyboard: oversized
  digits, RIR / F(failure) / P(partial) side keys, and a giant white
  check button. Logging speed is a hardware problem they've solved in UI.
- RIR row of six saturated dots (red→orange→yellow→green→blue) sits
  between table and keypad.

**Light program/planning screens:** white canvas, black semibold type,
blue used only for data (anatomical muscle diagrams, "Set Levels" body
map shaded by weekly sets). Horizontal week cards with per-set RIR dots;
muscle-group tags as grey chips under exercise names; gym-profile pill;
bottom tab bar with a central **+** button.

**Character:** clinical, dense, expert. Density is high (all sets visible
at once) but hierarchy is strict: timers → exercise → table → keypad.
Nothing decorative competes with the inputs.

## 2. Alpha Progression — "dark, blue, data-forward"

**Logger:** near-black background; exercise name and all links in bright
blue; set rows as editable pills (KG / REPS / 10RM columns — estimated
10RM shown per set, tinted blue on the active row); active row flooded
with dark-blue tint + target icon; green circular check per completed
set; a compact **previous-workout mini table** embedded under the sets;
warm-up sets summarised as a single muted chip; rest timer is a floating
dark button bottom-centre.

**Exercise page:** full-bleed photo (top half of screen), segmented
Info / Instructions / History tabs, then Setup/Execution bullets on black.
Photography does the teaching; type stays minimal.

**Charts:** stacked cards, one hue per card (blue bars, green line, blue
bodyweight), coloured card titles, metric chip top-right, and **axes
reduced to min/max labels only** — maximum data-ink, zero gridline noise.

**Character:** gamer-dark with saturated data colour. Every chart is a
bold object; the logger is a dense table with the answer (10RM) always
visible next to the input.

## 3. Hevy — "friendly, colourful, social"

**Logger (light-first):** white canvas, blue primary actions. Completed
sets flood the **entire row green** (status you can read from arm's
length); PREVIOUS column in muted green-grey; KG/REPS/RPE columns with
RPE as a small pill; exercise notes with emoji; rest line under the
exercise; and a **giant rest countdown** (01:03) anchored at the bottom
with −15/+15/Skip — time is the biggest type on screen while resting.

**Routines home:** "Quick Start" section, tonal Start Empty Workout row,
folder metaphor (routines grouped in named folders with a bottom-sheet
folder picker), routine cards with bold title + wrapped exercise list +
full-width blue "Start Routine" button; 4-tab bar.

**Character:** energetic consumer app. Colour is used for *status and
delight* (green rows, PR pops, share cards), type is friendly/geometric,
emoji in notes is a feature, not an accident.

## 4. Strong — "the notebook, perfected"

Brand mark is the tell: navy rounded square, white bar, bright-blue
plates — flat geometric, zero texture. The app matches: white/black
minimalism, blue accents, very large tap targets, previous values
**prefilled into the fields themselves** (the fastest loop in the class:
open → edit → check → rest starts). No coaching chrome, no imagery, no
gamification. Reviews converge on "clean, fast, consistent" and
"easy even when exhausted mid-workout." Visual lesson: restraint *is*
the brand — every pixel that isn't the next input is removed.

## 5. Boostcamp / Fitbod / RP / JEFIT / NTC (documented patterns)

- **Boostcamp:** bold, high-contrast program-first UI; RPE picker with
  plain-language hints ("Could do 2 more reps"); live PR badges as
  momentary colour pops; Weekly Report recap card. Visual signature is
  *celebration at the moment of achievement*.
- **Fitbod:** the recovery heat map — a body figure shaded by muscle
  recovery % — is both a data viz and the home screen's centre of gravity.
  Generated workouts arrive as clean stacked cards with swap affordances.
- **RP Hypertrophy:** clinical, volume-forward; landmarks visualised as
  bars/ranges per muscle with feedback prompts. Less polished than
  MacroFactor, more structured than Hevy.
- **JEFIT:** densest, oldest UI of the set (power-user tables, deep stats
  pages behind Elite). Proof that data depth retains users through dated
  visuals — and a warning about letting density become clutter.
- **Nike Training Club:** the consumer pole — full-bleed photography,
  oversized editorial typography, video-first workout player with timed
  cues. Beautiful, but content-led; Gymshark Training's shutdown is the
  cautionary tale for this end of the spectrum.

## 6. The shared 2026 workout-app visual language

Across all of them, five patterns repeat:

1. **Dark-first logging screens** (MF, Alpha; Hevy light but status-coloured)
   — screens are designed for gym lighting and battery, marketing pages
   often show the opposite mode.
2. **Monochrome chrome + single accent + semantic colour only where it
   means something** (RIR dots everywhere; Hevy's green completion flood
   is the loudest exception).
3. **Previous performance always visible at the point of logging** —
   column (MF), prefill (Strong), tab (Hevy), inset table (Alpha).
4. **Rest time as the biggest numeral on screen** while resting
   (Hevy's 01:03, MF's header timer, Alpha's floating button).
5. **Tables over cards for sets**: rows with columns (set #, previous,
   kg, reps, effort, check) beat one-card-per-set for logging speed;
   cards are reserved for programs, summaries and charts.

## 7. Overload's current visuals vs the field

**Already aligned:** bordered precision cards, tabular targets, RIR dot
semantics, docked bottom nav, minimal chart axes (post-refinement),
dark mode as a first-class citizen, 48dp steppers.

**Visual gaps (UI only, no logic changes):**

- **P0 · Previous performance is buried.** Competitors put it *in* the
  row/field. Overload shows targets prominently and last-time only as a
  caption. Fix: a muted "Last: 40 × 8 @RIR2" line in the set-table header
  or under the target row (data already fetched via `lastSetsProvider`).
- **P0 · No imagery at point of logging.** MF's video strip and Alpha's
  photos give instant form context. Overload's focus strip is text-only
  tiles. Fix without licensing: muscle-group glyph tiles (existing
  Phosphor tiles tinted per muscleGroup) in the strip and library rows.
- **P0 · Rest numerals too small.** Hevy/MF make remaining rest the
  largest type on screen. Overload's docked rest panel is compact;
  bump the countdown to display scale.
- **P1 · Completed-state coding.** Hevy floods completed rows green;
  MF uses checkboxes only. Overload sits between (check + tint on the
  active row). A subtle completed-row tint (primaryContainer at low
  alpha) matches the field without Hevy's colour noise.
- **P1 · No custom keypad.** MF's giant-digit keypad with RIR/F/P side
  keys is the fastest numeric entry pattern in the class. Overload's
  steppers are thumb-friendly but slow for big jumps; the readout-tap
  sheet could adopt MF's keypad layout (visual only, same callbacks).
- **P1 · Recovery visualisation.** Fitbod's heat map is the single most
  copied visual in the category now. Overload has `muscleGroup` +
  history; a simple per-muscle "last trained / weekly sets" bar strip on
  Today gets 80% of the value with none of the model.
- **P2 · Achievement surface.** Alpha/Boostcamp/Hevy all make PRs,
  streaks and weekly recaps *visible objects* (badges, boards, report
  cards). Overload's PRs exist but live in a chart tab. A Today weekly
  recap card is packaging, not new data.

**Deliberately not copying:** Hevy's full-row green flood (contrast +
colour-noise risk), Alpha's per-chart rainbow hues (Overload's
single-hue discipline reads more premium), MF's density for novices
(Overload's one-set focus is a feature mid-workout), NTC photography
(content spend), social chrome of any kind.

## Sources

- Screenshots inspected: MacroFactor dark logger + light program views
  (macrofactor.com marketing assets), Alpha Progression logger/charts/
  exercise pages (alphaprogression.com mockups), Hevy logging + routines
  home (hevyapp.com feature pages), Strong brand assets + store listing.
- Official docs: MacroFactor help center (articles 305/310/372/373/385/392),
  Hevy feature pages (Log & Track, Gym Progress), Boostcamp features,
  Fitbod algorithm/insights articles, Alpha Progression guide/fact sheet.
- Companion docs: `docs/competitor-ui-analysis.md` (functional teardown),
  `docs/ui-improvement-brief.md` (Overload design system).
