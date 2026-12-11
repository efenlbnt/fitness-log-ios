import Domain
import Testing

@testable import UI

struct HealthSyncTriggerRuleTests {
    private let entry = PendingHealthSync(workoutId: 1, version: 10)
    private let other = PendingHealthSync(workoutId: 2, version: 11)

    /// `changes`'i sırayla uygular ve her birinin tetikleyip tetiklemediğini döndürür.
    private func triggers(_ changes: HealthSyncRunner.Change...) -> [Bool] {
        var rule = HealthSyncRunner.TriggerRule()
        return changes.map { rule.apply($0) }
    }

    @Test func startWithSyncOnTriggersOnceBothSourcesHaveEmitted() {
        #expect(triggers(.enabled(true), .pending([])) == [false, true])
        #expect(triggers(.pending([entry]), .enabled(true)) == [false, true])
    }

    @Test func startWithSyncOffDoesNotTriggerNorDoNewEntries() {
        #expect(triggers(.enabled(false), .pending([]), .pending([entry])) == [false, false, false])
    }

    @Test func turningSyncOnTriggersAndTurningItOffDoesNot() {
        #expect(
            triggers(.enabled(false), .pending([entry]), .enabled(true), .enabled(false))
                == [false, false, true, false]
        )
    }

    @Test func newEntryOrNewVersionWhileSyncIsOnTriggers() {
        let requeued = PendingHealthSync(workoutId: 1, version: 12)

        #expect(
            triggers(.enabled(true), .pending([entry]), .pending([entry, other]), .pending([requeued, other]))
                == [false, true, true, true]
        )
    }

    /// "Senkronlandı" (`deleteIfVersion`) tetik değil: yoksa her senkron yeni bir çalıştırma başlatırdı.
    @Test func removingEntriesDoesNotTrigger() {
        #expect(
            triggers(.enabled(true), .pending([entry, other]), .pending([entry]), .pending([]))
                == [false, true, false, false]
        )
    }

    @Test func sameStateAgainDoesNotTrigger() {
        #expect(
            triggers(.enabled(true), .pending([entry]), .pending([entry]), .enabled(true))
                == [false, true, false, false]
        )
    }
}
