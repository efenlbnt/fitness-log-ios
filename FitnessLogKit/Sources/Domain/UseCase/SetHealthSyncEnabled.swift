import Foundation

/// Sağlık senkronunu açar veya kapatır (spec §9).
///
/// Açmak önce tüm bitmiş antrenmanları kuyruğa alır, sonra anahtarı yazar: anahtar açık göründüğünde kuyruk tamdır.
/// Zaten açıkken tekrar açmak (ör. izin verildikten sonra) tam ve idempotent bir yeniden senkrondur. Kapatmak sağlık
/// uygulamasındaki kayıtları silmez.
public struct SetHealthSyncEnabled: Sendable {
    private let healthSync: any HealthSyncRepository

    public init(healthSync: any HealthSyncRepository) {
        self.healthSync = healthSync
    }

    /// Kuyruğa alma başarısızsa hata fırlatır ve anahtar değişmez.
    public func callAsFunction(_ enabled: Bool) async throws {
        if enabled {
            try await healthSync.enqueueAllFinished()
        }
        try await healthSync.setEnabled(enabled)
    }
}
