import Foundation

/// Egzersiz kütüphanesine erişim.
///
/// Sözleşme (fake ve GRDB implementasyonu birebir izler):
/// - Gözlem dizileri abone olunca hemen güncel değeri, sonra her değişiklikte yeni değeri yayar; değişmeyen değer
///   tekrar yayılmaz.
/// - Yazma metotlarında bulunamayan id sessiz no-op'tur (hata fırlatmaz).
public protocol ExerciseRepository: Sendable {
    /// Arşivlenmemiş tüm egzersizleri (hazır + özel) `name`'e göre büyük/küçük harf duyarsız (NOCASE) artan,
    /// eşitlikte `id` artan sırayla yayar. Arama, filtreleme ve görünen ada göre (locale'e duyarlı) sıralama
    /// çağıranın işidir.
    func observeExercises() -> any AsyncSequence<[Exercise], any Error> & Sendable

    /// `exercise`'ı yeni kayıt olarak ekler ve üretilen id'yi döndürür; `exercise.id` yok sayılır.
    func addExercise(_ exercise: Exercise) async throws -> Int64

    /// `exercise.id` ile aynı id'li egzersizin tüm alanlarını günceller; yoksa no-op.
    func updateExercise(_ exercise: Exercise) async throws

    /// Tek transaction'da `id`'li egzersizi kütüphaneden kaldırır: herhangi bir `workout_exercise` veya
    /// `routine_exercise` satırında kullanılıyorsa arşivler (`isArchived = true`; geçmiş ve grafikler korunur)
    /// ve `.archived` döner; değilse kalıcı olarak siler ve `.deleted` döner. Bulunamayan id no-op'tur ve
    /// `.deleted` döner. Egzersizin özel olup olmadığına bakmaz (yalnız özel egzersizde çağırmak UI'ın işidir).
    func deleteOrArchive(id: Int64) async throws -> ExerciseRemoval
}
