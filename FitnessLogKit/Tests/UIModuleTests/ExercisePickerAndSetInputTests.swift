import Domain
import Foundation
import TestSupport
import Testing

@testable import UI

/// Egzersiz seçicinin seçim kuralları ve set alanlarının giriş filtresi.
@MainActor
struct ExercisePickerAndSetInputTests {
    @Test func selectionKeepsOrderAndSurvivesSearch() async throws {
        let repository = FakeExerciseRepository()
        for name in ["Bench Press", "Squat", "Deadlift"] {
            _ = try await repository.addExercise(
                Exercise(name: name, muscleGroup: .quads, equipment: .barbell, type: .weightReps, isCustom: false))
        }
        let viewModel = ExercisePickerViewModel(repository: repository, locale: Locale(identifier: "en_US"))
        let observation = Task { await viewModel.observeExercises() }
        defer { observation.cancel() }
        try await eventually { viewModel.uiState.content != .loading }

        viewModel.toggle(id: 3)
        viewModel.toggle(id: 1)
        viewModel.query = "squat"
        viewModel.toggle(id: 2)
        #expect(viewModel.uiState.selectedIds == [3, 1, 2])

        viewModel.toggle(id: 1)
        #expect(viewModel.uiState.selectedIds == [3, 2])
    }

    @Test(arguments: ["", "82", "82,", "82,5", "82.25", "0"])
    func weightFieldAcceptsUpToTwoDecimals(text: String) {
        #expect(SetField.weight.accepts(text))
    }

    @Test(arguments: ["82,555", "8a", ",5", "82.5.1", "-1"])
    func weightFieldRejectsInvalidInput(text: String) {
        #expect(!SetField.weight.accepts(text))
    }

    @Test func repsAndDurationFieldsAcceptDigitsOnly() {
        #expect(SetField.reps.accepts("12"))
        #expect(!SetField.reps.accepts("1.5"))
        #expect(SetField.duration.accepts("90"))
        #expect(SetField.duration.accepts("1:3"))
        #expect(!SetField.duration.accepts("1:300"))
    }

    @Test func rejectedEditKeepsTheLongestValidAppendOrThePreviousText() {
        // Hızlı yazımda birkaç tuş tek değişiklik olarak gelebilir.
        #expect(SetField.weight.accepted("82.555", previous: "8") == "82.55")
        #expect(SetField.weight.accepted("82.5", previous: "82") == "82.5")
        #expect(SetField.weight.accepted("8a2", previous: "82") == "82")
        #expect(SetField.reps.accepted("12x", previous: "1") == "12")
    }

    @Test func storedValuesAreShownInTheLocaleFormat() {
        let set = WorkoutSet(position: 0, weightKg: 82.5, reps: 8, durationSec: 90)

        let text = SetInputText(set, unit: .kg, locale: Locale(identifier: "tr_TR"))

        #expect(text == SetInputText(weight: "82,5", reps: "8", duration: "90"))
    }

    @Test func storedWeightIsShownInTheSelectedUnit() {
        let set = WorkoutSet(position: 0, weightKg: 135 * WeightUnit.kgPerLb, reps: 8)

        let text = SetInputText(set, unit: .lb, locale: Locale(identifier: "en_US"))

        #expect(text.weight == "135")
        #expect(set.with(.weight, parsedFrom: "135", unit: .lb).weightKg == 135 * WeightUnit.kgPerLb)
    }
}

extension SetInputText {
    fileprivate init(weight: String, reps: String, duration: String) {
        self.init()
        self.weight = weight
        self.reps = reps
        self.duration = duration
    }
}
