#if canImport(HealthKit)
    import Domain
    import Foundation
    import HealthKit
    import Testing

    @testable import DataLayer

    /// `HKWorkout` eşlemesi (spec §9); HealthKit deposu gerekmez.
    struct HealthKitWorkoutMappingTests {
        private let start = Date(timeIntervalSince1970: 1_700_000_000)
        private let istanbul = TimeZone(identifier: "Europe/Istanbul") ?? .gmt

        @Test func metadataHasSyncIdentifierVersionManualEntryTimeZoneNameAndNote() throws {
            let workout = Workout(
                id: 42, startedAt: start, finishedAt: start.addingTimeInterval(3_600), name: "Push", note: "Good")

            let metadata = HealthKitWorkoutMapping.metadata(
                for: workout, version: 1_700_000_000_123, timeZone: istanbul)

            #expect(metadata.count == 6)
            #expect(metadata[HKMetadataKeySyncIdentifier] as? String == "workout-42")
            #expect((metadata[HKMetadataKeySyncVersion] as? NSNumber)?.int64Value == 1_700_000_000_123)
            #expect((metadata[HKMetadataKeyWasUserEntered] as? NSNumber)?.boolValue == true)
            #expect(metadata[HKMetadataKeyTimeZone] as? String == "Europe/Istanbul")
            #expect(metadata[HealthKitWorkoutMapping.nameKey] as? String == "Push")
            #expect(metadata[HealthKitWorkoutMapping.noteKey] as? String == "Good")
        }

        @Test(arguments: [nil, "", "  \n"])
        func blankNameAndNoteAreNotWritten(text: String?) {
            let workout = Workout(id: 1, startedAt: start, finishedAt: start, name: text, note: text)

            let metadata = HealthKitWorkoutMapping.metadata(for: workout, version: 1, timeZone: istanbul)

            #expect(metadata[HealthKitWorkoutMapping.nameKey] == nil)
            #expect(metadata[HealthKitWorkoutMapping.noteKey] == nil)
            #expect(metadata.count == 4)
        }

        @Test func endIsFinishedAtWhenAfterStart() {
            let finishedAt = start.addingTimeInterval(0.001)

            #expect(HealthKitWorkoutMapping.endDate(startedAt: start, finishedAt: finishedAt) == finishedAt)
        }

        @Test(arguments: [0.0, -60.0])
        func endIsOneSecondAfterStartWhenFinishedAtIsNotAfterStart(offset: Double) {
            let end = HealthKitWorkoutMapping.endDate(startedAt: start, finishedAt: start.addingTimeInterval(offset))

            #expect(end == start.addingTimeInterval(1))
        }
    }
#endif
