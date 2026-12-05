# Changelog

All notable changes to this project are documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

## [1.0.0] - 2026-12-05

First public release.

### Added

- Exercise library with 64 built-in exercises (English and Turkish names), search and muscle-group filter.
- Custom exercises: add, edit and delete; exercises used in a workout or routine are archived instead of deleted.
- Active workout logging: add exercises, log weight, reps or duration per set, finish or discard the workout.
- Set hints from the previous workout of the same exercise.
- Rest timer after each completed set (±15 s, skip) with a notification when the app is in the background.
- Routines (workout templates) with target sets, reps and rest per exercise, and drag-and-drop reordering.
- Start a workout from a routine; save a finished workout as a routine.
- Workout history with a monthly calendar and list.
- Workout detail with duration and volume; edit name, note and sets.
- Delete a workout from the history with undo.
- Progress screen: weekly volume chart, estimated 1RM chart per exercise and weekly streak.
- Personal records (heaviest set, estimated 1RM, best session volume) with a celebration for a new 1RM record.
- Optional Health Connect sync of finished workouts; edits and deletions are reflected, failed writes are retried.
- kg/lb units on all screens (weights are always stored in kg).
- Theme setting (system, light, dark) with dynamic color on Android 12+.
- In-app language: system, English or Turkish.
- Default rest time and weekly streak goal settings.
- Workout reminders on selected days and time, skipped on days with a workout.
- CSV export of all finished workouts.
- About section and open-source licenses screen.
- Adaptive launcher icon, splash screen and navigation transitions.
- Empty and loading states on list screens.
- A clear error message instead of a crash when saving fails.
- Signed release APK published to GitHub Releases on version tags.

[Unreleased]: https://github.com/efenlbnt/fitness-log/compare/v1.0.0...HEAD
[1.0.0]: https://github.com/efenlbnt/fitness-log/releases/tag/v1.0.0
