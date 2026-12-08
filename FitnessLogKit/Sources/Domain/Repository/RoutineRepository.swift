import Foundation

/// Rutin (antrenman şablonu) verisine erişim.
///
/// Sözleşme (fake ve GRDB implementasyonu birebir izler):
/// - Gözlem dizileri abone olunca hemen güncel değeri, sonra her değişiklikte yeni değeri yayar; değişmeyen değer
///   tekrar yayılmaz.
/// - Yayılan her `Routine` egzersizleriyle birlikte, `position` artan (eşitlikte `id` artan) sırayla gelir.
public protocol RoutineRepository: Sendable {
    /// Tüm rutinleri egzersizleriyle birlikte `name`'e göre NOCASE artan, eşitlikte `id` artan sırayla yayar.
    func observeRoutines() -> any AsyncSequence<[Routine], any Error> & Sendable

    /// `id`'li rutini egzersizleriyle yayar; yoksa veya silinince `nil`.
    func observeRoutine(id: Int64) -> any AsyncSequence<Routine?, any Error> & Sendable

    /// Tek transaction'da: `routine.id == 0` ise yeni rutin ekler; değilse saklı rutinin adını ve tüm egzersiz
    /// listesini verilenle değiştirir. `position` değerleri verildiği gibi yazılır; rutin egzersizi id'leri her
    /// zaman yeniden üretilir (gelen id'ler yok sayılır). Rutinin id'sini döndürür.
    /// `routine.id != 0` olup böyle bir rutin yoksa veya bir egzersiz referansı bulunamazsa hata fırlatır
    /// (hata tipi belirtilmez) ve hiçbir şey yazılmaz.
    func saveRoutine(_ routine: Routine) async throws -> Int64

    /// `id`'li rutini egzersizleriyle siler (CASCADE); yoksa no-op. Ondan başlatılmış antrenmanlar etkilenmez.
    func deleteRoutine(id: Int64) async throws
}
