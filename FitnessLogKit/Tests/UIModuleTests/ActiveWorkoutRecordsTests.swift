import Domain
import Foundation
import TestSupport
import Testing

@testable import UI

/// `ActiveWorkoutViewModel`: antrenman bitince yeni rekor tespiti (spec §8). Kutlama yalnızca 1RM rekorunda ve
/// rozetleri kırılan tüm rekorları listeler; önce kutlama, kapatılınca "Antrenman kaydedildi". Kurulum ve yardımcılar
/// `ActiveWorkoutViewModelStateTests.swift`'te.
extension ActiveWorkoutViewModelStateTests {
    @Test func oneRepMaxRecordCelebratesAndShowsTheSavedMessageOnlyAfterDismissal() async throws {
        // Önceki: 60 × 5 (1RM 70, hacim 300). Şimdi 60 × 8: 1RM 76 ve hacim 480 rekor; en ağır set eşit, rekor değil.
        let benchId = try await addBenchPress()
        try await addPreviousWorkout(exerciseId: benchId, weightKg: 60, reps: 5)
        let viewModel = makeViewModel()

        let workoutId = try await finish(viewModel, benchId: benchId, weight: "60", reps: "8")

        let celebration = try #require(viewModel.uiState.celebration)
        #expect(celebration.id == workoutId)
        #expect(Set(celebration.badges.map(\.type)) == [.estimatedOneRepMax, .workoutVolume])
        #expect(celebration.badges.count == 2)
        #expect(celebration.badges.allSatisfy { $0.exerciseName == "Bench Press" })
        #expect(viewModel.uiState.message == nil)
        #expect(viewModel.uiState.saveAsRoutineOffer == nil)

        viewModel.onEvent(.celebrationDismissed)

        #expect(viewModel.uiState.celebration == nil)
        #expect(viewModel.uiState.message?.kind == .workoutSaved(workoutId: workoutId, name: nil))
        #expect(viewModel.uiState.saveAsRoutineOffer?.workoutId == workoutId)

        // Kapatma ikinci kez gelirse (ör. kaydırma + düğme) mesaj yeniden gösterilmez.
        let messageId = viewModel.uiState.message?.id
        viewModel.onEvent(.celebrationDismissed)
        #expect(viewModel.uiState.message?.id == messageId)
    }

    @Test func startingANewWorkoutDropsAPendingCelebrationAndItsSavedMessage() async throws {
        let benchId = try await addBenchPress()
        try await addPreviousWorkout(exerciseId: benchId, weightKg: 60, reps: 5)
        let viewModel = makeViewModel()
        _ = try await finish(viewModel, benchId: benchId, weight: "60", reps: "8")
        #expect(viewModel.uiState.celebration != nil)
        let observation = Task { await viewModel.observeActiveWorkout() }
        defer { observation.cancel() }
        try await eventually { viewModel.uiState.content == .noActiveWorkout }

        _ = try await StartWorkout(repository: workouts, clock: clock)()
        try await eventually { active(viewModel) != nil }

        #expect(viewModel.uiState.celebration == nil)
        // Geç gelen kapatma eski antrenmanın "Antrenman kaydedildi" mesajını göstermez.
        viewModel.onEvent(.celebrationDismissed)
        #expect(viewModel.uiState.message == nil)
    }

    @Test func recordWithoutOneRepMaxShowsNoCelebrationAndTheSavedMessageDirectly() async throws {
        // Önceki: 50 × 10 (1RM ≈ 66,7, hacim 500). Şimdi 55 × 1: yalnız en ağır set rekoru (1RM 55, hacim 55).
        let benchId = try await addBenchPress()
        try await addPreviousWorkout(exerciseId: benchId, weightKg: 50, reps: 10)
        let viewModel = makeViewModel()

        let workoutId = try await finish(viewModel, benchId: benchId, weight: "55", reps: "1")

        #expect(viewModel.uiState.celebration == nil)
        #expect(viewModel.uiState.message?.kind == .workoutSaved(workoutId: workoutId, name: nil))
    }

    @Test func noNewRecordShowsTheSavedMessageDirectly() async throws {
        // Eşitlik rekor değildir.
        let benchId = try await addBenchPress()
        try await addPreviousWorkout(exerciseId: benchId, weightKg: 60, reps: 5)
        let viewModel = makeViewModel()

        let workoutId = try await finish(viewModel, benchId: benchId, weight: "60", reps: "5")

        #expect(viewModel.uiState.celebration == nil)
        #expect(viewModel.uiState.message?.kind == .workoutSaved(workoutId: workoutId, name: nil))
    }

    @Test func firstWorkoutOfAnExerciseBreaksNoRecord() async throws {
        let benchId = try await addBenchPress()
        let viewModel = makeViewModel()

        let workoutId = try await finish(viewModel, benchId: benchId, weight: "100", reps: "5")

        #expect(viewModel.uiState.celebration == nil)
        #expect(viewModel.uiState.message?.kind == .workoutSaved(workoutId: workoutId, name: nil))
    }

    @Test func failedRecordDetectionStillShowsTheSavedMessage() async throws {
        let benchId = try await addBenchPress()
        try await addPreviousWorkout(exerciseId: benchId, weightKg: 60, reps: 5)
        let repository = StubWorkoutRepository(base: workouts)
        repository.setFailsFinishedWorkoutsRead(true)
        let viewModel = makeViewModel(repository: repository)

        let workoutId = try await finish(viewModel, benchId: benchId, weight: "60", reps: "8")

        #expect(viewModel.uiState.celebration == nil)
        #expect(viewModel.uiState.message?.kind == .workoutSaved(workoutId: workoutId, name: nil))
        #expect(try await firstValue(workouts.observeWorkout(id: workoutId))??.finishedAt != nil)
    }

    // MARK: - Yardımcılar

    /// Bir gün önce başlamış, `exerciseId`'yi tek tamamlanmış setle içeren bitmiş antrenman.
    private func addPreviousWorkout(exerciseId: Int64, weightKg: Double, reps: Int) async throws {
        try await addFinishedWorkout(
            startedAt: now.addingTimeInterval(-86_400), exerciseId: exerciseId,
            sets: [completedSet(weightKg: weightKg, reps: reps)], to: workouts)
    }

    /// Bench Press'li antrenman başlatır, ilk seti `weight` × `reps` ile tamamlar ve bitirir; antrenmanın id'si.
    private func finish(_ viewModel: ActiveWorkoutViewModel, benchId: Int64, weight: String, reps: String)
        async throws -> Int64
    {
        let observation = try await activeSession(viewModel, picking: [benchId])
        defer { observation.cancel() }
        let setId = try #require(firstSet(viewModel)?.id)
        let workoutId = try #require(active(viewModel)?.workoutId)
        viewModel.onEvent(.setTextChanged(setId: setId, field: .weight, text: weight))
        viewModel.onEvent(.setTextChanged(setId: setId, field: .reps, text: reps))
        viewModel.onEvent(.completeTapped(setId: setId))
        viewModel.onEvent(.finishTapped)
        viewModel.onEvent(.finishConfirmed)
        await viewModel.lastWrite?.value
        try await eventually { viewModel.uiState.content == .noActiveWorkout }
        return workoutId
    }
}
