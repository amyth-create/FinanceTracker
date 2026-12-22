# Finance Tracker — design system

> Category: Fintech · personal finance, Android (XML views, Material Components)
> Warm paper canvas, near-black ink, one lime accent, flat surfaces, billboard numbers.

This file is the single source of truth for how the app looks. It follows the
[open-design](https://github.com/nexu-io/open-design) `DESIGN.md` layout so any design agent or
collaborator can pick it up. It was produced with open-design's `redesign-skill` workflow
(scan → diagnose → fix), starting from its bundled **`design-systems/wise`** package and gated
by its `craft/` rules (`color`, `typography`, `anti-ai-slop`, `state-coverage`).

| What | Where |
|---|---|
| Colour tokens (light) | `app/src/main/res/values/colors.xml` |
| Colour tokens (dark) | `app/src/main/res/values-night/colors.xml` |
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
- **One accent, rationed.** Lime appears as a *fill* at most twice per screen (selected tab
  pill + the primary action). Everything else selected is ink.
- **Flat.** Depth comes from a 1dp ring and the step from canvas to card, never from shadow.
- **Colour means something.** Green/red are reserved for money in/out and good/bad deltas.
  Volume charts are neutral with the current period in ink.

## 2. Colour palette & roles

Names are identical in light and dark. Contrast figures are WCAG ratios against `bg_card`
(gate: 4.5:1 for text, 3:1 for UI; all pass, see §9).

| Token | Light | Dark | Role |
|---|---|---|---|
| `bg` | `#F5F6F1` | `#0E0F0C` | Canvas |
| `bg_card` | `#FFFFFF` | `#181A16` | Cards, sheets, bottom bar, inputs |
| `bg_elevated` | `#E9ECE5` | `#23261F` | Tracks, pills, icon tiles |
| `bg_hover` | `#DDE1D8` | `#2E3229` | Ripples / pressed |
| `accent` | `#9FE870` | `#9FE870` | **Fill only**: FAB, primary button, selected-tab pill |
| `on_accent` | `#163300` | `#163300` | Text/icon on `accent` (9.5:1) |
| `accent_ink` | `#163300` | `#9FE870` | The accent as text, line or icon on a surface |
| `accent_dim` | `#E2F6D5` | `#293A1E` | Selected chip, "saved" pill |
| `ink` / `on_ink` | `#0E0F0C` / `#FFFFFF` | `#F1F2EC` / `#0E0F0C` | Neutral selected fill (segmented control, current bar) |
| `income` | `#0B6E38` (6.4) | `#9FE870` (11.9) | Money in, good delta |
| `expense` | `#C62F35` (5.4) | `#FF8A84` (7.7) | Money out *when flagged*, bad delta, destructive |
| `warning` / `info` | `#8A6100` / `#0B6E99` | `#FFD11A` / `#7CCDF2` | Reserved; currently unused |
| `text_primary` | `#0E0F0C` | `#F1F2EC` | |
| `text_secondary` | `#454745` | `#B7BAB1` | Captions, axis labels |
| `text_muted` | `#686A67` (5.5) | `#8E9188` (5.5) | Labels, hints. Darkest grey that still reads as "muted" |
| `text_faint` | `#C3C6BF` | `#4A4D45` | Placeholder digits only; never for information |
| `border` | ink 12% | white 9% | Card ring, hairlines |
| `border_light` | ink 20% | white 15% | Inputs, unselected chips |
| `grid` | ink 8% | white 6% | Chart gridlines |
| `series_prev` / `series_rest` | `#B4B8AE` / `#C3C6BF` | `#555950` / `#4A4D45` | Comparison line / non-current bars |

Rules:

- `accent` is never text and never a thin line on a light surface (1.4:1). Use `accent_ink`.
- Category colours are user data (stored per category). They colour that category's tile,
  bar and chart segment and nothing else.
- One grey family. Every neutral carries the same slight green-warm tint; do not introduce a
  blue-grey or a pure `#000`/`#FFF` text colour.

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
- **Primary button** (`PrimaryButton`): lime pill, `on_accent` label, 56dp tall. One per screen.
- **Ghost button** (`GhostButton`): pill outline in `border_light`, ink label.
- **FAB** (`Fab`, applied by theme): lime circle, 3dp elevation (the only elevation in the app).
- **Icon button** (`IconButton`): 40dp circle, `bg_card` + ring.
- **Segmented control** (`SegmentedControl`): `bg_elevated` pill track, sliding `ink` pill,
  `on_ink` label. Selection is ink, not accent.
- **Chip** (`FilterChip`, also the theme default): unselected `bg_card` + `border_light`;
  selected `accent_dim` fill, `accent_ink` label, no stroke.
- **Input** (`Input`, `input_bg`): `bg_card`, 14dp radius, 1dp `border_light`; focus = 2dp ink.
- **Bottom navigation**: outline icon idle, filled icon on a lime pill when selected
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
- Lime as text or as a chart line on a light surface.
- A second accent colour; accent on more than two elements of one screen.
- Red or green for anything that is not money direction, a delta or a destructive action.
- Grids of equal small cards; a rounded card with a coloured left border.
- Emoji in headings, buttons or empty states; typed arrows (`→`, `↑`) standing in for icons.
- Drop shadows; hard-coded hex values in layouts or Kotlin (use the tokens).
- `textStyle="bold"`, caps without tracking, a third typeface.

## Changing the look

The system is token-driven. To try a different open-design package (for example `revolut`,
`coinbase` or `mono`), change the values in the two `colors.xml` files and
`design/prototype/tokens.css`, swap the two font files referenced by `themes.xml`, and re-run
the contrast gate below. Layouts and Kotlin do not need to change.

```bash
python3 design/contrast.py design/prototype/tokens.css
```

## Assets & licences

| Asset | Licence | Text |
|---|---|---|
| Inter (subset) | SIL OFL 1.1 | `docs/licenses/Inter-OFL.txt` |
| Bricolage Grotesque (subset) | SIL OFL 1.1 | `docs/licenses/BricolageGrotesque-OFL.txt` |
| Phosphor Icons | MIT | `docs/licenses/PhosphorIcons-MIT.txt` |
| open-design craft rules and design-system prose (reference only, nothing copied into the app) | Apache-2.0 | upstream repo |

The palette starts from open-design's *"inspired by Wise"* package. This is a personal app;
if it is ever published, pick a distinct accent first so it is not mistaken for that brand.
