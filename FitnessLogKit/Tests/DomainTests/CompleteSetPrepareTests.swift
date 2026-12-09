import Foundation
import Testing

@testable import Domain

/// `CompleteSet.prepare` saf kuralı; kaydetme ve use case akışı T4'te fake'lerle test edilir.
struct CompleteSetPrepareTests {
    @Test func fillsEmptyFieldsFieldByFieldFromHint() {
        let typedWeightOnly = WorkoutSet(id: 1, position: 0, weightKg: 80)
        let hint = WorkoutSet(position: 0, weightKg: 60, reps: 8)

        let result = CompleteSet.prepare(typedWeightOnly, type: .weightReps, hint: hint)

        #expect(result == .completed(WorkoutSet(id: 1, position: 0, weightKg: 80, reps: 8, completed: true)))
    }

    @Test func reportsRequiredFieldsTheHintCannotFill() {
        let result = CompleteSet.prepare(
            WorkoutSet(id: 1, position: 0), type: .weightReps, hint: WorkoutSet(position: 0, reps: 8)
        )

        #expect(result == .missingValues([.weight]))
        #expect(
            CompleteSet.prepare(WorkoutSet(position: 0), type: .weightReps, hint: nil)
                == .missingValues([.weight, .reps]))
    }

    @Test func bodyweightRepsNeedsOnlyReps() {
        let result = CompleteSet.prepare(WorkoutSet(position: 0, reps: 10), type: .bodyweightReps, hint: nil)

        #expect(result == .completed(WorkoutSet(position: 0, reps: 10, completed: true)))
    }

    @Test func durationFillsOnlyDuration() {
        let hint = WorkoutSet(position: 0, weightKg: 10, reps: 5, durationSec: 60)

        let result = CompleteSet.prepare(WorkoutSet(position: 0), type: .duration, hint: hint)

        #expect(result == .completed(WorkoutSet(position: 0, durationSec: 60, completed: true)))
        #expect(CompleteSet.prepare(WorkoutSet(position: 0), type: .duration, hint: nil) == .missingValues([.duration]))
    }
}
