import Foundation

/// Dinlenme sayacı bitince gösterilecek yerel bildirimi planlar. Aynı anda en fazla bir bekleyen bildirim vardır.
/// Ön plandayken bildirimin gösterilmemesi implementasyonun işidir.
///
/// `schedule` ve `cancel` senkrondur: art arda çağrılar (ör. ±15 sn sonra atla) çağrı sırasıyla uygulanır.
/// Hatalar (ör. izin yok) sessizce yutulur; sayaç bildirim olmadan da çalışır.
public protocol RestNotificationScheduler: Sendable {
    /// Bildirim izni henüz sorulmadıysa kullanıcıya sorar; sorulduysa hiçbir şey yapmaz. İlk "Antrenman
    /// başlat"ta çağrılır.
    func requestAuthorizationIfNeeded() async

    /// Bekleyen bildirimi `date` anında gösterilecek yenisiyle değiştirir.
    func schedule(at date: Date)

    /// Bekleyen bildirimi kaldırır; yoksa no-op.
    func cancel()
}
