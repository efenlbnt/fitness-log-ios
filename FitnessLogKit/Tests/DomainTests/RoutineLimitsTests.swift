import Foundation
import Testing

@testable import Domain

struct RoutineLimitsTests {
    private func routineExercise(
        type: ExerciseType = .weightReps,
        targetSets: Int = 3,
        targetReps: Int? = nil,
        restSec: Int? = nil
    ) -> RoutineExercise {
        RoutineExercise(
            id: 7,
            exercise: Exercise(
                id: 1, name: "Move", muscleGroup: .chest, equipment: .barbell, type: type, isCustom: false
            ),
            position: 4,
            targetSets: targetSets,
            targetReps: targetReps,
            restSec: restSec
        )
    }

    @Test(arguments: [(-1, 1), (0, 1), (1, 1), (3, 3), (10, 10), (12, 10)])
    func targetSetsIsClamped(input: Int, expected: Int) {
        #expect(RoutineLimits.coerced(routineExercise(targetSets: input)).targetSets == expected)
    }

    @Test(arguments: [(nil, nil), (0, 1), (1, 1), (8, 8), (100, 100), (101, 100)] as [(Int?, Int?)])
    func targetRepsIsClampedOrStaysEmpty(input: Int?, expected: Int?) {
        #expect(RoutineLimits.coerced(routineExercise(targetReps: input)).targetReps == expected)
    }

    @Test(arguments: [(nil, nil), (-5, 0), (0, 0), (90, 90), (600, 600), (601, 600)] as [(Int?, Int?)])
    func restSecIsClampedOrStaysEmpty(input: Int?, expected: Int?) {
        #expect(RoutineLimits.coerced(routineExercise(restSec: input)).restSec == expected)
    }

    @Test func durationExerciseDropsTargetReps() {
        let coerced = RoutineLimits.coerced(routineExercise(type: .duration, targetReps: 10))
        #expect(coerced.targetReps == nil)
    }

    @Test func bodyweightExerciseKeepsTargetReps() {
        #expect(RoutineLimits.coerced(routineExercise(type: .bodyweightReps, targetReps: 10)).targetReps == 10)
    }

    @Test func otherFieldsAreUnchanged() {
        let original = routineExercise(targetSets: 12)
        let coerced = RoutineLimits.coerced(original)
        #expect(coerced.id == original.id)
        #expect(coerced.exercise == original.exercise)
        #expect(coerced.position == original.position)
    }

    @Test func defaultTargetSetsIsInRange() {
        #expect(RoutineLimits.targetSets.contains(RoutineLimits.defaultTargetSets))
    }
}

struct RoutineNameTests {
    @Test func returnsTrimmedName() throws {
        #expect(try RoutineName.validated("  Push Day\n") == "Push Day")
    }

    @Test(arguments: ["", "   ", " \n\t "])
    func blankNameIsEmpty(raw: String) {
        #expect(throws: RoutineNameError.empty) { try RoutineName.validated(raw) }
    }

    @Test func fiftyCharactersIsAccepted() throws {
        let name = String(repeating: "a", count: 50)
        #expect(try RoutineName.validated(name) == name)
    }

    @Test func fiftyOneCharactersIsTooLong() {
        #expect(throws: RoutineNameError.tooLong) {
            try RoutineName.validated(String(repeating: "a", count: 51))
        }
    }

    @Test func lengthIsCheckedAfterTrimming() throws {
        let name = String(repeating: "a", count: 50)
        #expect(try RoutineName.validated("  \(name)  ") == name)
    }

    @Test func lengthCountsCharactersNotUtf16Units() throws {
        let name = String(repeating: "💪", count: 50)
        #expect(try RoutineName.validated(name) == name)
    }
}
