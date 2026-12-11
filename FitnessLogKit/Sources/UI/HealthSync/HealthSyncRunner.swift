import Domain
import Foundation
import OSLog

/// Yeni yazılacak bir şey olabildiğinde `SyncHealth`'i çalıştıran, uygulama ömrü boyunca tek çalıştırıcı (spec §9
/// "Tetik"). DataLayer'a bağlı değildir; kompozisyon kökü kurar ve `run()`'ı uygulama açılışında başlatır.
public final class HealthSyncRunner: Sendable {
    private static let logger = Logger(subsystem: "com.efenlbnt.fitnesslog", category: "HealthSync")

    private let healthSync: any HealthSyncRepository
    private let syncHealth: SyncHealth
    private let readRetryDelay: Duration

    /// `readRetryDelay`: anahtar veya kuyruk gözlenemezse yeniden abone olmadan önceki bekleme.
    public init(healthSync: any HealthSyncRepository, syncHealth: SyncHealth, readRetryDelay: Duration = .seconds(60)) {
        self.healthSync = healthSync
        self.syncHealth = syncHealth
        self.readRetryDelay = readRetryDelay
    }

    /// İptal edilene kadar senkronlar: senkron açıkken başlayınca (açılış), senkron açılınca ve senkron açıkken
    /// kuyruğa (yeniden) antrenman girince. Çalıştırmalar çakışmaz; bir çalıştırma sırasında gelen tetikler
    /// ardından tek bir çalıştırmaya daha yol açar.
    ///
    /// Kuyruktan giriş silinmesi tetik değildir: yoksa her senkronlanan giriş (`deleteIfVersion`) yeni bir
    /// çalıştırma başlatır ve başarısız girişler hemen yeniden denenirdi. Başarısız girişler sonraki tetiği bekler.
    ///
    /// Hata fırlatmaz: başarısız çalıştırma ve girişler loglanır; anahtar veya kuyruk gözlenemezse loglanır ve
    /// `readRetryDelay` sonra yeniden abone olunur. Ana aktörde çalışmaz (`@concurrent`).
    @concurrent
    public func run() async {
        // `bufferingNewest(1)`: çalıştırma sürerken gelen tetikler tek bir bekleyen tetiğe katlanır.
        let (triggers, triggerContinuation) = AsyncStream<Void>.makeStream(bufferingPolicy: .bufferingNewest(1))
        await withTaskGroup(of: Void.self) { group in
            group.addTask { await self.produceTriggers(into: triggerContinuation) }
            for await _ in triggers {
                await syncLoggingFailures()
            }
            group.cancelAll()
        }
    }

    private func syncLoggingFailures() async {
        do {
            for failure in try await syncHealth() {
                let workoutId = failure.entry.workoutId
                Self.logger.error(
                    "Workout \(workoutId) could not be synced: \(String(describing: failure.error), privacy: .public)"
                )
            }
        } catch {
            guard !Task.isCancelled else { return }
            Self.logger.error("Health sync failed: \(String(describing: error), privacy: .public)")
        }
    }

    /// Anahtarı ve kuyruğu gözler, tetik kuralına uyan her değişiklikte `triggers`'a yayar; iptal edilince biter.
    private func produceTriggers(into triggers: AsyncStream<Void>.Continuation) async {
        let (changes, changeContinuation) = AsyncStream<Change>.makeStream()
        await withTaskGroup(of: Void.self) { group in
            group.addTask {
                await self.forward(self.healthSync.observeIsEnabled, as: Change.enabled, into: changeContinuation)
            }
            group.addTask {
                await self.forward(self.healthSync.observePending, as: Change.pending, into: changeContinuation)
            }
            var rule = TriggerRule()
            for await change in changes where rule.apply(change) {
                triggers.yield()
            }
            group.cancelAll()
        }
        triggers.finish()
    }

    /// `observe()`'un değerlerini iptal edilene kadar `changes`'e aktarır; gözlem hata verirse loglar, bekler ve
    /// yeniden abone olur.
    private func forward<Value: Sendable>(
        _ observe: @Sendable () -> any AsyncSequence<Value, any Error> & Sendable,
        as change: @Sendable (Value) -> Change,
        into changes: AsyncStream<Change>.Continuation
    ) async {
        while !Task.isCancelled {
            do {
                for try await value in observe() {
                    changes.yield(change(value))
                }
                return  // Gözlem bitti (ör. iptal): gözlenecek başka değer yok.
            } catch {
                guard !Task.isCancelled else { return }
                Self.logger.error(
                    "Could not read the health sync state: \(String(describing: error), privacy: .public)"
                )
                try? await Task.sleep(for: readRetryDelay)
            }
        }
    }

    enum Change: Sendable {
        case enabled(Bool)
        case pending([PendingHealthSync])
    }

    /// Tetik kuralı: iki kaynak da en az bir kez yayınca, senkron açıksa ve ya az önce kapalıysa (açılış dahil) ya da
    /// kuyrukta önceki durumda olmayan bir giriş (yeni antrenman veya yeni version) varsa tetikler.
    struct TriggerRule {
        private var enabled: Bool?
        private var pending: Set<PendingHealthSync>?
        private var previousEnabled = false
        private var previousPending: Set<PendingHealthSync> = []

        /// `change`'i uygular; tetiklemesi gerekiyorsa `true` döner.
        mutating func apply(_ change: Change) -> Bool {
            switch change {
            case .enabled(let value): enabled = value
            case .pending(let entries): pending = Set(entries)
            }
            guard let enabled, let pending else { return false }
            let triggers = enabled && (!previousEnabled || !pending.isSubset(of: previousPending))
            previousEnabled = enabled
            previousPending = pending
            return triggers
        }
    }
}
