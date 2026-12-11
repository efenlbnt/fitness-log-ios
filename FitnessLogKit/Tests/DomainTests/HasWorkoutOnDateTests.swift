import Domain
import Foundation
import TestSupport
import Testing

/// Günler İstanbul saatiyle (UTC+3, yaz saati yok).
struct HasWorkoutOnDateTests {
    private let zone = ReminderTestCalendar("Europe/Istanbul")
    private let workouts = FakeWorkoutRepository(store: InMemoryStore())

    private func has(on local: String) async throws -> Bool {
        try await HasWorkoutOnDate(workoutRepository: workouts)(zone.at(local), calendar: zone.calendar)
    }

    @Test func noWorkoutIsFalse() async throws {
        #expect(try await has(on: "2026-12-07T12:00") == false)
    }

    @Test func activeWorkoutStartedThatDayIsTrue() async throws {
        _ = try await workouts.createWorkout(startedAt: zone.at("2026-12-07T00:00"), name: nil)

        #expect(try await has(on: "2026-12-07T23:59") == true)
        #expect(try await has(on: "2026-12-08T00:00") == false)
        #expect(try await has(on: "2026-12-06T23:59") == false)
    }

    @Test func finishedWorkoutStartedThatDayIsTrue() async throws {
        let id = try await workouts.createWorkout(startedAt: zone.at("2026-12-07T23:30"), name: nil)
        try await workouts.finishWorkout(id: id, finishedAt: zone.at("2026-12-08T00:30"))

        #expect(try await has(on: "2026-12-07T08:00") == true)
        // Başlangıç günü sayılır, bitiş günü değil.
        #expect(try await has(on: "2026-12-08T08:00") == false)
    }

    @Test func activeWorkoutStartedTheDayBeforeIsFalse() async throws {
        _ = try await workouts.createWorkout(startedAt: zone.at("2026-12-06T23:00"), name: nil)

        #expect(try await has(on: "2026-12-07T08:00") == false)
    }
}
