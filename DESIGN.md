# Finance Tracker — design system

> Category: Fintech · personal finance, Android (XML views, Material Components)
> Quiet neutral canvas, near-black ink, one accent colour, flat surfaces, billboard numbers.

This file is the single source of truth for how the app looks. It follows the
[open-design](https://github.com/nexu-io/open-design) `DESIGN.md` layout so any design agent or
collaborator can pick it up. It was produced with open-design's `redesign-skill` workflow
(scan → diagnose → fix), with palettes derived from its bundled fintech design systems and gated
by its `craft/` rules (`color`, `typography`, `anti-ai-slop`, `state-coverage`).

| What | Where |
|---|---|
| Palettes (edit these) | `design/palettes/*.json` |
| Apply / check a palette | `python3 design/apply_palette.py <name>` · `--list` · `--check` |
| Colour tokens, generated | `app/src/main/res/values/colors.xml`, `values-night/colors.xml` |
| Type, component and nav styles | `app/src/main/res/values/themes.xml` |
| Radii, spacing | `app/src/main/res/values/dimens.xml` |
| Fonts | `app/src/main/res/font/` |
| Visual reference (HTML, light + dark) | `design/prototype/index.html`, `design/prototype/tokens.css` |
| Real renders of the app, no emulator | `./gradlew testDebugUnitTest --tests '*ScreenshotTest*'` → `app/build/screenshots/` |
| Latest renders | `docs/screenshots/redesign_light.png`, `docs/screenshots/redesign_dark.png` |

## 1. Visual theme & atmosphere

A ledger, not a dashboard template. The previous look (indigo accent, purple gradient hero,
four identical stat tiles, emoji empty states) matched open-design's list of AI-default tells
almost item for item. The replacement:

- **The number is the design.** Each screen has one billboard figure in the display face,
  set straight on the canvas. No hero card, no gradient.
- **One accent, rationed.** The accent appears as a *fill* at most twice per screen (selected tab
  pill + the primary action). Everything else selected is ink.
- **Flat.** Depth comes from a 1dp ring and the step from canvas to card, never from shadow.
- **Colour means something.** Green/red are reserved for money in/out and good/bad deltas.
  Volume charts are neutral with the current period in ink.

## 2. Colour palette & roles

Colours are data. Each palette is one file in `design/palettes/`, holding about twenty
hand-picked colours per theme; `design/apply_palette.py` derives the rest (tints, borders,
gridlines), checks contrast and writes both `colors.xml` files plus the prototype's
`tokens.css`. It refuses to write a palette that fails the gate (4.5:1 text, 3:1 UI).
Layouts and Kotlin only ever use the token names below, so switching palette changes no code.

| Palette | Derived from (open-design) | Accent | Character |
|---|---|---|---|
| **`cobalt`** (applied) | `design-systems/coinbase` | `#0052FF`, white label | Cool neutrals. Accent is clearly separate from income green |
| `amber` | `design-systems/binance` | `#F0B90B`, near-black label | Neutral greys, loudest accent |
| `lime` | `design-systems/wise` | `#9FE870`, dark-green label | Warm green-tinted neutrals. Accent and income share a hue |

Side-by-side renders of all three: `docs/screenshots/palettes.png`.

Token roles (identical names in light and dark; values are in the palette file):

| Token | Role |
|---|---|
| `bg` | Canvas |
| `bg_card` | Cards, sheets, bottom bar, inputs |
| `bg_elevated` | Tracks, pills, icon tiles |
| `bg_hover` | Ripples / pressed |
| `accent` | **Fill only**: FAB, primary button, selected-tab pill |
| `on_accent` | Text/icon on `accent` |
| `accent_ink` | The accent as text, line or icon on a surface |
| `accent_dim` | Selected chip, "saved" pill |
| `ink` / `on_ink` | Neutral selected fill (segmented control, current bar) |
| `income` | Money in, good delta |
| `expense` | Money out *when flagged*, bad delta, destructive |
| `warning` / `info` | Reserved; currently unused |
| `text_primary` / `text_secondary` | Body / captions and axis labels |
| `text_muted` | Labels, hints. The lightest grey that still passes 4.5:1 on every surface |
| `text_faint` | Placeholder digits only; never for information |
| `border` / `border_light` / `grid` | Derived: ink (light) or white (dark) at 12/20/8% and 9/15/6% |
| `series_prev` / `series_rest` | Comparison line / non-current bars |
| `launcher_*` | Launcher icon; light file only so it ignores the system theme |

Rules:

- `accent` is a fill. Whether it also reads as text depends on the palette (cobalt does, lime
  and amber do not), so text, lines and icons always use `accent_ink`.
- Category colours are user data (stored per category). They colour that category's tile,
  bar and chart segment and nothing else.
- One grey family per palette. All neutrals share one tint; do not mix warm and cool greys or
  use a pure `#000`/`#FFF` text colour.
- A new palette must keep `income` and `expense` recognisably green and red, and should keep
  the accent away from both hues.

## 3. Typography

Two typefaces, both bundled (subset to Latin + symbols, ~335 KB total).

| Role | Style | Face | Size | Tracking | Notes |
|---|---|---|---|---|---|
| Billboard | `Text.Hero.Large` | Bricolage Grotesque 800 | 52sp (auto-shrinks to 30) | −0.03 | Home net figure only |
| Hero | `Text.Hero` | Bricolage Grotesque 800 | 40sp | −0.03 | One per report card |
| Screen title | `Text.ScreenTitle` | Bricolage Grotesque 800 | 28sp | −0.02 | |
| Stat | `Text.Stat` | Inter 600 | 20sp (17 in cells) | −0.01 | |
| Section | `Text.Section` | Inter 600 | 15sp | 0 | Card headings, sentence case |
| Body / emphasis | `Text.Body` / `Text.BodyBold` | Inter 500 / 600 | 14sp | 0 | |
| Caption / muted | `Text.Caption` / `Text.Muted` | Inter 500 | 12sp | +0.01 | |
| Overline | `Text.Overline` | Inter 600, caps | 11sp | +0.08 | Caps always tracked ≥ 0.06 |
| Link | `Text.Link` | Inter 600 | 12sp | +0.01 | Ink + chevron |

- Two Inter weights only: **500 reads, 600 emphasises**. No 700. Do not use
  `android:textStyle="bold"`; it fake-bolds a single-weight file.
- `fontFeatureSettings="tnum"` is on every `Text.*` style, so amounts align in columns and do
  not jitter while counting up.
- Sentence case everywhere except overlines.
- Set fonts with `android:fontFamily` only (styles and inline). AppCompat prefers the
  app-namespace `fontFamily`, so putting that on the theme silently overrides every text style.

## 4. Components

- **Card** (`@style/Card`, `card_bg`): `bg_card`, 24dp radius, 1dp `border` ring, 18dp padding.
  `Card.Flush` + `@style/Cell` + `@style/Hairline` builds a divided card (Home ledger and
  insights). Prefer one divided card to a grid of small look-alike cards.
- **Primary button** (`PrimaryButton`): accent pill, `on_accent` label, 56dp tall. One per screen.
- **Ghost button** (`GhostButton`): pill outline in `border_light`, ink label.
- **FAB** (`Fab`, applied by theme): accent circle, 3dp elevation (the only elevation in the app).
- **Icon button** (`IconButton`): 40dp circle, `bg_card` + ring.
- **Segmented control** (`SegmentedControl`): `bg_elevated` pill track, sliding `ink` pill,
  `on_ink` label. Selection is ink, not accent.
- **Chip** (`FilterChip`, also the theme default): unselected `bg_card` + `border_light`;
  selected `accent_dim` fill, `accent_ink` label, no stroke.
- **Input** (`Input`, `input_bg`): `bg_card`, 14dp radius, 1dp `border_light`; focus = 2dp ink.
- **Bottom navigation**: outline icon idle, filled icon on an accent pill when selected
  (`NavIndicator`, `ic_nav_*` selectors), label ink 600.
- **Ratio bar** (`RatioBarView`): `bg_elevated` track, ink fill by default; category colour in
  category rows; `expense` only when the thing measured is over its limit.
- **Empty state** (`EmptyIcon`): a 56dp tile with a monoline icon, one line of what is
  missing, one line of what to do. No emoji.
- **Period picker**: left-aligned label with both steppers on the right.

Radii step down with nesting: card 24 → inner 14 → tile 12; controls are full pills.

## 5. Layout

- 20dp screen padding, 12dp between cards, 24dp between sections, 8dp base unit.
- Left-aligned by default. Centre only single-purpose controls (dialog title bars).
- Hairlines (`border`) separate rows inside a card; cards are separated by space, not lines.

## 6. Depth & elevation

Ring only. No drop shadows on cards, sheets, the bottom bar or the snackbar. The FAB keeps
3dp so it stays readable over scrolling content.

## 7. Motion & interaction

Unchanged from the existing motion pass (`ui/common/Anim.kt`): 180 / 320 / 600 ms, decelerate,
numbers count up, bars sweep, lists stagger in. Everything uses `ValueAnimator` /
`ViewPropertyAnimator`, so it follows the system animator-duration scale.

## 8. Iconography

[Phosphor](https://phosphoricons.com) regular weight (MIT), converted to vector drawables with a
256 viewport. Their fill is `text_primary`, so an untinted icon is still visible in both themes;
tint to change it. Filled variants exist only for the four selected-tab states. Category emoji are
user content and stay; emoji are not used for app chrome.

## 9. Anti-patterns (do not reintroduce)

- Indigo/purple accent, or any gradient on a hero or the launcher icon.
- `accent` (rather than `accent_ink`) as text or as a chart line.
- A second accent colour; accent on more than two elements of one screen.
- Red or green for anything that is not money direction, a delta or a destructive action.
- Grids of equal small cards; a rounded card with a coloured left border.
- Emoji in headings, buttons or empty states; typed arrows (`→`, `↑`) standing in for icons.
- Drop shadows; hard-coded hex values in layouts or Kotlin (use the tokens).
- `textStyle="bold"`, caps without tracking, a third typeface.

## Changing the look

```bash
python3 design/apply_palette.py --list      # what is available
python3 design/apply_palette.py amber       # switch (rewrites colors.xml x2 and tokens.css)
python3 design/apply_palette.py --check     # contrast-gate every palette, write nothing
./gradlew testDebugUnitTest --tests '*ScreenshotTest*'   # see it on the real screens
```

To add a palette, copy a file in `design/palettes/`, change the colours and run `--check`.
To change typefaces, swap the font files referenced by `themes.xml`.

## Assets & licences

| Asset | Licence | Text |
|---|---|---|
| Inter (subset) | SIL OFL 1.1 | `docs/licenses/Inter-OFL.txt` |
| Bricolage Grotesque (subset) | SIL OFL 1.1 | `docs/licenses/BricolageGrotesque-OFL.txt` |
| Phosphor Icons | MIT | `docs/licenses/PhosphorIcons-MIT.txt` |
| open-design craft rules and design-system prose (reference only, nothing copied into the app) | Apache-2.0 | upstream repo |

The palettes start from open-design's *"inspired by"* packages (Coinbase, Binance, Wise). This is
a personal app; if it is ever published, adjust the accent first so it is not mistaken for one
of those brands.
