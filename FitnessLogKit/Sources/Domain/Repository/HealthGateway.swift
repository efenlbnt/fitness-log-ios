import Foundation

/// Antrenmanları sağlık uygulamasına yazar (spec §9). Her antrenman, antrenman id'siyle anahtarlanan tek bir
/// sağlık kaydına karşılık gelir.
///
/// Hataları implementasyon loglar (Domain'in logger'ı yok); yazma/silme yine de hata fırlatır ki giriş kuyrukta
/// kalsın.
public protocol HealthGateway: Sendable {
    /// Cihaz sağlık verisini destekliyor mu; desteklemiyorsa Ayarlar'daki sağlık bölümü gizlidir.
    var isAvailable: Bool { get }

    /// Yazma izninin güncel durumu; cihaz desteklemiyorsa `.notDetermined`.
    func authorizationStatus() -> HealthAuthorizationStatus

    /// Yazma iznini sorar (yalnızca henüz sorulmadıysa sistem diyaloğu çıkar). Hata fırlatmaz: hata loglanır,
    /// sonucu `authorizationStatus()` söyler.
    func requestAuthorization() async

    /// Bitmiş `workout`'un sağlık kaydını ekler veya değiştirir. `version` antrenmanın her değişikliğinde büyümelidir
    /// (`PendingHealthSync.nextVersion`). Yazma başarısızsa hata fırlatır.
    func upsert(_ workout: Workout, version: Int64) async throws

    /// `workoutId`'li antrenmanın sağlık kaydını (varsa) siler. Silme başarısızsa hata fırlatır.
    func delete(workoutId: Int64) async throws
}
