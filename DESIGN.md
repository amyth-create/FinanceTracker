# Finance Tracker — design system ("Statement")

> Personal finance, Android (XML views). The app reads like a printed bank statement:
> paper, ink, a serif for words, a mono for figures, rules instead of boxes.

This file is the source of truth for how the app looks. It follows the
[open-design](https://github.com/nexu-io/open-design) `DESIGN.md` layout so a design agent or a
collaborator can pick it up. The direction was chosen from four explored with open-design's
workflow; the interactive reference for Home and Reports is `design/prototype/statement.html`.

| What | Where |
|---|---|
| Interactive reference (Home, Reports) | `design/prototype/statement.html` |
| Palette (edit this) | `design/palettes/paper.json` |
| Apply / check the palette | `python3 design/apply_palette.py paper` · `--check` |
| Colours, generated | `app/src/main/res/values/colors.xml`, `values-night/colors.xml` |
| Type, rule and component styles | `app/src/main/res/values/themes.xml` |
| Fonts | `app/src/main/res/font/` |
| Charts | `ui/common/InkCharts.kt`, `DayStripView.kt`, `SankeyView.kt` |
| Real renders, no emulator | `./gradlew testDebugUnitTest --tests '*ScreenshotTest*'` → `app/build/screenshots/` |

## 1. Visual theme & atmosphere

- **A statement, not a dashboard.** Each screen has a masthead, one large figure, and the
  evidence for it set out in ruled lines underneath.
- **Rules, not boxes.** Structure comes from lines: a double rule under a masthead, a solid rule
  under a heading and above a total, a dotted rule between rows. Cards are the exception.
- **Words in serif, figures in mono.** Names, headings and sentences are Instrument Serif;
  every amount, date and label is IBM Plex Mono so columns line up.
- **It writes sentences.** What the app noticed is said in prose with the figures underlined and
  the point in coloured italics ("…, *11% above* November."), not shown as stat tiles.
- **Ink only.** There is no brand colour. Red and green are ink colours with one meaning each.

## 2. Colour palette & roles

Colours are data: `design/palettes/paper.json` holds about twenty per theme and
`apply_palette.py` derives the rest, checks contrast (4.5:1 text, 3:1 UI) and writes both
`colors.xml` files. Dark mode is the same design printed white-on-black.

| Token | Light | Dark | Role |
|---|---|---|---|
| `bg` | `#F3EEE3` | `#161412` | Paper |
| `bg_card` | `#F8F4EB` | `#1E1B18` | Dialogs, sheets |
| `bg_elevated` / `bg_hover` | `#E9E2D4` / `#DDD5C4` | `#2A2622` / `#37322C` | Pressed states |
| `ink` / `on_ink` | `#1A1814` / `#F3EEE3` | `#EFE8D8` / `#161412` | Rules, bars, the selected tab, buttons |
| `accent`, `accent_ink` | = `ink` | = `ink` | Kept so components have one name for "the filled thing" |
| `income` | `#1F6B45` | `#7FCB9F` | Money in, good change, "saved" |
| `expense` | `#B8331A` | `#F0755C` | Bad change, overspent, a selected bar, averages and projections on charts |
| `text_primary` / `text_secondary` / `text_muted` | `#1A1814` / `#4A453C` / `#676053` | `#EFE8D8` / `#BDB5A5` / `#958D7F` | |
| `text_faint` | `#B9B1A2` | `#4D473F` | Placeholders, rank numerals |
| `border_light` | ink 36% | paper 34% | Dotted rules and leaders |
| `border` / `grid` | ink 18% / 14% | paper 16% / 12% | Quiet hairlines, chart gridlines |

Rules:

- Spending itself is **not** red. An amount is ink; red is for a change in the wrong direction.
- Category colours and emoji are user data. They show where you choose them (the Add screen,
  Categories) and are left out of statements, where the name is enough.

## 3. Typography

Two families, five files, subset to Latin plus symbols (about 210 KB).

| Style | Face | Size | Use |
|---|---|---|---|
| `Text.Masthead` | Instrument Serif Italic | 66sp, −0.02 | The month on Home; "Reports" |
| `Text.ScreenTitle` | Instrument Serif Italic | 46sp | Other screen titles |
| `Text.Hero.Large` / `Text.Hero` | Instrument Serif | 74 / 60sp, −0.03 | The one big figure. Decimals and currency at about half size (`heroAmount`) |
| `Text.Section` | Instrument Serif Italic | 30sp | Section headings, over a rule |
| `Text.Prose` / `Text.Note` | Instrument Serif | 22 / 19sp | Sentences (`Prose` builder) |
| `Text.Name` | Instrument Serif | 20sp | A category, payee or note in a row |
| `Text` / `Text.Body` | IBM Plex Mono 400 | 13sp | Ledger lines |
| `Text.Amount`, `Text.BodyBold` | IBM Plex Mono 500 | 13sp | Figures in rows |
| `Text.Overline` | IBM Plex Mono 500, caps | 10sp, +0.16 | Labels above figures, column heads |
| `Text.Caption` / `Text.Muted` / `Text.Label` | IBM Plex Mono 400 | 11 / 11 / 10sp | |
| `Text.Link`, `Text.Step` | IBM Plex Mono | 10 / 11sp | "REPORTS →", "← November" |

- No bold. Emphasis is size, italics, or the mono's 500/600 weight for totals.
- Set fonts with `android:fontFamily` only. AppCompat prefers the app-namespace `fontFamily`,
  so putting that on the theme overrides every text style.
- Italic styles carry 6dp end padding; without it the last letter's overhang is clipped.
- Figures in ledgers and tables are printed without the currency sign (`Formatters.formatPlain`);
  the big figure and sentences keep it.

## 4. Components

- **Masthead** (`PeriodPickerView`): month as headline with a small year and two underlined step
  links. `app:compact="true"` gives the one-line form used under another headline.
- **Ledger line** (`item_stat_tile` + `ItemStatTileBinding.set`): label, dotted leader, figure.
  `strong` for totals; a solid `Rule` above a total, a `Rule.Double` above a grand total.
- **Section** (`SectionRow` + `Rule`): italic heading left, caps link or note right, rule below.
- **Row** (`item_transaction`, `item_simple_row`, `item_rank`, `item_due`): name in serif, detail
  in small mono, figure right, `DottedLineView` beneath.
- **Table row** (`item_category_row`): name, this period, comparison, change, then a 3dp ink
  bar as long as its share of the largest.
- **Tabs** (`SegmentedControl`): caps labels on a rule; the chosen one is an ink block.
- **Stamp**: bordered caps label, rotated 2 degrees ("SAVED 52% OF INCOME").
- **Buttons**: `PrimaryButton` is an ink rectangle with caps mono; `GhostButton` its outline.
  The FAB is an ink disc; on Home it is the "+ ENTRY" pill (`ExtFab`).
- **Chips** (`FilterChip`): ink-outlined boxes, filled with ink when chosen.
- **Inputs** (`Input`): a line to write on that thickens on focus.
- **Bottom navigation**: four words in caps; an ink bar hangs from the double rule over the
  current one (`drawable/nav_item_bg`).
- **List screens** (Activity, Planned): the masthead sits in an `AppBarLayout` and scrolls away
  with the list; on Activity the filter tabs stay pinned. Groups inside a list are headed by
  `item_date_header` (caps label, total, rule).
- **Checklist row** (`item_planned`): the day in a box on the left, a box to tick on the right;
  paid items are struck through.
- **Form** (New entry, dialogs): caps label, then a line to write on. The amount is the big
  serif figure with the currency after it.
- **Box** (`Card`): a ruled rectangle. Not used on any screen now; kept for the rare case.

## 5. Charts

All charts are drawn by the app (`InkCharts.kt`); there is no chart library.

- **Bars** (`InkBarChartView`): outlined; hatched for "the others", solid ink for the one in
  question, red when tapped. An average is a dotted red line behind the bars. Pairs are
  outlined (in) beside solid (out).
- **Lines** (`InkLineChartView`): solid ink; the comparison is dotted, a projection is dashed
  red. Running totals are drawn as steps because money moves in jumps.
- **Day strip** (`DayStripView`): one bar per day on a square-root scale, with a marker for today.
- **Flow** (`SankeyView`): ink ribbons; what was kept is the one green band.
- Labels get a paper-coloured halo so a line behind them never strikes them through.

## 6. Layout

22dp side margins. 34dp above a section heading. Rows are 10dp above and below their text.
Left-aligned throughout; figures right-aligned in their column.

## 7. Motion

Unchanged in spirit (`ui/common/Anim.kt`): figures count up, bars grow, lines draw left to
right, lists stagger in; 180 / 320 / 600 ms with deceleration, all following the system
animator scale.

## 8. Iconography

Words do the work. The few icons that remain (settings, back, search, add, delete, edit) are
[Phosphor](https://phosphoricons.com) regular, filled with `text_primary`.

## 9. Do not reintroduce

- Cards with rounded corners, shadows, gradients, coloured tiles.
- An accent colour; red or green used for decoration.
- Stat tiles in a grid: say it in a ledger line or a sentence.
- Emoji or category colours inside statements.
- `textStyle="bold"`, a third typeface, hard-coded hex values in layouts or Kotlin.

## Status

Every screen is drawn to this design: Home, Activity, Reports (three tabs), Planned, New entry,
Settings, Categories, the category sheet and the dialogs. Only Home and Reports have an HTML
reference; the others were designed directly in the layouts and checked with `ScreenshotTest`.
The date picker and popup menus are the system's, tinted to match.

## Assets & licences

| Asset | Licence | Text |
|---|---|---|
| Instrument Serif (subset) | SIL OFL 1.1 | `docs/licenses/InstrumentSerif-OFL.txt` |
| IBM Plex Mono (subset) | SIL OFL 1.1 | `docs/licenses/IBMPlexMono-OFL.txt` |
| Phosphor Icons | MIT | `docs/licenses/PhosphorIcons-MIT.txt` |
