import Domain
import Foundation
import TestSupport
import Testing

@testable import UI

/// Egzersiz seçicinin seçim kuralları; temel sıra/arama/kaldırma akışı `ExercisePickerAndSetInputTests`'te.
@MainActor
struct ExercisePickerViewModelTests {
    private let repository = FakeExerciseRepository()

    @Test func searchWithoutResultsKeepsTheSelection() async throws {
        let (viewModel, observation) = try await observedPicker(names: ["Bench Press", "Squat"])
        defer { observation.cancel() }
        viewModel.toggle(id: 2)
        viewModel.toggle(id: 1)

        viewModel.query = "zzz"
        #expect(viewModel.uiState.content == .noResults)
        #expect(viewModel.uiState.selectedIds == [2, 1])

        viewModel.query = ""
        #expect(viewModel.uiState.selectedIds == [2, 1])
    }

    @Test func exerciseRemovedFromTheLibraryLeavesTheSelection() async throws {
        let (viewModel, observation) = try await observedPicker(names: ["Bench Press", "Squat", "Deadlift"])
        defer { observation.cancel() }
        viewModel.toggle(id: 3)
        viewModel.toggle(id: 1)
        viewModel.toggle(id: 2)

        _ = try await repository.deleteOrArchive(id: 1)

        try await eventually { viewModel.uiState.selectedIds == [3, 2] }
    }

    @Test func emptyLibraryIsReported() async throws {
        let (viewModel, observation) = try await observedPicker(names: [])
        defer { observation.cancel() }

        #expect(viewModel.uiState.content == .emptyLibrary)
        #expect(viewModel.uiState.selectedIds.isEmpty)
    }

    /// `names`'li egzersizlerle (id'ler 1'den sırayla) dolu kütüphaneyi gözleyen seçici ve gözlem görevi.
    private func observedPicker(names: [String]) async throws -> (ExercisePickerViewModel, Task<Void, Never>) {
        for name in names {
            _ = try await addLibraryExercise(name, to: repository)
        }
        let viewModel = ExercisePickerViewModel(repository: repository, locale: Locale(identifier: "en_US"))
        let observation = Task { await viewModel.observeExercises() }
        try await eventually { viewModel.uiState.content != .loading }
        return (viewModel, observation)
    }
}
