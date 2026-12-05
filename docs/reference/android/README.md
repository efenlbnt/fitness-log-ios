# Fitness Log

An offline-first Android workout log: log sets during a workout, reuse routines, and track personal records and
estimated 1RM. Built with Kotlin, Jetpack Compose and Clean Architecture.

[![Android CI](https://github.com/efenlbnt/fitness-log/actions/workflows/android.yml/badge.svg)](https://github.com/efenlbnt/fitness-log/actions/workflows/android.yml)
[![Latest release](https://img.shields.io/github/v/release/efenlbnt/fitness-log)](https://github.com/efenlbnt/fitness-log/releases/latest)
[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE)
![Kotlin](https://img.shields.io/badge/Kotlin-2.4-7F52FF?logo=kotlin&logoColor=white)
![Min SDK](https://img.shields.io/badge/minSdk-26-3DDC84?logo=android&logoColor=white)

**[Download the latest APK](https://github.com/efenlbnt/fitness-log/releases/latest)** (Android 8.0+)

## Screens

<p align="center">
  <img src="docs/media/10-workout-flow.gif" width="280" alt="Logging a workout: start a routine, complete sets with the rest timer, finish and celebrate a new personal record">
</p>

| | | |
|---|---|---|
| <img src="docs/media/10-workout-start.png" width="220" alt="Workout tab with routine cards and the start workout button"> | <img src="docs/media/10-active-workout.png" width="220" alt="Active workout with set rows, previous-set hints and the rest timer banner"> | <img src="docs/media/10-history.png" width="220" alt="Workout history with a monthly calendar and the list of workouts"> |
| <img src="docs/media/10-workout-detail.png" width="220" alt="Workout detail with duration, volume and the logged sets"> | <img src="docs/media/10-progress.png" width="220" alt="Progress screen with this week's summary, weekly streak and weekly volume chart"> | <img src="docs/media/10-routine-editor.png" width="220" alt="Routine editor with drag handles and target sets, reps and rest per exercise"> |
| <img src="docs/media/10-exercise-library.png" width="220" alt="Exercise library grouped by muscle group with search and filter"> | <img src="docs/media/10-settings.png" width="220" alt="Settings with theme, dynamic color, language, weight unit, default rest and weekly streak goal"> | <img src="docs/media/10-dark.png" width="220" alt="Estimated 1RM chart and personal records in dark theme"> |

## Features

All data is stored on the device; the app works without an account or a network connection and does not request the
`INTERNET` permission.

- **Exercise library** – 64 built-in exercises with English and Turkish names, search and muscle-group filter; add,
  edit and delete your own exercises (exercises used in a workout or routine are archived instead, so history stays intact).
- **Active workout** – log weight, reps or duration per set; each new set shows hints from the previous workout.
  Completing a set starts a rest timer (±15 s, skip) with a notification when the app is in the background.
- **Routines** – reusable workout templates with target sets, reps and rest per exercise; reorder exercises by drag
  and drop; start a workout from a routine or save a finished workout as a routine.
- **History** – monthly calendar and list; workout detail with duration and volume; edit name, note and sets; delete
  with undo.
- **Progress** – weekly volume (last 12 weeks), estimated 1RM chart per exercise (Epley), personal records (heaviest
  set, estimated 1RM, best session volume) with a celebration when a 1RM record is broken, and a weekly streak.
- **Health Connect** – optional sync of finished workouts as exercise sessions; edits and deletions are reflected, and
  failed writes stay in a persistent queue and are retried.
- **Settings** – kg/lb, theme (system/light/dark) with dynamic color, in-app language (system/English/Turkish),
  default rest time, weekly streak goal, workout reminders on selected days, CSV export, open-source licenses.

## Architecture

```mermaid
flowchart LR
    subgraph UI["ui (Jetpack Compose)"]
        Screen["Screen<br/>stateless Composables"]
        VM["ViewModel"]
        Screen -- "UiEvent" --> VM
        VM -- "StateFlow of UiState" --> Screen
    end

    subgraph Domain["domain (pure Kotlin)"]
        UseCases["Use cases"]
        Models["Models and calculations<br/>(1RM, records, streak, CSV)"]
        Repos["Repository interfaces"]
    end

    subgraph Data["data (Android)"]
        Impl["Repository implementations"]
        Room[("Room<br/>schema v3")]
        DataStore[("DataStore<br/>settings")]
        Work["WorkManager<br/>reminders"]
        Alarm["AlarmManager<br/>rest timer"]
        HC["Health Connect<br/>sync queue"]
    end

    VM --> UseCases
    VM --> Repos
    UseCases --> Repos
    UseCases --> Models
    Impl -. implements .-> Repos
    Impl --> Room
    Impl --> DataStore
    Impl --> Work
    Impl --> Alarm
    Impl --> HC
```

- **Unidirectional data flow:** each ViewModel exposes a `StateFlow<UiState>` and receives `UiEvent`s; Composables
  are stateless and have light and dark `@Preview`s.
- **domain/** has no Android dependencies: models, repository interfaces, use cases, and the progress and CSV
  calculations, so they are tested as plain JVM code.
- **data/** implements the domain interfaces with Room, DataStore, WorkManager, AlarmManager and Health Connect.
- **Weight is always stored in kilograms**; kg/lb conversion happens only in the UI, so switching units never
  rewrites data.
- **Room schema changes ship with a migration and a migration test** against the exported schemas (`app/schemas/`).
- **Hilt modules** in `di/` bind repositories, the database, DataStore, Health Connect, reminders, the rest alarm,
  an application `CoroutineScope` and a `java.time.Clock` (replaced in tests).

```text
app/
├── schemas/                 # exported Room schemas (v1–v3)
└── src/
    ├── main/java/com/efenlbnt/fitnesslog/
    │   ├── domain/          # model/, repository/ (interfaces), usecase/, export/
    │   ├── data/            # local/ (Room, DAOs, seed), repository/, health/, reminder/, restalarm/, export/
    │   ├── di/              # Hilt modules
    │   └── ui/              # one package per feature (workout, routines, history, progress, exercises,
    │                        #   settings, ...) plus components/, navigation/, theme/
    ├── test/                # JVM tests: domain, ViewModels, Room (Robolectric), Compose flow tests
    └── androidTest/         # device smoke test
```

## Tech stack

Versions come from the Gradle version catalog ([`gradle/libs.versions.toml`](gradle/libs.versions.toml)).

| Area | Choice | Why |
|---|---|---|
| Language | Kotlin 2.4.21 | Coroutines and null safety; stays on 2.4 until Hilt supports Kotlin 2.5 metadata. |
| UI | Jetpack Compose (BOM 2026.12.00), Material 3 | Declarative, state-driven UI with dynamic color on Android 12+. |
| Navigation | Navigation Compose 2.10.2, type-safe routes | `@Serializable` routes make arguments compile-time checked. |
| DI | Hilt 2.61 (+ hilt-work) | Compile-time dependency graph with ViewModel and WorkManager integration. |
| Async | Coroutines 1.11.0 + Flow | Room and DataStore emit Flows, so screens update when data changes. |
| Database | Room 2.8.5 | Compile-time checked SQL, exported schemas and auto-migrations verified by migration tests. |
| Settings | DataStore Preferences 1.3.0 | Asynchronous, transactional replacement for SharedPreferences. |
| Charts | Vico 3.4.0 | Compose-native charts that follow the Material 3 theme. |
| Reminders | WorkManager 2.12.0 | Scheduled work that survives app restarts and device reboots. |
| Rest timer alert | AlarmManager | Fires the "rest over" notification on time while the app is in the background. |
| Health data | Health Connect client 1.1.0 | Standard on-device health store; writes go through an outbox table so failures are retried. |
| Reordering | Reorderable 3.1.0 | Drag-and-drop for lazy lists in Compose. |
| Language switch | AppCompat 1.8.0 | Per-app language down to API 26. |
| Splash | core-splashscreen 1.2.0 | The same splash screen on all supported Android versions. |
| Licenses | AboutLibraries 15.3.0 | License screen generated from the Gradle dependencies at build time. |
| Release | R8 minify + resource shrinking | Smaller release APK. |
| Code quality | ktlint 1.8.0, detekt 1.23.8 | Consistent style and static analysis, enforced in CI. |
| Build | AGP 9.5.3, Gradle 9.9.3 | Current Android toolchain with a single version catalog. |
| Testing | JUnit 4, Turbine, Robolectric 4.18.1, Compose UI test, Room/Hilt/WorkManager testing | Room, Hilt and Compose tests run on the JVM, so CI needs no emulator. |

## Testing

550+ JVM unit tests run with `./gradlew testDebugUnitTest`:

- **Domain:** use cases, estimated 1RM, personal records, weekly volume and streak, unit conversion, CSV writer.
- **ViewModels and Flows:** state and event tests with kotlinx-coroutines-test, Turbine for Flow assertions, and fake
  repositories that have their own tests.
- **Room:** DAO and repository tests on an in-memory database under Robolectric; `MigrationTest` migrates the
  exported schemas v1 → v2 → v3.
- **Compose UI (Robolectric + Hilt):** flow tests that run the whole app on an in-memory database: workout logging,
  routines, history delete and undo, and the critical path *start workout → log a set → finish → see it in history*.
  Screen tests cover progress, settings and the exercise editor sheet.
- **Background work:** reminder scheduling and worker, rest alarm, Health Connect mapping and sync runner.

A device smoke test runs with `./gradlew connectedDebugAndroidTest`.

CI ([`.github/workflows/android.yml`](.github/workflows/android.yml)) runs on every push and pull request to `main`:
ktlint + detekt, unit tests, and debug + release builds.

## Build and run

Requirements:

- JDK 21 (the Gradle daemon is pinned to Temurin 21 and downloaded automatically if it is missing)
- Android SDK with platform `android-37.1`; outside Android Studio, set `ANDROID_HOME` or `sdk.dir` in
  `local.properties`

```bash
git clone https://github.com/efenlbnt/fitness-log.git
cd fitness-log

./gradlew assembleDebug                  # build
./gradlew testDebugUnitTest              # unit tests
./gradlew connectedDebugAndroidTest      # device/emulator tests
./gradlew ktlintCheck detekt             # lint
```

Debug builds have a **Generate sample data** option in Settings (12 weeks of workouts and 3 routines) for trying the
charts. It replaces existing workouts and routines.

### Release signing

Without signing config, `./gradlew assembleRelease` produces an unsigned APK. To sign locally:

```bash
keytool -genkeypair -v -keystore release.keystore -alias fitness-log -keyalg RSA -keysize 2048 -validity 10000
cp keystore.properties.example keystore.properties   # then fill in the passwords
./gradlew assembleRelease
```

`keystore.properties` and `*.keystore` are gitignored.

Pushing a `v*` tag runs [`.github/workflows/release.yml`](.github/workflows/release.yml): lint and unit tests, a
signed release APK, and a GitHub Release with the matching section of [`CHANGELOG.md`](CHANGELOG.md) as notes. The tag
must match `versionName` in `app/build.gradle.kts`. The workflow needs these repository secrets:

| Secret | Value |
|---|---|
| `SIGNING_KEYSTORE_BASE64` | The keystore file, base64-encoded |
| `SIGNING_STORE_PASSWORD` | Keystore password |
| `SIGNING_KEY_ALIAS` | Key alias |
| `SIGNING_KEY_PASSWORD` | Key password |

With the GitHub CLI, the keystore secret can be set straight from the file:

```bash
base64 -i release.keystore | gh secret set SIGNING_KEYSTORE_BASE64
```

Then tag the release:

```bash
git tag v1.0.0
git push origin v1.0.0
```

## CSV export

Settings → **Export workouts as CSV** writes one row per completed set: UTF-8 with BOM, comma-separated, dot as decimal separator,
weights in kg, fixed English column names. It opens directly in Google Sheets and in Excel with an English locale.
In Excel with a Turkish (or other comma-decimal) regional setting, double-clicking the file may put everything in one
column; use **Data → From Text/CSV** and choose comma as the delimiter instead.

## Known limitations

- No cloud backup or sync between devices; Health Connect sync is write-only.
- Health Connect receives one exercise session per workout, without individual sets.
- Records and the 1RM chart cover weight × reps exercises only (not bodyweight or timed exercises).
- No supersets or drop sets.
- Editing a past workout cannot add exercises or change its date.
- The instrumented test is a smoke test; the full UI flows run on Robolectric.

## Project process

The app was built in ten planned steps ([`docs/plan/`](docs/plan/)), with progress and design decisions recorded in
[`docs/PROGRESS.md`](docs/PROGRESS.md) (both in Turkish).

## License

[MIT](LICENSE) © 2026 efenlbnt
