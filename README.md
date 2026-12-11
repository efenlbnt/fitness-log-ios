# Fitness Log for iOS

The native iOS counterpart of [Fitness Log for Android](https://github.com/efenlbnt/fitness-log) (released v1.0.0):
an offline-first workout log, rebuilt with Swift, SwiftUI and Clean Architecture.

[![iOS CI](https://github.com/efenlbnt/fitness-log-ios/actions/workflows/ios.yml/badge.svg)](https://github.com/efenlbnt/fitness-log-ios/actions/workflows/ios.yml)
[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE)
![Swift](https://img.shields.io/badge/Swift-6-F05138?logo=swift&logoColor=white)
![iOS](https://img.shields.io/badge/iOS-26%2B-000000?logo=apple&logoColor=white)

> **Status: work in progress.** Workout logging, routines, history, progress charts, Apple Health sync, settings
> (kg/lb, theme, reminders, CSV export) work; polish and the release are next. See the [roadmap](#roadmap).

## Screens

<p align="center">
  <img src="docs/media/07-progress-light.png" width="240" alt="Progress tab with this week's summary, weekly streak and a 12-week volume chart, light mode">
  &nbsp;
  <img src="docs/media/07-records-dark.png" width="240" alt="Estimated 1RM chart on a time axis with range picker and personal records, dark mode">
  &nbsp;
  <img src="docs/media/07-celebration-light.png" width="240" alt="New personal record celebration with record badges, light mode">
</p>
<p align="center">
  <img src="docs/media/04-active-light.png" width="240" alt="Active workout with a completed set and the rest timer, light mode">
  &nbsp;
  <img src="docs/media/04-active-dark.png" width="240" alt="Active workout with the rest timer, dark mode">
  &nbsp;
  <img src="docs/media/03-library-light.png" width="240" alt="Exercise library grouped by muscle group, light mode">
</p>
<p align="center">
  <img src="docs/media/05-routines-light.png" width="240" alt="Workout tab with routine cards, light mode">
  &nbsp;
  <img src="docs/media/05-editor-dark.png" width="240" alt="Routine editor with target sets, reps and rest, dark mode">
  &nbsp;
  <img src="docs/media/06-history-light.png" width="240" alt="History tab with a monthly calendar and the month's workouts, light mode">
</p>
<p align="center">
  <img src="docs/media/08-settings-light.png" width="240" alt="Settings with the Sync with Apple Health switch, light mode">
  &nbsp;
  <img src="docs/media/08-settings-dark.png" width="240" alt="Settings with the Sync with Apple Health switch, dark mode">
  &nbsp;
  <img src="docs/media/08-health-permission.png" width="240" alt="Apple Health permission sheet asking to write workouts">
</p>
<p align="center">
  <img src="docs/media/09-settings-light.png" width="240" alt="Settings with units, appearance, language and workout defaults, light mode">
  &nbsp;
  <img src="docs/media/09-settings-reminder-dark.png" width="240" alt="Workout reminder with weekday buttons and time, dark mode">
  &nbsp;
  <img src="docs/media/09-lb-progress-light.png" width="240" alt="Progress tab showing volume in pounds, light mode">
</p>

## What exists now

- SwiftUI app with five tabs (Workout, Exercises, History, Progress, Settings), each with its own `NavigationStack`.
- Workout logging: start a workout, add exercises with a multi-select picker, log weight/reps/duration per set with
  hints from the previous workout, complete sets, finish or discard. Every edit is saved right away, so an
  in-progress workout survives the app being killed.
- Routines (workout templates): routine cards on the Workout tab, an editor with drag-to-reorder (plus VoiceOver
  move actions) and target sets / reps / rest per exercise, start a workout from a routine in one tap, and save a
  finished workout as a new routine.
- History: a custom monthly calendar (first weekday from the locale, days with workouts marked) and the month's
  workouts with duration and volume; a detail screen with sets, duration and total volume; editing (name, note, set
  values, add/remove sets, remove exercises; saved only on Save); delete with undo while History is on screen; save a
  past workout as a routine.
- Progress: this week's workouts and volume, a weekly streak (weeks in a row reaching a training-days goal, 4 by default), a
  12-week volume bar chart and an estimated 1RM (Epley) line chart per exercise on a real time axis (1M / 3M / 1Y /
  All), with personal records (heaviest set, estimated 1RM, best workout volume). Records are compared with a
  floating-point tolerance, so ties and first-time exercises are not records. Finishing a workout with a new 1RM
  record shows a celebration (custom confetti, skipped with Reduce Motion) listing every record broken.
- Apple Health sync (off by default, write-only): each finished workout is saved as a traditional strength training
  `HKWorkout` with a sync identifier, so edits replace the record, deletes remove it and undo writes it back. Changes
  go through a persistent outbox in the same database transaction (also while sync is off), and failed writes are
  retried on the next trigger. Turning sync on sends every finished workout; turning it off keeps what was written.
  If permission is denied, Settings shows where to turn it on.
- Settings: kg or lb everywhere (weights are always stored in kg; switching units only rewrites the text, so 135 lb
  stays 135 lb), System / Light / Dark theme applied before the first frame, a link to the iOS per-app language
  setting, default rest time and weekly streak goal (1–7 days).
- Workout reminders on chosen weekdays at a chosen time (18:00 by default), skipped on days a workout was already
  started. The next 14 days are scheduled as one-off local notifications and rebuilt on launch, on setting changes and
  when the time zone or clock changes; the time math is pure and tested across daylight-saving changes.
- CSV export (one row per completed set, UTF-8 with BOM, comma-separated, CRLF, RFC 4180 quoting, weights in kg,
  protection against spreadsheet formula injection) saved with the system file exporter. In Excel with a locale that
  uses `;` as the list separator (e.g. Turkish), open it with **Data → From Text/CSV** instead of double-clicking.
- About: version, a link to this repository and the open-source licenses (GRDB, kept as a hand-maintained list).
- Debug-only sample data (Settings → Developer): 12 weeks of Push/Pull/Legs workouts from a fixed seed, used for the
  screenshots; CI builds the Release configuration and checks the binary has no debug symbols.
- Rest timer that starts when a set is completed (±15 s, skip), shown on every tab, with a haptic at zero and a local
  notification when it ends in the background.
- Exercise library: 64 built-in exercises (English + Turkish names), search that ignores case and Turkish I/ı/İ/i,
  a single-choice muscle-group filter, and custom exercises (add, edit, delete; exercises used in a workout or
  routine are archived instead of deleted).
- Orange/charcoal theme for light and dark mode.
- English and Turkish strings in a String Catalog.
- Clean Architecture modules in a local Swift package; GRDB database with named migrations and repositories for
  exercises, workouts and routines; a clock abstraction (`AppClock`).
- Unit tests (Swift Testing; the same contract tests run against in-memory fakes and the GRDB repositories), UI tests
  (XCUITest) for launch, tabs, the exercise library and the start → log set → finish flow, routines (create → start, save a finished workout as a routine), history (delete → undo, edit), progress (empty state, sample data, record celebration), settings (kg/lb round trip without drift, reminder, licenses), plus end-to-end Health sync tests against a fake gateway, SwiftLint + swift-format and a GitHub Actions workflow.

## Roadmap

Planned features, in order. They follow the product rules of the Android app.

1. ~~Project skeleton and CI~~ (done)
2. ~~Domain model and database~~ (done)
3. ~~Exercise library~~ (done)
4. ~~Active workout logging (sets, reps, weight, rest timer)~~ (done)
5. ~~Routines (workout templates)~~ (done)
6. ~~Workout history and detail~~ (done)
7. ~~Progress charts and personal records (estimated 1RM, weekly volume)~~ (done)
8. ~~HealthKit (Apple Health) integration~~ (done)
9. ~~Settings, units and reminders~~ (done)
10. Polish, tests, README and release

## Tech stack

| Area | Choice | Why |
|---|---|---|
| Language | Swift 6, strict concurrency | Data races are caught at compile time. |
| UI | SwiftUI, `TabView` + `NavigationStack` | Declarative, state-driven UI; each tab keeps its own navigation stack. |
| Database | [GRDB](https://github.com/groue/GRDB.swift) 7.12.1 (SQLite) | Explicit SQL schema, foreign keys and versioned migrations that can be tested, matching the Android Room design. |
| Modules | Local Swift package `FitnessLogKit` | Layer boundaries are enforced by the compiler, and the package tests run on macOS without a simulator. |
| Project | [XcodeGen](https://github.com/yonaskolb/XcodeGen) | The project is a reviewable `project.yml`; the generated `.xcodeproj` is gitignored, so it never causes merge conflicts. |
| DI | Manual composition root (`AppContainer`) | Dependencies are wired in one place without a framework. |
| Testing | Swift Testing + XCUITest | Fast unit tests for the package; UI tests drive the app in the simulator. |
| Code quality | SwiftLint + swift-format | Consistent style, enforced with `--strict` in CI. |
| CI | GitHub Actions (`.github/workflows/ios.yml`) | Lint, package tests and simulator build + test on every push to `main` and every pull request. |

## Architecture

```mermaid
flowchart LR
    App["App<br/>composition root (@main, AppContainer)"]
    UI["UI<br/>SwiftUI screens, theme, strings"]
    Domain["Domain<br/>pure Swift (Foundation only)"]
    DataLayer["DataLayer<br/>GRDB database and migrations"]

    App --> UI
    App --> Domain
    App --> DataLayer
    UI --> Domain
    DataLayer --> Domain
```

- **Domain** depends only on Foundation, so it is tested with `swift test` on macOS.
- **UI** and **DataLayer** depend on Domain but not on each other; the app target only wires them together.
- Weight will always be stored in kilograms; kg/lb conversion happens only in the UI.

```text
.
├── App/                       # @main app and AppContainer (composition root), assets
├── FitnessLogKit/             # local Swift package
│   ├── Package.swift
│   ├── Sources/
│   │   ├── Domain/            # Foundation only
│   │   ├── DataLayer/         # GRDB
│   │   └── UI/                # one folder per tab, Theme/, Resources/ (String Catalog)
│   └── Tests/
│       ├── DomainTests/
│       ├── DataLayerTests/
│       └── UIModuleTests/
├── FitnessLogUITests/         # XCUITest
├── docs/                      # plan, product spec, screenshots
├── project.yml                # XcodeGen project definition
└── .github/workflows/ios.yml  # CI
```

## Build and run

Requirements:

- macOS with Xcode 27.2 or later and an iOS simulator runtime
- [Homebrew](https://brew.sh) tools:

```bash
brew install xcodegen swiftlint
```

swift-format ships with Xcode.

```bash
git clone https://github.com/efenlbnt/fitness-log-ios.git
cd fitness-log-ios

xcodegen generate                                   # generate FitnessLog.xcodeproj from project.yml
xcodebuild -scheme FitnessLog -destination 'platform=iOS Simulator,name=iPhone 17' build
open FitnessLog.xcodeproj                           # or run from Xcode
```

No Apple developer account is needed to run it in the simulator.

## Run tests and lint

```bash
swift test --package-path FitnessLogKit             # package tests (macOS, no simulator)
xcodebuild -scheme FitnessLog -destination 'platform=iOS Simulator,name=iPhone 17' test    # XCUITest + package tests
swiftlint lint --strict && xcrun swift-format lint --strict --recursive App FitnessLogKit/Sources FitnessLogKit/Tests FitnessLogKit/Package.swift FitnessLogUITests   # lint
```

## Android version

The same product built with Kotlin and Jetpack Compose: [efenlbnt/fitness-log](https://github.com/efenlbnt/fitness-log).

## License

[MIT](LICENSE)
