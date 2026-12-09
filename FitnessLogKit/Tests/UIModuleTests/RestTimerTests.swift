import Domain
import Foundation
import Synchronization
import Testing

@testable import UI

@MainActor
struct RestTimerTests {
    private let now = Date(timeIntervalSinceReferenceDate: 1_000)
    private let scheduler = RecordingScheduler()

    private func makeTimer() -> RestTimer {
        RestTimer(clock: .fixed(now), scheduler: scheduler)
    }

    @Test func startSchedulesNotificationAtEnd() {
        let timer = makeTimer()

        timer.start(durationSec: 90)

        #expect(timer.state == RestTimerState(endsAt: now.addingTimeInterval(90), totalSec: 90))
        #expect(scheduler.calls == [.schedule(now.addingTimeInterval(90))])
    }

    @Test func startReplacesRunningTimer() {
        let timer = makeTimer()
        timer.start(durationSec: 90)

        timer.start(durationSec: 30)

        #expect(timer.state == RestTimerState(endsAt: now.addingTimeInterval(30), totalSec: 30))
        #expect(scheduler.calls.last == .schedule(now.addingTimeInterval(30)))
    }

    @Test(arguments: [15, -15])
    func adjustReschedulesNotification(deltaSec: Int) {
        let timer = makeTimer()
        timer.start(durationSec: 90)

        timer.adjust(bySec: deltaSec)

        let endsAt = now.addingTimeInterval(TimeInterval(90 + deltaSec))
        #expect(timer.state == RestTimerState(endsAt: endsAt, totalSec: 90 + deltaSec))
        #expect(scheduler.calls == [.schedule(now.addingTimeInterval(90)), .schedule(endsAt)])
    }

    @Test func adjustWithoutTimerDoesNothing() {
        let timer = makeTimer()

        timer.adjust(bySec: RestTimerState.adjustStepSec)

        #expect(timer.state == nil)
        #expect(scheduler.calls.isEmpty)
    }

    @Test func skipClearsStateAndCancelsNotification() {
        let timer = makeTimer()
        timer.start(durationSec: 90)

        timer.skip()

        #expect(timer.state == nil)
        #expect(scheduler.calls.last == .cancel)
    }

    @Test(arguments: [0, -5])
    func startWithoutRestStopsRunningTimer(durationSec: Int) {
        let timer = makeTimer()
        timer.start(durationSec: 90)

        timer.start(durationSec: durationSec)

        #expect(timer.state == nil)
        #expect(scheduler.calls == [.schedule(now.addingTimeInterval(90)), .cancel])
    }
}

/// `schedule`/`cancel` çağrılarını sırasıyla kaydeden sahte planlayıcı.
private final class RecordingScheduler: RestNotificationScheduler {
    enum Call: Equatable {
        case schedule(Date)
        case cancel
    }

    private let recorded = Mutex<[Call]>([])

    var calls: [Call] { recorded.withLock { $0 } }

    func requestAuthorizationIfNeeded() async {}

    func schedule(at date: Date) {
        recorded.withLock { $0.append(.schedule(date)) }
    }

    func cancel() {
        recorded.withLock { $0.append(.cancel) }
    }
}
