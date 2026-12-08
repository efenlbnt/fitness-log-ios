import Foundation
import Testing

@testable import Domain

struct ExerciseTests {
    private let builtIn = Exercise(
        name: "Bench Press", nameTr: "Göğüs Pres", muscleGroup: .chest, equipment: .barbell,
        type: .weightReps, isCustom: false
    )
    private let custom = Exercise(
        name: "My Move", muscleGroup: .core, equipment: .other, type: .duration, isCustom: true
    )

    @Test(arguments: ["tr", "tr_TR", "tr-CY"])
    func turkishShowsTurkishName(identifier: String) {
        #expect(builtIn.displayName(for: Locale(identifier: identifier)) == "Göğüs Pres")
    }

    @Test(arguments: ["en", "en_US", "de_DE"])
    func otherLanguagesShowName(identifier: String) {
        #expect(builtIn.displayName(for: Locale(identifier: identifier)) == "Bench Press")
    }

    @Test func turkishFallsBackToNameWhenNoTurkishName() {
        #expect(custom.displayName(for: Locale(identifier: "tr_TR")) == "My Move")
    }
}

struct EnumRawValueTests {
    @Test func muscleGroupRawValuesMatchAndroid() {
        #expect(
            MuscleGroup.allCases.map(\.rawValue) == [
                "CHEST", "BACK", "SHOULDERS", "BICEPS", "TRICEPS", "FOREARMS", "CORE", "QUADS", "HAMSTRINGS",
                "GLUTES", "CALVES", "FULL_BODY",
            ]
        )
    }

    @Test func equipmentRawValuesMatchAndroid() {
        #expect(
            Equipment.allCases.map(\.rawValue) == [
                "BARBELL", "DUMBBELL", "KETTLEBELL", "MACHINE", "CABLE", "BODYWEIGHT", "RESISTANCE_BAND", "OTHER",
            ]
        )
    }

    @Test func exerciseTypeRawValuesMatchAndroid() {
        #expect(ExerciseType.allCases.map(\.rawValue) == ["WEIGHT_REPS", "BODYWEIGHT_REPS", "DURATION"])
    }
}
