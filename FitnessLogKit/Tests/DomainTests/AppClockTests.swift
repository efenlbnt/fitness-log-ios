import Foundation
import Testing

@testable import Domain

struct AppClockTests {
    @Test func fixedClockAlwaysReturnsTheSameDate() {
        let date = Date(timeIntervalSince1970: 1_700_000_000)
        let clock = AppClock.fixed(date)

        #expect(clock.now() == date)
        #expect(clock.now() == date)
    }

    @Test func systemClockReturnsCurrentTime() {
        let before = Date()
        let now = AppClock.system.now()
        let after = Date()

        #expect(before <= now && now <= after)
    }
}
