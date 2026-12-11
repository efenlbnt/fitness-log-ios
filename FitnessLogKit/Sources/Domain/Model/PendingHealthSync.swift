import Foundation

/// Sağlık senkron kuyruğundaki bir giriş: `workoutId`'li antrenman sağlık uygulamasına yazılmayı (veya oradan
/// silinmeyi) bekliyor (spec §9).
public struct PendingHealthSync: Sendable, Hashable {
    public var workoutId: Int64
    /// Antrenmanın her kuyruğa girişinde büyür; sağlık kaydının sürümü olarak yazılır.
    public var version: Int64

    public init(workoutId: Int64, version: Int64) {
        self.workoutId = workoutId
        self.version = version
    }

    /// Kuyruğa (yeniden) giren antrenmanın yeni version'ı: `max(şimdi ms, eski + 1)`; kuyrukta değilse
    /// `max(şimdi ms, 0)`. Aynı milisaniyede tekrar kuyruğa girişte de büyür ve duvar saati geri gitmedikçe daha
    /// önce senkronlanmış (kuyruktan silinmiş) version'ların üstünde kalır. Sağlık uygulaması version'ı saklı
    /// kaydınkinden büyük olmayan yazmayı yok sayar; saat geri alınırsa sonraki düzenlemenin yok sayılması bilerek
    /// kabul edildi (spec §9).
    public static func nextVersion(after current: Int64?, now: Date) -> Int64 {
        let nowMillis = Int64((now.timeIntervalSince1970 * 1000).rounded())
        return max(nowMillis, current.map { $0 + 1 } ?? 0)
    }
}
