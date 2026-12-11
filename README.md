# Fitness Log for iOS

An offline-first iOS workout log: log sets during a workout, reuse routines, and track personal records and estimated
1RM. Built with Swift 6, SwiftUI and Clean Architecture as the native counterpart of
[Fitness Log for Android](https://github.com/efenlbnt/fitness-log).

[![iOS CI](https://github.com/efenlbnt/fitness-log-ios/actions/workflows/ios.yml/badge.svg)](https://github.com/efenlbnt/fitness-log-ios/actions/workflows/ios.yml)
[![Latest release](https://img.shields.io/github/v/release/efenlbnt/fitness-log-ios)](https://github.com/efenlbnt/fitness-log-ios/releases/latest)
[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE)
![Swift](https://img.shields.io/badge/Swift-6-F05138?logo=swift&logoColor=white)
![iOS](https://img.shields.io/badge/iOS-26%2B-000000?logo=apple&logoColor=white)

> **Status: v1.0.0.** All ten planned steps are done; see the [changelog](CHANGELOG.md).
> **[Download the simulator build](#download)** from the latest GitHub Release.

## Screens

<p align="center">
  <img src="docs/media/10-record-flow.gif" width="280" alt="Logging a workout: start, add Bench Press, enter 90 kg × 6, complete the set with the rest timer, finish and see the new personal record celebration">
</p>

| | | |
|---|---|---|
| <img src="docs/media/04-active-light.png" width="220" alt="Active workout with a completed set, previous-set hints and the rest timer, light mode"> | <img src="docs/media/07-progress-light.png" width="220" alt="Progress tab with this week's summary, weekly streak and a 12-week volume chart, light mode"> | <img src="docs/media/07-records-dark.png" width="220" alt="Estimated 1RM chart with range picker and personal records, dark mode"> |
| <img src="docs/media/06-history-dark.png" width="220" alt="History tab with a monthly calendar and the month's workouts, dark mode"> | <img src="docs/media/06-detail-light.png" width="220" alt="Workout detail with duration, volume and the logged sets, light mode"> | <img src="docs/media/05-editor-light.png" width="220" alt="Routine editor with target sets, reps and rest per exercise, light mode"> |
| <img src="docs/media/03-library-light.png" width="220" alt="Exercise library grouped by muscle group, light mode"> | <img src="docs/media/09-settings-dark.png" width="220" alt="Settings with units, appearance, language and workout defaults, dark mode"> | <img src="docs/media/07-celebration-dark.png" width="220" alt="New personal record celebration with record badges, dark mode"> |

## Features

All data stays on the device; there is no account and no server.

- **Exercise library** – 64 built-in exercises with English and Turkish names, search that ignores case and Turkish
  I/ı/İ/i, a muscle-group filter, and custom exercises (exercises used in a workout or routine are archived instead
  of deleted, so history stays intact).
- **Active workout** – log weight, reps or duration per set with hints from the previous workout. Every edit is saved
  right away, so an in-progress workout survives the app being killed. Completing a set starts a rest timer (±15 s,
  skip) shown on every tab, with a haptic at zero and a local notification when the app is in the background.
- **Routines** – workout templates with target sets, reps and rest per exercise; drag to reorder (with VoiceOver move
  actions); start a workout from a routine in one tap or save a finished workout as a routine.
- **History** – a custom monthly calendar (first weekday from the locale) and the month's workouts; detail with
  duration and volume; edit name, note and sets; delete with undo.
- **Progress** – this week's workouts and volume, a weekly streak, a 12-week volume chart and an estimated 1RM
  (Epley) chart per exercise on a real time axis (1M / 3M / 1Y / All).
- **Personal records** – heaviest set, estimated 1RM and best workout volume, compared with a floating-point
  tolerance (ties and first-time exercises are not records). A new 1RM record shows a celebration with custom
  confetti, skipped with Reduce Motion.
- **Apple Health** – optional, write-only sync. Each finished workout becomes a strength training `HKWorkout` with a
  sync identifier, so edits replace it and deletes remove it. Changes go through a persistent outbox written in the
  same database transaction, and failed writes are retried.
- **Settings** – kg or lb everywhere (weights are always stored in kg), System / Light / Dark theme, a link to the
  iOS per-app language setting, default rest time and weekly streak goal.
- **Reminders** – workout reminders on chosen weekdays and time, skipped on days a workout was already started; the
  scheduling math is pure and tested across daylight-saving changes.
- **CSV export** – one row per completed set, protected against spreadsheet formula injection (see
  [CSV export](#csv-export)).
- **Polish** – light, dark and tinted app icon, iPhone and iPad in portrait and landscape (content capped at a
  readable width), Dynamic Type, list animations, English and Turkish strings in a String Catalog.

## Architecture

Clean Architecture with MVVM and one-way data flow: `@Observable` ViewModels expose a `UiState` and receive
`UiEvent`s; use cases and repository protocols live in a pure-Swift Domain module. The layers are separate targets of
a local Swift package, so the compiler enforces the dependency direction.

```mermaid
flowchart TD
    App["App target<br/>@main, AppContainer (composition root)"]

    subgraph Kit["FitnessLogKit (local Swift package)"]
        UI["UI<br/>SwiftUI screens, ViewModels, Swift Charts"]
        DataLayer["DataLayer<br/>GRDB repositories, HealthKit, notifications"]
        Domain["Domain<br/>models, use cases, repository protocols<br/>(Foundation only)"]
        TestSupport["TestSupport<br/>in-memory fake repositories"]
    end

    GRDB[("GRDB / SQLite")]
    HealthKit["HealthKit"]
    UN["UserNotifications"]
    Tests["Package tests<br/>DomainTests, DataLayerTests, UIModuleTests"]

    App --> UI
    App --> DataLayer
    App --> Domain
    UI --> Domain
    DataLayer --> Domain
    TestSupport --> Domain
    DataLayer --> GRDB
    DataLayer --> HealthKit
    DataLayer --> UN
    Tests --> TestSupport
```

Arrows point from a module to what it depends on. **UI** and **DataLayer** never import each other; the app target
only wires them together in `AppContainer`. Domain depends only on Foundation, so it is tested with `swift test` on
macOS without a simulator.

```text
.
├── App/                       # @main app, AppContainer (composition root), assets
├── FitnessLogKit/             # local Swift package
│   ├── Sources/
│   │   ├── Domain/            # models, use cases, repository protocols (Foundation only)
│   │   ├── DataLayer/         # GRDB schema + migrations, repositories, HealthKit, notifications
│   │   ├── UI/                # one folder per feature, Components/, Theme/, String Catalog
│   │   └── TestSupport/       # fakes shared by the test targets
│   └── Tests/                 # DomainTests, DataLayerTests, UIModuleTests
├── FitnessLogUITests/         # XCUITest flows
├── docs/                      # plan, product spec, Android parity, screenshots
├── project.yml                # XcodeGen project definition
└── .github/workflows/         # CI and release
```

## Tech stack

| Area | Choice | Why |
|---|---|---|
| Language | Swift 6, strict concurrency | Data races are caught at compile time. |
| UI | SwiftUI, `TabView` + `NavigationStack` | Declarative, state-driven UI; each tab keeps its own type-safe navigation stack. |
| Database | [GRDB](https://github.com/groue/GRDB.swift) 7.12.1 (SQLite) | Explicit SQL schema, foreign keys and versioned migrations that can be tested, matching the Android Room design. |
| Settings | `UserDefaults` | A handful of key-value settings need no extra dependency. |
| Charts | Swift Charts | Native charts with dark mode and accessibility built in. |
| Health | HealthKit | Finished workouts show up in Apple Health. |
| Notifications | UserNotifications | Rest timer and workout reminders as local notifications, no server. |
| Modules | Local Swift package `FitnessLogKit` | Layer boundaries are enforced by the compiler, and the package tests run on macOS without a simulator. |
| Project | [XcodeGen](https://github.com/yonaskolb/XcodeGen) | The project is a reviewable `project.yml`; the generated `.xcodeproj` is gitignored, so it never causes merge conflicts. |
| DI | Manual composition root (`AppContainer`) | Dependencies are wired in one place without a framework. |
| Code quality | SwiftLint + swift-format | Consistent style, enforced with `--strict` in CI. |
| CI | GitHub Actions | Lint, package tests and simulator build + test on every push to `main` and every pull request. |

## Testing

- **539 package tests (Swift Testing)**, run with `swift test` on macOS:
  - `UIModuleTests` (237): ViewModel state and events for every screen, the rest timer, localization, using fakes.
  - `DomainTests` (171): use cases, estimated 1RM, personal records, weekly volume and streak, reminder scheduling
    across time-zone and DST changes, CSV writer.
  - `DataLayerTests` (131): GRDB schema, migrations and repositories on an in-memory database, HealthKit mapping and
    sync queue, notification scheduling. The same repository contract tests run against both the fakes and GRDB.
- **19 XCUITest flows** in [`FitnessLogUITests/`](FitnessLogUITests/), run in the simulator on an in-memory database
  (`-uiTesting` launch argument): launch and tabs, exercise library, workout logging, routines, history delete/undo
  and edit, progress and record celebration, settings (kg/lb round trip, reminders, licenses), and the critical path
  *start workout → log a set → finish → see it in history → beat it → see the record in Progress*. The screenshots
  above are attachments of these tests; the GIF is a screen recording of the same kind of flow.

CI ([`.github/workflows/ios.yml`](.github/workflows/ios.yml)) runs SwiftLint, swift-format, the package tests and the
simulator build + UI tests on every push to `main` and every pull request. It also builds the Release configuration
and checks that the binary has no debug symbols. Pushing a `v*` tag runs
[`.github/workflows/release.yml`](.github/workflows/release.yml): it checks the tag against the project version, runs
the full CI and publishes a GitHub Release with the notes from [`CHANGELOG.md`](CHANGELOG.md) and the simulator build.

## Download

Each [GitHub Release](https://github.com/efenlbnt/fitness-log-ios/releases/latest) has a zipped simulator build of
the app; there is no App Store or TestFlight build. To run it you need a Mac with Xcode and an iOS 26+ simulator:

```bash
unzip FitnessLog-1.0.0-simulator.zip                # the zip attached to the release
open -a Simulator                                   # boots the default simulator
xcrun simctl install booted FitnessLog.app
xcrun simctl launch booted com.efenlbnt.fitnesslog
```

## Build and run

Requirements: macOS with **Xcode 27.2** or later (iOS 27.2 simulator runtime) and [Homebrew](https://brew.sh) tools.
swift-format ships with Xcode. No Apple developer account is needed to run in the simulator.

```bash
brew install xcodegen swiftlint

git clone https://github.com/efenlbnt/fitness-log-ios.git
cd fitness-log-ios

xcodegen generate                                   # generate FitnessLog.xcodeproj from project.yml
xcodebuild -scheme FitnessLog -destination 'platform=iOS Simulator,name=iPhone 17' build
open FitnessLog.xcodeproj                           # or run from Xcode
```

Debug builds have **Settings → Developer → Generate sample data** (12 weeks of Push/Pull/Legs workouts from a fixed
seed), which was used for the screenshots.

### Tests and lint

```bash
swift test --package-path FitnessLogKit             # package tests (macOS, no simulator)
xcodebuild -scheme FitnessLog -destination 'platform=iOS Simulator,name=iPhone 17' test    # XCUITest + package tests
swiftlint lint --strict && xcrun swift-format lint --strict --recursive App FitnessLogKit/Sources FitnessLogKit/Tests FitnessLogKit/Package.swift FitnessLogUITests   # lint
```

## CSV export

Settings → **Export workouts as CSV** writes one row per completed set: UTF-8 with BOM, comma-separated, CRLF line
endings, RFC 4180 quoting, weights in kg, saved with the system file exporter. In Excel with a locale that uses `;`
as the list separator (e.g. Turkish), open it with **Data → From Text/CSV** instead of double-clicking.

## Known limitations

- No cloud sync between devices; Apple Health sync is write-only.
- Apple Health receives one workout per session, without individual sets.
- Records and the 1RM chart cover weight × reps exercises only (not bodyweight or timed exercises).
- Editing a past workout cannot add exercises or change its date.
- Releases ship a simulator build only; running on a device means building with your own signing team.

## Android version

The same product built with Kotlin and Jetpack Compose: [efenlbnt/fitness-log](https://github.com/efenlbnt/fitness-log).
Both apps follow one platform-independent [product spec](docs/PRODUCT-SPEC.md), and
[`docs/ANDROID-PARITY.md`](docs/ANDROID-PARITY.md) maps each Android technology and decision to its iOS counterpart
(Room → GRDB, Hilt → composition root, Health Connect → HealthKit, WorkManager → local notifications) or explains why
it was not ported.

## Project process

The app was built in ten planned steps ([`docs/plan/`](docs/plan/)), with progress and design decisions recorded in
[`docs/PROGRESS.md`](docs/PROGRESS.md) (all in Turkish).

## License

[MIT](LICENSE) © 2026 efenlbnt
