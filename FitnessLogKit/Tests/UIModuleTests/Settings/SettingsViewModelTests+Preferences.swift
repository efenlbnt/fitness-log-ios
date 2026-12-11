import Domain
import Foundation
import TestSupport
import Testing

@testable import UI

/// Ayarlar ekranının kullanıcı ayarları, hatırlatıcı ve CSV dışa aktarma olayları (spec §10); fikstür
/// `SettingsViewModelTests`'te.
extension SettingsViewModelTests {
    @Test func startsWithTheStoredSettingsAndFollowsThem() async throws {
        settings.setWeightUnit(.lb)

        try await withViewModel { viewModel in
            // İlk değer senkron okunur.
            #expect(viewModel.uiState.settings?.weightUnit == .lb)

            settings.setTheme(.dark)
            try await eventually { viewModel.uiState.settings?.theme == .dark }
        }
    }

    @Test func preferenceEventsWriteTheSettings() async throws {
        try await withViewModel { viewModel in
            await send(.weightUnitSelected(.lb), to: viewModel)
            await send(.themeSelected(.light), to: viewModel)
            await send(.defaultRestSelected(0), to: viewModel)
            await send(.weeklyStreakTargetChanged(6), to: viewModel)

            let expected = UserSettings(weightUnit: .lb, theme: .light, defaultRestSec: 0, weeklyStreakTargetDays: 6)
            #expect(settings.current == expected)
            try await eventually { viewModel.uiState.settings == expected }
        }
    }

    // MARK: - Hatırlatıcı

    @Test func turningTheReminderOnAsksPermissionThenSelectsToday() async throws {
        reminders.authorization = .notDetermined

        try await withViewModel { viewModel in
            await send(.reminderToggled(true), to: viewModel)

            #expect(reminders.authorizationRequests == 1)
            #expect(settings.current.reminder == ReminderSettings(isEnabled: true, days: [.thursday]))
            // Gözlem eski bir değeri yeniden yayabilir; ekran yeni değere yakınsar.
            try await eventually { viewModel.uiState.settings?.reminder.isEnabled == true }
            #expect(viewModel.uiState.message == nil)
        }
    }

    @Test func turningTheReminderOnKeepsTheChosenDays() async throws {
        settings.updateReminder { _ in ReminderSettings(days: [.monday, .friday], hour: 7, minute: 30) }

        try await withViewModel { viewModel in
            await send(.reminderToggled(true), to: viewModel)

            #expect(
                settings.current.reminder
                    == ReminderSettings(isEnabled: true, days: [.monday, .friday], hour: 7, minute: 30))
        }
    }

    /// İzin verilmezse hatırlatıcı kapalı kalır (gün seçilmez) ve mesaj sistem Ayarları'na yönlendirir.
    @Test func refusedPermissionKeepsTheReminderOffAndShowsTheMessage() async throws {
        reminders.authorization = .notDetermined
        reminders.authorizationAfterRequest = .denied

        try await withViewModel { viewModel in
            await send(.reminderToggled(true), to: viewModel)

            #expect(reminders.authorizationRequests == 1)
            #expect(settings.current.reminder == ReminderSettings())
            #expect(viewModel.uiState.settings?.reminder.isEnabled == false)
            #expect(viewModel.uiState.message?.kind == .notificationPermissionDenied)
        }
    }

    /// Reddedilmiş izin bir daha sorulmaz; her açma denemesinde mesaj yeniden gösterilir.
    @Test func previouslyDeniedPermissionShowsTheMessageAgainWithoutAsking() async throws {
        reminders.authorization = .denied

        try await withViewModel { viewModel in
            await send(.reminderToggled(true), to: viewModel)
            let first = try #require(viewModel.uiState.message)
            await send(.messageDismissed(id: first.id), to: viewModel)
            await send(.reminderToggled(true), to: viewModel)

            #expect(reminders.authorizationRequests == 0)
            #expect(!settings.current.reminder.isEnabled)
            #expect(viewModel.uiState.message?.kind == .notificationPermissionDenied)
            #expect(viewModel.uiState.message?.id != first.id)
        }
    }

    @Test func dayAndTimeEventsUpdateTheReminder() async throws {
        settings.updateReminder { _ in ReminderSettings(isEnabled: true, days: [.monday]) }

        try await withViewModel { viewModel in
            await send(.reminderDayToggled(.wednesday), to: viewModel)
            await send(.reminderDayToggled(.monday), to: viewModel)
            await send(.reminderTimeChanged(hour: 6, minute: 45), to: viewModel)

            #expect(
                settings.current.reminder == ReminderSettings(isEnabled: true, days: [.wednesday], hour: 6, minute: 45))
        }
    }

    // MARK: - CSV

    /// 0 antrenmanda da yalnızca başlıklı dosya kaydedilir ve mesaj bunu söyler (Android ile aynı).
    @Test func exportWithoutWorkoutsSavesTheHeaderOnly() async throws {
        try await withViewModel { viewModel in
            await send(.exportTapped, to: viewModel)

            let export = try #require(viewModel.uiState.pendingExport)
            #expect(export.fileName == "fitness-log-1970-01-01.csv")
            #expect(export.workoutCount == 0)
            let expected = WorkoutCsv.make([], timeZone: .gmt, locale: Locale(identifier: "en_US"))
            #expect(export.data == expected.data)
            #expect(!viewModel.uiState.isExporting)

            await send(.exportSaved, to: viewModel)
            #expect(viewModel.uiState.pendingExport == nil)
            #expect(viewModel.uiState.message?.kind == .exported(workoutCount: 0))
        }
    }

    /// Yalnızca tamamlanmış seti olan bitmiş antrenmanlar sayılır.
    @Test func exportCountsTheWrittenWorkouts() async throws {
        let bench = try await addLibraryExercise("Bench Press", to: FakeExerciseRepository(store: store))
        for start in [0.0, 86_400] {
            try await addFinishedWorkout(
                startedAt: Date(timeIntervalSince1970: start), exerciseId: bench,
                sets: [completedSet(weightKg: 100, reps: 5)], to: workouts)
        }
        _ = try await finishedWorkout()  // Setsiz: yazılmaz.

        try await withViewModel { viewModel in
            await send(.exportTapped, to: viewModel)
            #expect(viewModel.uiState.pendingExport?.workoutCount == 2)

            await send(.exportSaved, to: viewModel)
            #expect(viewModel.uiState.message?.kind == .exported(workoutCount: 2))
        }
    }

    @Test func cancellingTheExportShowsNothing() async throws {
        try await withViewModel { viewModel in
            await send(.exportTapped, to: viewModel)
            await send(.exportCancelled, to: viewModel)

            #expect(viewModel.uiState.pendingExport == nil)
            #expect(viewModel.uiState.message == nil)
        }
    }

    @Test func exportFailuresShowTheGenericError() async throws {
        let failing = StubWorkoutRepository(base: workouts)
        failing.setFailsFinishedWorkoutsRead(true)

        try await withViewModel(workoutRepository: failing) { viewModel in
            await send(.exportTapped, to: viewModel)
            #expect(viewModel.uiState.pendingExport == nil)
            #expect(viewModel.uiState.message?.kind == .genericError)
            #expect(!viewModel.uiState.isExporting)
        }

        try await withViewModel { viewModel in
            await send(.exportTapped, to: viewModel)
            await send(.exportFailed("disk full"), to: viewModel)
            #expect(viewModel.uiState.pendingExport == nil)
            #expect(viewModel.uiState.message?.kind == .genericError)
        }
    }
}
