import Foundation

/// Kuyruktaki antrenmanları sağlık uygulamasına yazar (spec §9 "İşleyici").
public struct SyncHealth: Sendable {
    /// Kuyrukta kalan, başarısız bir giriş.
    public struct Failure: Sendable {
        public let entry: PendingHealthSync
        public let error: any Error
    }

    private let healthSync: any HealthSyncRepository
    private let gateway: any HealthGateway
    private let workoutRepository: any WorkoutRepository

    public init(
        healthSync: any HealthSyncRepository,
        gateway: any HealthGateway,
        workoutRepository: any WorkoutRepository
    ) {
        self.healthSync = healthSync
        self.gateway = gateway
        self.workoutRepository = workoutRepository
    }

    /// Senkron kapalıysa, sağlık verisi desteklenmiyorsa veya yazma izni yoksa hiçbir şey yapmaz. Aksi halde kuyruktaki
    /// her giriş için: antrenman artık yoksa sağlık kaydını siler, bitmişse yazar ve başarıda girişi
    /// `deleteIfVersion` ile kuyruktan çıkarır. Devam eden antrenmanın girişi kuyrukta kalır.
    ///
    /// Başarısız giriş kuyrukta kalır, sonraki çalıştırmada denenir ve diğerlerini durdurmaz; başarısız girişler
    /// loglanmak üzere döndürülür. Çalıştırmayı yalnızca çağıranın iptali erken bitirir (`CancellationError`
    /// fırlatır); çağıran iptal edilmemişken bir girişten gelen `CancellationError` başarısız giriş sayılır.
    /// Senkron anahtarı veya kuyruk okunamazsa hata fırlatır.
    @discardableResult
    public func callAsFunction() async throws -> [Failure] {
        guard try await isEnabled(),
            gateway.isAvailable,
            gateway.authorizationStatus() == .authorized
        else { return [] }
        var failures: [Failure] = []
        for entry in try await healthSync.pendingEntries() {
            try Task.checkCancellation()
            do {
                try await sync(entry)
            } catch {
                try Task.checkCancellation()
                failures.append(Failure(entry: entry, error: error))
            }
        }
        return failures
    }

    private func isEnabled() async throws -> Bool {
        for try await enabled in healthSync.observeIsEnabled() {
            return enabled
        }
        return false
    }

    private func sync(_ entry: PendingHealthSync) async throws {
        var workout: Workout?
        for try await value in workoutRepository.observeWorkout(id: entry.workoutId) {
            workout = value
            break
        }
        if let workout {
            guard workout.finishedAt != nil else { return }
            try await gateway.upsert(workout, version: entry.version)
        } else {
            try await gateway.delete(workoutId: entry.workoutId)
        }
        try await healthSync.deleteIfVersion(workoutId: entry.workoutId, version: entry.version)
    }
}
