import Foundation
import Testing

@testable import Domain

struct PendingHealthSyncTests {
    private let now = Date(timeIntervalSince1970: 1_700_000_000.123)
    private let nowMillis: Int64 = 1_700_000_000_123

    @Test func newEntryGetsTheCurrentTimeInMilliseconds() {
        #expect(PendingHealthSync.nextVersion(after: nil, now: now) == nowMillis)
    }

    @Test func olderVersionIsReplacedByTheCurrentTime() {
        #expect(PendingHealthSync.nextVersion(after: nowMillis - 5_000, now: now) == nowMillis)
    }

    @Test(arguments: [0, 1, 10_000] as [Int64])
    func versionNotOlderThanNowGrowsByOne(aheadMillis: Int64) {
        let current = nowMillis + aheadMillis

        #expect(PendingHealthSync.nextVersion(after: current, now: now) == current + 1)
    }

    @Test func subMillisecondTimeIsRoundedToTheNearestMillisecond() {
        let date = Date(timeIntervalSince1970: 1.0006)

        #expect(PendingHealthSync.nextVersion(after: nil, now: date) == 1_001)
    }
}
