import Foundation
import Testing

@testable import Domain

struct PersonalRecordsTests {
    @Test func oneRepMaxOfSingleRepIsTheWeightItself() {
        #expect(estimatedOneRepMaxKg(weightKg: 100, reps: 1) == 100)
        #expect(estimatedOneRepMaxKg(weightKg: 102.5, reps: 1) == 102.5)
    }

    @Test func oneRepMaxOfSeveralRepsFollowsEpley() {
        // 100 × (1 + 10/30), 60 × (1 + 5/30), 62.5 × (1 + 8/30)
        #expect(abs(estimatedOneRepMaxKg(weightKg: 100, reps: 10) - 133.333_333) < 1e-5)
        #expect(abs(estimatedOneRepMaxKg(weightKg: 60, reps: 5) - 70) < 1e-9)
        #expect(abs(estimatedOneRepMaxKg(weightKg: 62.5, reps: 8) - 79.166_667) < 1e-5)
    }

    @Test func epsilonIsTheAndroidValue() {
        #expect(recordEpsilonKg == 1e-6)
    }

    @Test func recordsAreAttributedToTheWorkoutThatSetEachType() {
        // En ağır 120, 1RM 120, hacim 120.
        let heavySingle = finishedWorkout(1, at("2026-11-02"), (bench, [lift(120, 1)]))
        // En ağır 100, 1RM ≈ 126.67, hacim 800.
        let strengthDay = finishedWorkout(2, at("2026-11-04"), (bench, [lift(100, 8)]))
        // En ağır 80, 1RM ≈ 106.67, hacim 1600.
        let volumeDay = finishedWorkout(3, at("2026-11-06"), (bench, [lift(80, 10), lift(80, 10)]))

        let records = PersonalRecords.all(in: [volumeDay, heavySingle, strengthDay])[bench.id]

        #expect(records?.heaviestWeight == RecordValue(valueKg: 120, workoutId: 1, achievedAt: at("2026-11-02")))
        #expect(records?.estimatedOneRepMax.workoutId == 2)
        #expect(records?.workoutVolume == RecordValue(valueKg: 1_600, workoutId: 3, achievedAt: at("2026-11-06")))
    }

    @Test func tieKeepsTheEarliestWorkoutThenTheLowestId() {
        let earliest = finishedWorkout(2, at("2026-11-02"), (bench, [lift(100, 5)]))
        let sameStartHigherId = finishedWorkout(3, at("2026-11-02"), (bench, [lift(100, 5)]))
        let later = finishedWorkout(1, at("2026-11-04"), (bench, [lift(100, 5)]))

        let records = PersonalRecords.all(in: [later, sameStartHigherId, earliest])[bench.id]

        #expect(records?.heaviestWeight.workoutId == 2)
        #expect(records?.estimatedOneRepMax.workoutId == 2)
        #expect(records?.workoutVolume.workoutId == 2)
    }

    @Test func tieWithFloatingPointNoiseKeepsTheEarlierWorkout() {
        // İkisi de 63 kg, ama kayan nokta 62.99999999999999 ve 63.0 verir.
        #expect(estimatedOneRepMaxKg(weightKg: 52.5, reps: 6) > estimatedOneRepMaxKg(weightKg: 45, reps: 12))
        let earlier = finishedWorkout(1, at("2026-11-02"), (bench, [lift(45, 12)]))
        let later = finishedWorkout(2, at("2026-11-04"), (bench, [lift(52.5, 6)]))

        #expect(PersonalRecords.all(in: [later, earlier])[bench.id]?.estimatedOneRepMax.workoutId == 1)
    }

    @Test func onlyCompletedWeightRepsSetsWithBothValuesCount() {
        let workout = finishedWorkout(
            1, at("2026-11-02"),
            (bench, [lift(200, 1, completed: false), WorkoutSet(position: 1, weightKg: 150, completed: true)]),
            (squat, [lift(100, 5, completed: false)]),
            (pullUp, [lift(20, 10)])
        )

        #expect(PersonalRecords.all(in: [workout]).isEmpty)
        #expect(PersonalRecords.all(in: []).isEmpty)
        #expect(PersonalRecords.exercises(in: [workout]).isEmpty)
    }

    @Test func exerciseDoneTwiceInOneWorkoutCountsTogether() {
        let workout = finishedWorkout(
            1, at("2026-11-02"),
            (bench, [lift(100, 5)]),
            (squat, [lift(60, 12)]),
            (bench, [lift(110, 2), lift(60, 12)])
        )

        let records = PersonalRecords.all(in: [workout])[bench.id]

        #expect(records?.heaviestWeight.valueKg == 110)
        #expect(records?.estimatedOneRepMax.valueKg == estimatedOneRepMaxKg(weightKg: 110, reps: 2))
        // 500 + 220 + 720
        #expect(records?.workoutVolume.valueKg == 1_440)
    }

    @Test func exercisesWithRecordsAreMostRecentlyPerformedFirst() {
        let older = finishedWorkout(1, at("2026-11-02"), (squat, [lift(100, 5)]), (bench, [lift(80, 5)]))
        let newer = finishedWorkout(2, at("2026-11-04"), (bench, [lift(80, 5)]))

        #expect(PersonalRecords.exercises(in: [older, newer]).map(\.id) == [bench.id, squat.id])
    }

    @Test func lighterButMoreRepsBreaksOnlyTheOneRepMax() {
        // En ağır 100, 1RM ≈ 116.67, hacim 1500 → en ağır 90, 1RM 120, hacim 900.
        let previous = finishedWorkout(1, at("2026-11-02"), (bench, [lift(100, 5), lift(100, 5), lift(100, 5)]))
        let workout = finishedWorkout(2, at("2026-11-04"), (bench, [lift(90, 10)]))

        let records = NewRecord.detect(in: workout, comparedWith: [previous])

        #expect(records.map(\.type) == [.estimatedOneRepMax])
        #expect(abs((records.first?.valueKg ?? 0) - 120) < 1e-9)
    }

    @Test func allBrokenTypesAreOrderedByFirstExercisePositionThenType() {
        let previous = finishedWorkout(1, at("2026-11-02"), (bench, [lift(100, 5)]), (squat, [lift(140, 5)]))
        let workout = finishedWorkout(
            2, at("2026-11-04"), (squat, [lift(150, 5)]), (bench, [lift(105, 5)]), (squat, [lift(60, 10)])
        )

        let records = NewRecord.detect(in: workout, comparedWith: [previous])

        let types = RecordType.allCases
        #expect(records.map(\.exercise.id) == [squat.id, squat.id, squat.id, bench.id, bench.id, bench.id])
        #expect(records.map(\.type) == types + types)
        // Squat hacmi 750 + 600, önceki 700.
        #expect(records[2].valueKg == 1_350)
        #expect(records[2].previousKg == 700)
    }

    @Test func firstTimeExerciseIsNotARecord() {
        let workout = finishedWorkout(2, at("2026-11-04"), (bench, [lift(100, 5)]))
        let otherExercise = finishedWorkout(1, at("2026-11-02"), (squat, [lift(140, 5)]))

        #expect(NewRecord.detect(in: workout, comparedWith: []).isEmpty)
        #expect(NewRecord.detect(in: workout, comparedWith: [otherExercise, workout]).isEmpty)
    }

    @Test func exactRepeatIsNotARecord() {
        let previous = finishedWorkout(1, at("2026-11-02"), (bench, [lift(100, 5)]))
        let workout = finishedWorkout(2, at("2026-11-04"), (bench, [lift(100, 5)]))

        #expect(NewRecord.detect(in: workout, comparedWith: [previous]).isEmpty)
    }

    @Test func equalOneRepMaxWithFloatingPointNoiseIsNotARecord() {
        // İkisi de 93.33 kg, ama kayan nokta 93.33333333333333 ve 93.33333333333334 verir.
        #expect(estimatedOneRepMaxKg(weightKg: 80, reps: 5) > estimatedOneRepMaxKg(weightKg: 70, reps: 10))
        let previous = finishedWorkout(1, at("2026-11-02"), (bench, [lift(70, 10)]))
        // En ağır 80 > 70; hacim 400 < 700.
        let workout = finishedWorkout(2, at("2026-11-04"), (bench, [lift(80, 5)]))

        #expect(NewRecord.detect(in: workout, comparedWith: [previous]).map(\.type) == [.heaviestWeight])
    }

    @Test func onlyADifferenceBeyondTheEpsilonBeatsARecord() {
        // 0.1 + 0.2 = 0.30000000000000004: kayan nokta gürültüsü rekor kırmaz, epsilon'un hemen üstü kırar.
        #expect(0.1 + 0.2 > 0.3)
        #expect(!(0.1 + 0.2).beatsRecord(0.3))
        #expect(!(100 + recordEpsilonKg).beatsRecord(100))
        #expect((100 + 2 * recordEpsilonKg).beatsRecord(100))
        #expect(!(99.0).beatsRecord(100))
    }

    @Test func equalVolumeWithFloatingPointNoiseIsNotARecord() {
        // 45 lb = 20.41 kg: 20.41 × 2 + 20.41 × 3 = 102.05000000000001, 20.41 × 5 = 102.05.
        #expect(20.41 * 2 + 20.41 * 3 > 20.41 * 5)
        let previous = finishedWorkout(1, at("2026-11-02"), (bench, [lift(20.41, 5)]))
        let workout = finishedWorkout(2, at("2026-11-04"), (bench, [lift(20.41, 2), lift(20.41, 3)]))

        #expect(NewRecord.detect(in: workout, comparedWith: [previous]).isEmpty)
        #expect(PersonalRecords.all(in: [workout, previous])[bench.id]?.workoutVolume.workoutId == 1)
    }

    @Test func onlyWorkoutsStartedStrictlyBeforeAreCompared() {
        let earlier = finishedWorkout(1, at("2026-11-02"), (bench, [lift(100, 5)]))
        let workout = finishedWorkout(2, at("2026-11-04"), (bench, [lift(105, 5)]))
        // Daha ağır ama aynı anda veya sonra başlamış: karşılaştırılsaydı rekor olmazdı.
        let sameStart = finishedWorkout(3, at("2026-11-04"), (bench, [lift(200, 10)]))
        let later = finishedWorkout(4, at("2026-11-06"), (bench, [lift(200, 10)]))

        let records = NewRecord.detect(in: workout, comparedWith: [later, sameStart, workout, earlier])

        #expect(records.map(\.type) == RecordType.allCases)
        #expect(records.map(\.previousKg) == [100, estimatedOneRepMaxKg(weightKg: 100, reps: 5), 500])
    }
}
