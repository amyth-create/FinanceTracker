# Finance Tracker for iPhone

A native SwiftUI version of the Android app, in the same "Aura" design (see [`/DESIGN.md`](../DESIGN.md)).
iOS 16 or later, iPhone only, portrait.

| Home | Reports | Cash flow | Planned |
|---|---|---|---|
| ![Home](screenshots/home.jpg) | ![Reports](screenshots/reports.jpg) | ![Cash flow](screenshots/cashflow_flow.jpg) | ![Planned](screenshots/planned.jpg) |

These come from the iOS simulator, on sample data. More are in [`screenshots/`](screenshots/).

## Build it and put it on your iPhone

You need a Mac with Xcode (free from the Mac App Store) and an Apple ID. A paid developer account is not required.

1. Get this folder onto the Mac (`git clone`, then check out the branch that has `ios/`).
2. Open `ios/FinanceTracker.xcodeproj` in Xcode.
3. Sign it once:
   - Xcode → Settings → Accounts → add your Apple ID.
   - Click the blue **FinanceTracker** project at the top of the left sidebar → target **FinanceTracker** → **Signing & Capabilities** → pick your name under **Team**.
   - If Xcode says the bundle identifier is taken, change **Bundle Identifier** to anything unique, such as `com.yourname.financetracker`.
4. Plug in the iPhone, unlock it and tap **Trust** when it asks.
5. On the iPhone, turn on **Settings → Privacy & Security → Developer Mode** (it restarts once). This only appears after the phone has been connected to Xcode.
6. In Xcode, choose your iPhone in the device menu at the top and press **Run** (▶).
7. The first launch is blocked until you trust yourself as a developer: on the iPhone, **Settings → General → VPN & Device Management → your Apple ID → Trust**. Then open the app.

With a free Apple ID the app stops opening after 7 days; press Run again to renew it. Your data stays on the phone.

## Moving your entries over from Android

Android app: Settings → Export CSV, and send the file to the iPhone (AirDrop is not available from Android; email, a cloud drive or a messaging app all work).
iPhone app: Settings (the gear on Home) → Import CSV, and pick the file.

## How it is put together

| Folder | What is in it |
|---|---|
| `FinanceTracker/Model` | Entries, categories and planned payments; the JSON store; `Analytics` (a port of the Kotlin one); number and date formatting |
| `FinanceTracker/Design` | Colours and fonts, the shared pieces (glow, glass cards, tabs, rows), and the charts (ring, bars, lines, flow) |
| `FinanceTracker/Screens` | One file per screen |
| `FinanceTracker/Resources` | Fonts and the app icon |
| `tools/gen_xcodeproj.py` | Writes the Xcode project from the files on disk |

After adding, removing or renaming a file, regenerate the project instead of editing it in Xcode:

```bash
python3 ios/tools/gen_xcodeproj.py
```

Build settings (deployment target, bundle identifier, version) are at the top of that script.
Your signing team is the one thing to set in Xcode; regenerating the project clears it, so set it again afterwards.

## Checking a change without a Mac

The workflow in `.github/workflows/ios-build.yml` compiles the app on GitHub whenever something under `ios/` changes.
Put `[screenshots]` in a commit message (or run the workflow by hand) and it also runs the app in the simulator
on sample data and commits fresh screenshots to `ios/screenshots/`.

To open a particular screen on sample data yourself, pass launch arguments (Xcode: Product → Scheme → Edit Scheme → Arguments):
`-uiSeed YES -uiScreen reports -uiTab 2`. Sample data is kept in its own file and never touches your entries.

## Not in this version

- Reminders for planned payments.
- Swipe to delete: press and hold a row instead, or delete from the entry form.
- Text does not scale with the system text-size setting.
- The lights behind a screen stay put while it scrolls (on Android they scroll away on Home and Reports).
