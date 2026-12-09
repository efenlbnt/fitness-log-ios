import Domain
import Foundation
import Observation
import SwiftUI

/// Uygulama ömrü boyunca tek örnek olan dinlenme sayacı (kompozisyon kökünde kurulur, ekranlara verilir).
///
/// Durum saf `RestTimerState`'tir; kalan süre `AppClock`'tan hesaplanır, bu yüzden sayaç kendisi saymaz —
/// banner kendi zamanlayıcısıyla `remainingSec(now:)`'u okur. Her geçişte arka plan bildirimi yeniden planlanır
/// veya kaldırılır (spec §5).
@MainActor
@Observable
public final class RestTimer {
    /// Çalışan sayaç; `nil` = dinlenme yok.
    public private(set) var state: RestTimerState?

    public let clock: AppClock
    private let scheduler: any RestNotificationScheduler

    public init(clock: AppClock, scheduler: any RestNotificationScheduler) {
        self.clock = clock
        self.scheduler = scheduler
    }

    /// `durationSec` saniyelik yeni dinlenme başlatır; `0` (veya negatif) dinlenme yok demektir ve çalışan sayacı
    /// durdurur. Dinlenme yokken başlarsa VoiceOver'a bir kez duyurulur (banner her sekmede olduğu için orada değil).
    public func start(durationSec: Int) {
        guard durationSec > 0 else {
            skip()
            return
        }
        let wasIdle = state == nil
        apply(RestTimerState.started(durationSec: durationSec, now: clock.now()))
        if wasIdle {
            AccessibilityNotification.Announcement(localized("rest.announcement.started")).post()
        }
    }

    /// Bitişi `deltaSec` kadar kaydırır (±`RestTimerState.adjustStepSec`); sayaç yoksa no-op.
    public func adjust(bySec deltaSec: Int) {
        guard let state else { return }
        apply(state.adjusted(bySec: deltaSec, now: clock.now()))
    }

    /// Sayacı durdurur ve bekleyen bildirimi kaldırır (atla, bitir, iptal).
    public func skip() {
        state = nil
        scheduler.cancel()
    }

    private func apply(_ newState: RestTimerState) {
        state = newState
        scheduler.schedule(at: newState.endsAt)
    }
}
