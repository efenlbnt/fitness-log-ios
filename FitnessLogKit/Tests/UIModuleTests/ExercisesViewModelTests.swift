import Domain
import Foundation
import TestSupport
import Testing

@testable import UI

/// Kütüphane ekranının fixture gerektirmeyen saf yardımcıları ve boş kütüphane durumu.
@MainActor
struct ExercisesViewModelTests {
    private let english = Locale(identifier: "en_US")

    @Test(arguments: [
        ("İNCLİNE", "incline"), ("ıncline", "incline"), ("Incline", "incline"), ("  İnc  ", "inc"),
    ])
    func searchNormalizationFoldsTurkishI(input: String, expected: String) {
        #expect(input.normalizedForSearch() == expected)
    }

    @Test func blankQueryMatchesEverything() {
        let exercises = [exercise(1, "Squat", .quads), exercise(2, "Plank", .core)]

        let sections = exerciseSections(exercises, query: "   ", muscleGroup: nil, locale: english)

        #expect(sections.flatMap(\.items).count == 2)
    }

    @Test func emptyLibraryIsReported() async throws {
        let viewModel = ExercisesViewModel(repository: FakeExerciseRepository(), locale: english)
        #expect(viewModel.uiState.content == .loading)

        let observation = Task { await viewModel.observeExercises() }
        defer { observation.cancel() }
        try await eventually { viewModel.uiState.content != .loading }

        #expect(viewModel.uiState.content == .emptyLibrary)
    }

    @Test(arguments: ["en", "tr"])
    func everyMuscleGroupAndEquipmentIsTranslated(language: String) throws {
        let path = try #require(Bundle.module.path(forResource: language, ofType: "lproj"))
        let bundle = try #require(Bundle(path: path))
        let keys = MuscleGroup.allCases.map(\.titleKey) + Equipment.allCases.map(\.titleKey)

        for key in keys {
            #expect(bundle.localizedString(forKey: key, value: nil, table: nil) != key, "\(key) missing in \(language)")
        }
    }

    // MARK: - Yardımcılar

    private func exercise(_ id: Int64, _ name: String, _ group: MuscleGroup) -> Exercise {
        Exercise(id: id, name: name, muscleGroup: group, equipment: .barbell, type: .weightReps, isCustom: false)
    }
}
