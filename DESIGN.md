# Finance Tracker — design system ("Aura")

> Personal finance, Android (XML views) and iPhone (SwiftUI). A black page with soft colour
> glowing behind glass: the month is a ring, each category has its own colour, and one
> typeface carries everything.

This file is the source of truth for how the app looks. It follows the
[open-design](https://github.com/nexu-io/open-design) `DESIGN.md` layout so a design agent or a
collaborator can pick it up. Aura is one of four directions explored with open-design's
workflow (Statement, Cockpit, Blocks, Aura); the interactive reference for Home is
`design/prototype/aura.html`.

| What | Where |
|---|---|
| Interactive reference (Home) | `design/prototype/aura.html` |
| Palette (edit this) | `design/palettes/aura.json` |
| Apply / check the palette | `python3 design/apply_palette.py aura` · `--check` |
| Colours, generated | `app/src/main/res/values/colors.xml` |
| Type and component styles | `app/src/main/res/values/themes.xml` |
| Fonts | `app/src/main/res/font/` |
| Glow, ring, charts | `ui/common/AuraGlowView.kt`, `RingChartView.kt`, `Charts.kt`, `SankeyView.kt` |
| Real renders, no emulator | `./gradlew testDebugUnitTest --tests '*ScreenshotTest*'` → `app/build/screenshots/` |
| iPhone | `ios/FinanceTracker/Design/` (`Theme.swift`, `Components.swift`, `Charts.swift`) |

## 1. Visual theme & atmosphere

- **Black, lit from behind.** The page is pure black (`#000000`). Three large, soft lights
  (teal top-left, blue right, coral lower middle) sit behind the top of a screen and scroll
  away with it; further down the page is plain black.
- **Glass on top.** Everything sits on glass: a 6% white fill with a 12% white hairline and
  24dp corners. Glass picks up whatever light is behind it, so cards near the top are tinted
  and cards further down are near-black.
- **The month is a ring.** A screen leads with one shape that holds its one big figure:
  the ring on Home and Reports, a glass hero card elsewhere.
- **Colour belongs to the data.** Categories keep the colour the user gave them: in the ring,
  on chips, behind their emoji, in the flow diagram. Mint means money in or good news, coral
  means a change in the wrong direction. The interface itself is white on black.
- **One theme.** There is no light version; the app is dark whatever the system setting.

## 2. Colour palette & roles

Colours are data: `design/palettes/aura.json` holds about twenty and `apply_palette.py`
derives the rest (glass, borders, tints), checks contrast (4.5:1 text, 3:1 UI) and writes
`colors.xml`.

| Token | Value | Role |
|---|---|---|
| `bg` | `#000000` | The page |
| `bg_card` / `bg_elevated` | `#12151D` / `#1C2030` | Opaque surfaces: dialogs, sheets, menus, snackbars |
| `glass` / `glass_strong` | white 6% / 14% | A card; a selected or pressed thing |
| `glass_border` / `divider` | white 12% / 7% | The edge of glass; the line between rows |
| `nav_bg` | `#1B1E26` | The floating navigation (opaque, see §4) |
| `accent` / `on_accent` | `#5DE6B5` / `#04110D` | Controls, links in dialogs, the tick on a paid plan |
| `accent_start` → `accent_end` | `#19D3B5` → `#2D5BFF` | The gradient: the add button, Save, the bar or line in question |
| `glow_teal` / `glow_blue` / `glow_coral` | `#10C7AE` / `#2D5BFF` / `#FF8A5B` | The three lights |
| `income` | `#5DE6B5` | Money in, good change, "saved" |
| `expense` / `expense_ink` | `#FF8A5B` / `#FFB08F` | Bad change, an average or projection on a chart; the same as text |
| `danger` | `#FF5C7A` | Delete |
| `text_primary` / `text_secondary` / `text_muted` / `text_faint` | `#F4F6FA` / `#B9BFCC` / `#8E96A8` / `#5C6373` | |
| `series_rest` / `series_prev` / `track` | white 16% / 45% / 8% | The other months; a comparison line; the track under a ring or bar |

Rules:

- Spending itself is **not** coral. An amount is white; coral is for a change in the wrong
  direction, and mint for one in the right direction or for money in.
- A tint multiplies with what it tints. `tile_bg` and `pill_bg` are white shapes that are
  always used with `backgroundTint`; tinting a translucent shape gives almost nothing.
- Glass only works over the page. Anything that floats over other content (dialog, sheet,
  menu, navigation) is an opaque surface, because Android views cannot blur what is behind them.

## 3. Typography

One family, Outfit, in four weights (about 300 KB, unsubset).

| Style | Weight | Size | Use |
|---|---|---|---|
| `Text.Hero` | Light 300 | 50sp, −0.03 | The one big figure. Decimals and currency at about half size (`heroAmount`) |
| `Text.Title` | Medium 500 | 23sp, −0.01 | The title in a screen's header: "December 2026", "Reports" |
| `Text.Greeting` | Regular | 13sp | The line above a title |
| `Text.Headline` | Regular | 21sp | The sentence in a card: "On pace for 2.137,39 €" |
| `Text.Stat` / `.Small` | Regular | 24 / 17sp | A figure in a card |
| `Text.Section` | Medium | 17sp | A heading above a card |
| `Text.Name` / `Text.Sub` | Medium / Regular | 15 / 12.5sp | A row: its name and the line under it |
| `Text.Amount` | Regular, tabular | 16sp | A figure in a row |
| `Text.Note` | Regular | 15sp, 1.25 line | A finding written as a sentence (`Prose` builder) |
| `Text.Overline` | Regular, caps | 11sp, +0.14 | The label inside a hero |
| `Text.CardLabel` / `Text.Caption` / `Text.Muted` / `Text.Label` | Regular | 13 / 12 / 12 / 11sp | |
| `Text.Pill` | Regular | 12sp | A rounded tag: "48% of income spent" |

- The big figures are Light so they read as large and calm, not heavy. Nothing is bold;
  emphasis is Medium, size, or colour.
- Set fonts with `android:fontFamily` only. AppCompat prefers the app-namespace `fontFamily`,
  so putting that on the theme overrides every text style.
- Figures in tables are printed without the currency sign (`Formatters.formatPlain`); rows,
  heroes and sentences keep it. Columns of figures use tabular numerals (`tnum`).
- Sentences are quiet (`text_secondary`) with the figures set in `text_primary` Medium and
  the point in mint or coral.

## 4. Components

- **Glow** (`AuraGlowView`): first child of a screen's `FrameLayout`, 700dp tall. On Home and
  Reports it is inside the scrolling content; on the other screens it is fixed behind the
  list at `app:strength="0.7"`. On iPhone (`AuraGlow`) it is three blurred circles, fixed behind
  every screen so it runs under the status bar.
- **Header**: greeting or a count in `Text.Greeting`, the title in `Text.Title`, and on the
  right a glass capsule (`HeaderPill`) holding the screen's icon buttons. Detail screens
  start with a round glass back button (`IconButton.Glass`).
- **Ring** (`RingChartView`): 22dp band on a faint track, starting at twelve o'clock; a
  196dp centre holds the overline, the figure and a pill. On Home the segments are shares of
  income, so the empty part is what is left; on Reports they are shares of the total.
  Tapping a segment selects it and dims the rest; tapping the centre clears it.
- **Chips** (`item_ring_chip`): one per category under the ring: dot, short name, share.
- **Card** (`Card`): glass, 16dp padding. `Card.List` holds rows, which bring their own
  padding so a press reaches the card's edge.
- **Section** (`SectionRow`): heading left, link (`Text.Link`) or note right, card below.
- **Row** (`item_transaction`, `item_simple_row`): emoji in a 42dp circle tinted with the
  category's colour, name, a line under it, figure right, a 1dp divider between rows.
- **Grouped rows**: in a `RecyclerView` a run of rows is one card cut into slices
  (`View.groupBackground(first, last)` with `card_top` / `card_mid` / `card_bottom` /
  `card_single`). Groups are headed by `item_date_header`.
- **Line in a card** (`item_stat_tile` + `ItemStatTileBinding.set`): label left, figure right,
  optional colour dot. **Small stat card** (`item_stat_card`): a label over a figure, three in a row.
- **Table row** (`item_category_row`): dot, name, this period, comparison, change, then a 4dp
  round-ended bar in the category's colour.
- **Tabs** (`SegmentedControl`): labels in a glass capsule; a brighter capsule slides to the
  chosen one. **Period** (`PeriodPickerView`): ‹ label › in a glass capsule.
- **Pill** (`Text.Pill`): a tag. `tintPill(colour)` makes it mint or coral when it carries a verdict.
- **Buttons**: `PrimaryButton` is the gradient capsule (Save); `GhostButton` is a glass capsule.
- **Chips** (`FilterChip`): glass capsules; the chosen one is brighter with a white edge.
- **Inputs** (`Input`): a glass field with 16dp corners; its edge turns mint on focus.
- **Navigation**: a floating bar (14dp from the edges, 28dp corners, 68dp tall) with four
  tabs, icon over label, and the round gradient add button raised in the middle. It adds an
  entry from any tab. Screens end with `@dimen/nav_clearance` of padding so the last card
  clears it. On iPhone the bar is real glass (`.ultraThinMaterial`), since SwiftUI can blur
  what is behind it.
- **Checklist row** (`item_planned`): the day in a circle on the left, a circle to tick on
  the right; paid items are dimmed and struck through.
- **Dialogs and sheets**: `bg_card`, 28dp corners, a hairline edge; buttons are mint text.

## 5. Charts

All charts are drawn by the app; there is no chart library.

- **Ring** (`RingChartView`): see §4. Each segment has a soft glow of its own colour.
- **Bars** (`BarChartView`): rounded tops. The one in question takes the gradient, the others
  are quiet white, a tapped one is coral. An average is a dotted coral line. Pairs are mint
  (in) beside coral (out), dimmed for the other months.
- **Lines** (`LineChartView`): a 3dp round-capped stroke in a left-to-right gradient
  (teal to blue, or teal to coral with `warm` for spending) over a faint wash; the comparison
  is dotted white, a projection is dotted coral, and now is a white dot with a halo. Running
  totals are drawn as steps because money moves in jumps. `bare` makes it a sparkline
  (the forecast on Home).
- **Flow** (`SankeyView`): each ribbon is a soft band in the colour of what it pays for; what
  was kept is mint.
- Labels that a line can cross get a dark halo so they are never struck through.
- A paint's alpha multiplies with its shader: make the paint opaque before setting a gradient
  (`Paint.shade`).

## 6. Layout

16dp side margins for cards, 20dp for the header text. 10dp between cards, 22dp above a
section heading. Rows are 12dp above and below their text. Heroes are centred; lists are
left-aligned with figures right-aligned.

## 7. Motion

`ui/common/Anim.kt`: figures count up, the ring sweeps round, bars grow, lines draw left to
right, lists stagger in; 180 / 320 / 600 ms with deceleration, all following the system
animator scale.

## 8. Iconography

[Phosphor](https://phosphoricons.com) icons, filled with `text_primary`: regular weight
everywhere, the filled house for Home in the navigation. Emoji are user data and always sit
in a tinted circle.

## 9. Do not reintroduce

- A light theme, paper colours, serif or monospaced type, ruled lines, dotted leaders.
- Square corners, drop shadows, opaque grey cards on the page.
- A second accent; mint or coral used for decoration; spending printed in coral.
- Translucent surfaces floating over content (they need a blur Android views do not have).
- `textStyle="bold"`, a second typeface, hard-coded hex values in layouts or Kotlin.

## Status

Every screen is drawn to this design: Home, Activity, Reports (three tabs), Planned, New entry,
Settings, Categories, the category sheet and the dialogs. Only Home has an HTML reference; the
others were designed directly in the layouts and checked with `ScreenshotTest`. The date
picker and popup menus are the system's, tinted to match.

## Assets & licences

| Asset | Licence | Text |
|---|---|---|
| Outfit | SIL OFL 1.1 | `docs/licenses/Outfit-OFL.txt` |
| Phosphor Icons | MIT | `docs/licenses/PhosphorIcons-MIT.txt` |
