import Domain
import Foundation
import Testing

@testable import UI

/// `RecordCelebration`: yalnız 1RM rekorunda kutlama, rozetler ve rekor türü etiketleri (spec §8).
struct RecordCelebrationTests {
    private func record(_ type: RecordType, name: String = "Bench Press", nameTr: String? = "Bench Press TR")
        -> NewRecord
    {
        NewRecord(
            exercise: Exercise(
                name: name, nameTr: nameTr, muscleGroup: .chest, equipment: .barbell, type: .weightReps,
                isCustom: false),
            type: type, valueKg: 100, previousKg: 95)
    }

    @Test func noOneRepMaxRecordMeansNoCelebration() {
        let locale = Locale(identifier: "en_US")
        #expect(RecordCelebration(workoutId: 1, records: [], locale: locale) == nil)
        #expect(
            RecordCelebration(
                workoutId: 1, records: [record(.heaviestWeight), record(.workoutVolume)], locale: locale) == nil)
    }

    @Test func badgesListEveryRecordInOrderWithLocalizedExerciseNames() throws {
        let celebration = try #require(
            RecordCelebration(
                workoutId: 7,
                records: [
                    record(.heaviestWeight), record(.estimatedOneRepMax),
                    record(.workoutVolume, name: "Squat", nameTr: "Squat TR"),
                ],
                locale: Locale(identifier: "tr_TR")))

        #expect(celebration.id == 7)
        #expect(celebration.badges.map(\.type) == [.heaviestWeight, .estimatedOneRepMax, .workoutVolume])
        #expect(celebration.badges.map(\.exerciseName) == ["Bench Press TR", "Bench Press TR", "Squat TR"])
        #expect(celebration.badges.map(\.id) == [0, 1, 2])
    }

    @Test func everyRecordTypeHasAnEnglishAndTurkishLabel() throws {
        for type in RecordType.allCases {
            for language in ["en", "tr"] {
                let path = try #require(Bundle.module.path(forResource: language, ofType: "lproj"))
                let bundle = try #require(Bundle(path: path))
                let label = bundle.localizedString(forKey: type.titleKey, value: nil, table: nil)
                #expect(label != type.titleKey, "\(type) · \(language)")
            }
        }
    }
}
