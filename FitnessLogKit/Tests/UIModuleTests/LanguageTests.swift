import Domain
import Foundation
import TestSupport
import Testing

@testable import UI

/// Dil ve o dilde beklenen sıralı adlar. İngilizce ve Türkçe sıra farklıdır; "Çömelme" Türkçe sırada C ile D
/// arasındadır.
private let languages = [
    ("en", ["Bench Press", "Dips", "Pull-up", "Squat"]),
    ("tr", ["Barfiks", "Çömelme", "Dips", "Göğüs Pres"]),
]

/// Dil değişimi (spec §10 [iOS]): dil değişince uygulama yeniden başlar ve ViewModel'ler yeni `locale` ile kurulur.
/// Burada kütüphane dışındaki sıralı egzersiz listelerinin (seçici, İlerleme'deki egzersiz seçimi) adları ve sırayı
/// kurulduğu dile göre verdiği doğrulanır; kütüphane `ExerciseLibrarySearchTests`'te.
@MainActor
struct LanguageTests {
    private let store = InMemoryStore()
    private let exercises: FakeExerciseRepository
    private let workouts: FakeWorkoutRepository

    init() {
        exercises = FakeExerciseRepository(store: store)
        workouts = FakeWorkoutRepository(store: store)
    }

    @Test(arguments: languages)
    func pickerShowsNamesInTheLanguageAndSortsByThem(language: String, expected: [String]) async throws {
        _ = try await addExercises()
        let viewModel = ExercisePickerViewModel(repository: exercises, locale: Locale(identifier: language))
        let observation = Task { await viewModel.observeExercises() }
        defer { observation.cancel() }
        try await eventually { viewModel.uiState.content != .loading }

        guard case .sections(let sections) = viewModel.uiState.content else {
            Issue.record("expected sections, got \(viewModel.uiState.content)")
            return
        }
        #expect(sections.flatMap { $0.items.map(\.displayName) } == expected)
    }

    @Test(arguments: languages)
    func progressExerciseChoiceShowsNamesInTheLanguageAndSortsByThem(
        language: String, expected: [String]
    ) async throws {
        for id in try await addExercises() {
            try await addFinishedWorkout(
                startedAt: istanbulDate(2026, 12, 14, hour: 7), exerciseId: id,
                sets: [completedSet(weightKg: 50, reps: 5)], to: workouts)
        }
        let viewModel = ProgressViewModel(
            repository: workouts, clock: .fixed(istanbulDate(2026, 12, 15, hour: 12)),
            calendar: historyCalendar(), locale: Locale(identifier: language))
        let observation = Task { await viewModel.observeWorkouts() }
        defer { observation.cancel() }
        try await eventually {
            if case .loaded = viewModel.uiState.content { true } else { false }
        }

        guard case .loaded(let overview) = viewModel.uiState.content else { return }
        #expect(overview.exercises.map(\.displayName) == expected)
    }

    /// Aynı kas grubunda dört yerleşik egzersiz; id'leri.
    private func addExercises() async throws -> [Int64] {
        var ids: [Int64] = []
        for (name, nameTr) in [
            ("Squat", "Çömelme"), ("Bench Press", "Göğüs Pres"), ("Pull-up", "Barfiks"), ("Dips", "Dips"),
        ] {
            ids.append(
                try await exercises.addExercise(
                    Exercise(
                        name: name, nameTr: nameTr, muscleGroup: .fullBody, equipment: .bodyweight,
                        type: .weightReps, isCustom: false)))
        }
        return ids
    }
}
