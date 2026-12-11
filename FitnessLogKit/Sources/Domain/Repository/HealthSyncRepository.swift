import Foundation

/// Sağlık senkron anahtarı ve senkronlanacak antrenmanların kuyruğu (spec §9, §10).
///
/// Sözleşme (fake ve gerçek implementasyon birebir izler):
/// - Anahtar ayarlardan ayrı bir depoda tutulur; varsayılanı `false`.
/// - Kuyrukta antrenman başına en fazla bir giriş vardır. Antrenman deposu bitir / düzenle / sil (bitmişse) /
///   geri yükle yollarında antrenmanı **aynı transaction'da** kuyruğa ekler — senkron kapalıyken de, ki sonradan
///   açılınca bu değişiklikler (silmeler dahil) yansısın. Kuyruğa (yeniden) ekleme version'ı
///   `PendingHealthSync.nextVersion(after: eski version, now: saat.now())` yapar.
/// - Gözlem dizileri abone olunca hemen güncel değeri, sonra her değişiklikte yeni değeri yayar; değişmeyen değer
///   tekrar yayılmaz.
/// - Kuyruk sırası: en eski önce (`version` artan, eşitlikte `workoutId` artan).
public protocol HealthSyncRepository: Sendable {
    /// Senkron anahtarını yayar.
    func observeIsEnabled() -> any AsyncSequence<Bool, any Error> & Sendable

    /// Yalnızca anahtarı yazar. Açarken bitmişleri kuyruğa almak `SetHealthSyncEnabled`'ın işidir.
    func setEnabled(_ enabled: Bool) async throws

    /// Kuyruktaki girişler.
    func pendingEntries() async throws -> [PendingHealthSync]

    /// Kuyruğu yayar; senkron çalıştırıcısının tetiğidir.
    func observePending() -> any AsyncSequence<[PendingHealthSync], any Error> & Sendable

    /// Tüm bitmiş antrenmanları tek transaction'da kuyruğa ekler (zaten kuyruktaysa yeni version alır); devam eden
    /// antrenman eklenmez.
    func enqueueAllFinished() async throws

    /// `workoutId`'li girişi yalnızca version'ı hâlâ `version` ise siler (senkron sırasında yeniden kuyruğa girmiş
    /// giriş kalır); değilse veya yoksa no-op.
    func deleteIfVersion(workoutId: Int64, version: Int64) async throws
}
