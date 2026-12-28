# Finance Tracker

A clean, completely offline personal-finance app for Android. Built natively in Kotlin with Room (SQLite), Material 3, MVVM, and Navigation Component. No internet, no ads, no tracking, no subscriptions — my financial data stays on my device.

Built as a personal project with the help of Google Gemini; v2 redesign done with Claude.

---

<p align="center">
  <img src="docs/screenshots/light_home.png" width="200" alt="Home">&nbsp;
  <img src="docs/screenshots/light_reports.png" width="200" alt="Reports: spending">&nbsp;
  <img src="docs/screenshots/light_cashflow_2.png" width="200" alt="Reports: cash flow">&nbsp;
  <img src="docs/screenshots/dark_home.png" width="200" alt="Home in dark mode">
</p>

## Download

Get the APK from the [latest release](https://github.com/amyth-create/FinanceTracker/releases/latest), copy it to an Android phone (Android 8.0 or later) and open it. Approve "install from unknown sources" if asked.

Upgrading from v1.x: the phone will refuse to install v2.0 over it, because the two builds are signed with different keys. In the old app use **Export CSV**, uninstall it, install v2.0, then **Settings → Import CSV**.

## Features

- **Home** — the month as a statement: the net for the period as one large figure, a ledger of income, spent, net and total balance, a **day-by-day strip** of spending (tap a day to read it), and a sentence that says what the numbers mean ("You are spending about 54,17 € a day. At this pace December closes at 1.679,38 €, 11% above November."). Below it: where the money went, **planned payments coming up**, **recurring payments the app detected**, and the latest entries.
- **Add / edit an entry** — Expense or Income, a large amount field, category chips, quick date chips (Today / Yesterday / Pick…), an optional note, and delete when editing.
- **Activity** — the full history under day headings with each day's net, **search** by note or category, All / Expenses / Income, tap to edit and **swipe left to delete, with undo**. CSV export and import are in the ⋮ menu.
- **Reports** — built around a period and a comparison:
  - **Period** — step through months with the ← → links; tap the period name to switch to **quarters or years**. Every figure is compared with the **previous period or the same period last year** (the "vs" link at the top right).
  - **Spending / Income** — the total with its change, per-day and per-entry averages, and a one-sentence finding; a **trend** of the last six periods with an average line; a **comparison table** by category (this period, the comparison, the change, and a total); **pace** (cumulative spend by day against the comparison period, with a projection); **spending by weekday**; **top notes**; and the **largest entries**.
  - **Tap a category** for its share, count, average, change, a six-period history and every entry in it.
  - **Cash flow** — net with the savings rate stamped on it, an **income statement**, a **flow diagram** from income sources to spending categories and what was saved, income against spending for the last 12 months, and your **balance over time**.
- **Planned** — note a future payment and **tick it when paid**; that records a real entry dated today. Relative due dates ("Tomorrow", "In 5 days", "Overdue"), swipe to delete with undo.
- **Reminders** — a notification on the morning a planned payment is due (survives reboots).
- **Settings** — manage categories (emoji, name and colour), export and import CSV.
- **Light and dark** — follows the system setting. The app is drawn like a printed statement: paper and ink, a serif for words and a mono for figures, ruled lines instead of cards. The rules are in [`DESIGN.md`](DESIGN.md).
- **Motion** — fade-through screen transitions, amounts that count up, bars and the flow diagram that sweep in, staggered rows. Everything respects the system animation-scale setting.
- **Offline** — everything is stored on the phone in `finance_tracker.db`; no internet permission, no ads, no tracking.
- **iPhone** — a native SwiftUI version with the same design is in [`ios/`](ios/).

---

## Tech stack

| Area | Choice |
|---|---|
| Language | Kotlin 1.9.22 (java.time for periods) |
| Min / Target SDK | 26 / 34 |
| Architecture | MVVM (ViewModel + LiveData + Repository) |
| UI | View system, Material Components 1.11, ConstraintLayout, ViewBinding |
| Navigation | AndroidX Navigation Component (single Activity, multiple Fragments) |
| Persistence | Room 2.6.1 (SQLite) with KSP |
| Async | Kotlin Coroutines |
| Charts | Drawn by the app: `InkBarChartView`, `InkLineChartView`, `DayStripView`, `SankeyView` (no chart library) |
| Build | Gradle Kotlin DSL, AGP 8.2.2 |
| Tests | JUnit 4 unit tests for the domain layer, and a Robolectric test that draws every screen (`./gradlew testDebugUnitTest`) |

---

## How to use the app

Four tabs run along the bottom: **Home**, **Activity**, **Reports** and **Planned**. The **+ ENTRY** button on Home and Activity adds an entry; the gear on Home opens Settings. The screenshots show the light theme; the app follows the phone's light/dark setting (see [Dark mode](#dark-mode)).

Every screenshot here is drawn from the real screens on sample data by `ScreenshotTest`, so they match the code. To refresh them, see [Updating the screenshots](#updating-the-screenshots).

### 1. Home — the month at a glance

| | | |
|:--:|:--:|:--:|
| <img src="docs/screenshots/light_home.png" width="230"> | <img src="docs/screenshots/light_home_2.png" width="230"> | <img src="docs/screenshots/light_home_3.png" width="230"> |
| The net, the ledger and the day strip | Where it went, and what is coming up | Recurring payments and latest entries |

- **← November** and **January →** under the title step through months.
- The large figure is the month's **net** (income minus spending). The ledger under it lists **income**, **spent**, **net** and your all-time **total balance**.
- **Spent per day** is one bar per day of the month, with a marker under today. **Tap a day** to read what was spent on it.
- The sentence below says what the figures mean: your daily average, where the month closes at this pace, and how that compares with last month.
- **Where it went** lists the biggest categories with their share; **Reports →** opens the full breakdown.
- **Coming up** shows planned payments due in the next 30 days. **Recurring** appears when the same payment shows up in three or more months, with the usual amount and the next expected date.
- **Latest entries** shows the last five; tap one to edit it.

### 2. Adding an entry

| |
|:--:|
| <img src="docs/screenshots/light_add.png" width="230"> |
| New entry |

1. Tap **+ ENTRY** on Home or Activity.
2. Choose **Expense** or **Income**.
3. Type the **amount**.
4. Tap a **category**. (Categories are managed in Settings, see below.)
5. Pick the **date**: *Today*, *Yesterday*, or *Pick…* for a calendar.
6. Optionally write a **note** ("dinner", "Lisbon flight"). Notes can be searched and feed the "Top notes" report.
7. Tap **Save expense** / **Save income**.

Tapping an entry anywhere in the app opens the same screen to **edit** it; the bin at the top right deletes it.

### 3. Activity — your full history

| | |
|:--:|:--:|
| <img src="docs/screenshots/light_activity.png" width="230"> | <img src="docs/screenshots/light_activity_search.png" width="230"> |
| Grouped by day, with each day's net | Search by note or category |

- Entries sit under **day headings** with the day's net on the right.
- **All / Expenses / Income** filters the list; the **magnifier** searches notes and category names.
- **Swipe a row to the left** to delete it. An **Undo** bar appears for a few seconds.
- The **⋮** menu holds **Export CSV** and **Import CSV** (see "Settings" below).

### 4. Reports — where the money goes

Reports are built around a period and a comparison. Step through periods with the **←** and **→** links; tap the **period name** between them to switch between **Month, Quarter and Year**. The **vs … ↕** link at the top right chooses what to compare against: the **previous period** or the **same period last year**. Every figure and chart on the tab uses that choice.

#### Spending and Income

| | | |
|:--:|:--:|:--:|
| <img src="docs/screenshots/light_reports.png" width="230"> | <img src="docs/screenshots/light_reports_2.png" width="230"> | <img src="docs/screenshots/light_reports_3.png" width="230"> |
| Total, change, averages and the finding | Trend and the comparison table | Pace against the comparison period |

- The top shows the **total** for the period, the **change** against the comparison period (red when spending went up, green when it went down), then **per day**, **per entry** and, for the current period, what you are **on pace** to spend.
- The sentence under it names the biggest category, what is left without it, and the difference from the comparison period.
- **Trend** shows the last six periods as bars, the current one solid, with a dotted line at the average. **Tap a bar** to read its figure; tap the caption to open that period.
- **By category** is a table: this period, the comparison period and the change for each category, with a total. **Tap a row** to open that category.
- **Pace** plots how spending built up day by day (solid) against the comparison period (dotted), and projects the rest of the period in red, so you can see early whether you are ahead or behind.

| | | |
|:--:|:--:|:--:|
| <img src="docs/screenshots/light_reports_4.png" width="230"> | <img src="docs/screenshots/light_sheet_category.png" width="230"> | <img src="docs/screenshots/light_income.png" width="230"> |
| Weekday, top notes, largest entries | A category in detail | The Income tab works the same way |

- **By weekday** shows your average spend on each day of the week and names the most expensive one.
- **Top notes** groups entries by note; **Largest entries** lists the biggest single items.
- The **category sheet** shows its share, number of entries, average, change, a six-period history and every entry in it (tap one to edit).

#### Cash flow

| | | |
|:--:|:--:|:--:|
| <img src="docs/screenshots/light_cashflow.png" width="230"> | <img src="docs/screenshots/light_cashflow_2.png" width="230"> | <img src="docs/screenshots/light_cashflow_3.png" width="230"> |
| Net, savings rate and the income statement | Where the income went | In and out, and the balance |

- The top shows the **net** for the period and a stamp with your **savings rate**, or how far you overspent.
- **Income statement** lists every income source and every spending category, with totals and the net at the bottom.
- **Where it went** is a flow diagram: income sources on the left run into spending categories on the right, with a green **Saved** band when you spent less than you earned.
- **In and out** pairs income (outlined) with spending (solid) for the last 12 months; tap a pair for the figures. **Balance** shows your running balance over your whole history.

### 5. Planned — future payments and reminders

| | |
|:--:|:--:|
| <img src="docs/screenshots/light_planned.png" width="230"> | <img src="docs/screenshots/light_dialog_plan.png" width="230"> |
| Upcoming payments; tick the box when paid | Plan a payment |

1. Tap **+ PLAN** and fill in the amount, what it is for, the date and a category.
2. The payment appears under **Upcoming** with a relative due date ("Tomorrow", "In 7 days", "Overdue"), and on Home under Coming up when it is within 30 days. The figure at the top is what is **still to pay**.
3. On the morning of the due date you get a **notification** (allow notifications when asked; reminders survive a reboot).
4. When you pay, **tick the box**. The app records a real entry dated today, so it shows in Activity and Reports. Untick to remove that entry again.
5. Swipe a row left to delete it (with undo).

### 6. Settings — categories and data

| | | |
|:--:|:--:|:--:|
| <img src="docs/screenshots/light_settings.png" width="230"> | <img src="docs/screenshots/light_categories.png" width="230"> | <img src="docs/screenshots/light_dialog_category.png" width="230"> |
| Settings | Categories | Emoji, name and colour |

- **Categories**: switch between Expenses and Income, tap the pencil to change an emoji, name or colour, and use **+ Add category** for your own. Default categories can be edited but not deleted; your own can be deleted, and existing entries keep their label.
- **Export CSV** shares your full history as a `.csv` file (Date, Type, Amount, Category, Note) through the system share sheet.
- **Import CSV** loads entries from a `.csv` in the same format; unknown categories are created for you and a summary says how many rows were imported or skipped.

### Dark mode

| | | | |
|:--:|:--:|:--:|:--:|
| <img src="docs/screenshots/dark_home.png" width="200"> | <img src="docs/screenshots/dark_reports.png" width="200"> | <img src="docs/screenshots/dark_cashflow_2.png" width="200"> | <img src="docs/screenshots/dark_planned.png" width="200"> |

The app follows the system theme. Both palettes use the same colour names, so every screen adapts (see [`DESIGN.md`](DESIGN.md)).

---

## Building and running

```bash
./gradlew :app:assembleDebug        # builds app/build/outputs/apk/debug/app-debug.apk
./gradlew :app:testDebugUnitTest    # runs the domain unit tests
```

Or open the folder in Android Studio and press Run. Requires JDK 17+ (Android Studio's bundled JDK works) and Android SDK 34.

### Updating the screenshots

```bash
./gradlew :app:testDebugUnitTest --tests '*ScreenshotTest*'   # draws every screen into app/build/screenshots
python3 design/update_screenshots.py                          # copies the ones this README uses into docs/screenshots
```

No emulator is needed: the test renders the real layouts on the JVM with sample data, in light and dark. The list of screenshots the README uses is at the top of `design/update_screenshots.py`.

### iPhone

There is a native iPhone version of the app in [`ios/`](ios/), written in SwiftUI with the same design and the same reports.
[`ios/README.md`](ios/README.md) explains how to build it in Xcode and put it on a phone.
Entries move between the two apps as CSV (Settings → Export CSV / Import CSV).

---

## Project structure

```
app/src/main/
├── java/com/personal/financetracker/
│   ├── data/
│   │   ├── Transaction.kt          Room @Entity
│   │   ├── Category.kt             Room @Entity + default seed lists
│   │   ├── PlannedPayment.kt       Room @Entity for future payments
│   │   ├── *Dao.kt                 Room DAOs
│   │   ├── AppDatabase.kt          Room DB (v2), seeds defaults synchronously, v1→v2 migration
│   │   ├── Repository.kt           Single source of truth for the app
│   │   └── CsvTransfer.kt          CSV export/import parsing
│   ├── domain/
│   │   ├── Period.kt               Month / quarter / year periods (java.time, DST-safe)
│   │   └── Analytics.kt            Pure calculations: summaries, categories, trends, pace, weekday, Sankey, recurring
│   ├── notify/                     Planned-payment reminders (AlarmManager + boot receiver)
│   ├── ui/
│   │   ├── MainActivity.kt         Bottom nav host; hides nav on full-screen pages
│   │   ├── common/                 PeriodPickerView, SegmentedControl, DottedLineView, RatioBarView, DayStripView, InkCharts, SankeyView, Prose, Anim helpers
│   │   ├── dashboard/              Home + ViewModel
│   │   ├── transactions/           Activity list, adapters, search + swipe delete
│   │   ├── add/                    Add/edit transaction
│   │   ├── reports/                Reports + ViewModel + CategoryDetailSheet
│   │   ├── planned/                Planned payments
│   │   ├── categories/             Category management
│   │   └── settings/               Settings
│   └── util/Formatters.kt          Currency + date helpers
├── res/
│   ├── layout/                     Screens, report sections, list rows
│   ├── drawable/                   Vector icons + shapes
│   ├── values/                     light colors, dimens, strings, themes (typography + component styles)
│   ├── values-night/               dark colors
│   └── navigation/nav_graph.xml
└── test/                           JUnit tests for Period and Analytics; ScreenshotTest draws every screen
```


## Customising

**Currency.** Currency formatting lives in `app/src/main/java/com/personal/financetracker/util/Formatters.kt`:

```kotlin
private val currencyFormat = NumberFormat.getCurrencyInstance(Locale.GERMANY)
```

Out of the box this renders amounts as Euros (€). Change the `Locale` to suit your country — for example `Locale.UK` for GBP (£), `Locale.US` for USD ($), or `Locale("en", "IN")` for INR (₹).

**Default categories.** Edit `defaultExpenseCategories` and `defaultIncomeCategories` in `data/Category.kt`. They are seeded when the database is first created, so to re-seed wipe app data or uninstall and reinstall.

**Theme & colours.** Colours are generated from `design/palettes/paper.json` by `python3 design/apply_palette.py paper` into `res/values/colors.xml` and `res/values-night/colors.xml` (same names, so every screen adapts automatically). Type, rule and component styles are in `res/values/themes.xml`, fonts in `res/font/`, animation timings in `ui/common/Anim.kt`. The rules for using them are in [`DESIGN.md`](DESIGN.md), with an interactive reference in `design/prototype/statement.html`.

---

## Data and privacy

All data is stored locally in a SQLite database file named `finance_tracker.db`, inside the app's private storage on the device. Nothing is sent off-device — the app declares no internet permission.

The only permissions used are `POST_NOTIFICATIONS` (to show planned-payment reminders) and `RECEIVE_BOOT_COMPLETED` (to restore reminders after a reboot). CSV export/import goes through the system share/file-picker, so you stay in control of where data goes.

Uninstalling the app deletes the database. The app database is at schema **version 2**; upgrading from an older build runs a migration that adds the `planned_payments` table without touching existing data.

---

PRs and ideas welcome.

---

## Credits

- Built by Amyth, with Google Gemini as a coding assistant; v2 redesign with Claude
- Report design informed by how Monarch Money, Copilot Money and YNAB present spending, cash flow and comparisons
- Design system built with [open-design](https://github.com/nexu-io/open-design) (its redesign workflow and craft rules)
- Icons from [Phosphor](https://phosphoricons.com) (MIT); typefaces Instrument Serif and IBM Plex Mono (SIL OFL), licences in `docs/licenses/`

---

## License

MIT — do whatever you like with the code. If you build something cool on top of it, drop a link.
