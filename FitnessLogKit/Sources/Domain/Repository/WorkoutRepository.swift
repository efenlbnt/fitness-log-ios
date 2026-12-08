import Foundation

/// Antrenman, antrenman egzersizi ve set verisine erişim.
///
/// Sözleşme (fake ve GRDB implementasyonu birebir izler):
/// - Gözlem dizileri abone olunca hemen güncel değeri, sonra her değişiklikte yeni değeri yayar; değişmeyen değer
///   tekrar yayılmaz.
/// - Yayılan her `Workout` egzersizleriyle, her `WorkoutExercise` setleriyle birlikte gelir (`position` artan,
///   eşitlikte `id` artan).
/// - Zamanlar milisaniye hassasiyetinde saklanır: ms altı en yakın milisaniyeye yuvarlanır.
/// - Sona ekleme: yeni `position` = kardeşlerin en büyük `position`'ı + 1; kardeş yoksa 0.
/// - Güncelleme/silme/bitirme metotlarında bulunamayan id sessiz no-op'tur (hata fırlatmaz).
/// - Ekleme metotlarında bulunamayan ebeveyn (`workoutId`, `workoutExerciseId`) veya egzersiz (`exerciseId`)
///   hata fırlatır (hata tipi belirtilmez) ve hiçbir şey yazılmaz.
public protocol WorkoutRepository: Sendable {
    /// Devam eden antrenmanı (`finishedAt == nil`) yayar; yoksa `nil`. Birden fazlaysa `startedAt` en yeni olanı
    /// (eşitlikte `id` en büyük olanı) yayar.
    func observeActiveWorkout() -> any AsyncSequence<Workout?, any Error> & Sendable

    /// Bitmiş antrenmanları `startedAt` azalan, eşitlikte `id` azalan sırayla yayar.
    func observeFinishedWorkouts() -> any AsyncSequence<[Workout], any Error> & Sendable

    /// `id`'li antrenmanı (bitmiş veya devam eden) yayar; yoksa veya silinince `nil`.
    func observeWorkout(id: Int64) -> any AsyncSequence<Workout?, any Error> & Sendable

    /// `startedAt` anında başlayan, verilen `name`'li boş, devam eden bir antrenman oluşturur ve id'sini döndürür.
    func createWorkout(startedAt: Date, name: String?) async throws -> Int64

    /// `id`'li antrenmanın `finishedAt` değerini yazar; yoksa no-op.
    func finishWorkout(id: Int64, finishedAt: Date) async throws

    /// `id`'li antrenmanı egzersizleri ve setleriyle birlikte siler (CASCADE); yoksa no-op.
    func deleteWorkout(id: Int64) async throws

    /// `exerciseId`'li egzersizi `workoutId`'li antrenmanın sonuna (`max + 1`) verilen `targetReps` ve `restSec`
    /// ile ekler ve yeni antrenman egzersizinin id'sini döndürür.
    func addExercise(workoutId: Int64, exerciseId: Int64, targetReps: Int?, restSec: Int?) async throws -> Int64

    /// `workoutExerciseId`'li antrenman egzersizini setleriyle birlikte siler; yoksa no-op. Kalan kardeşlerin
    /// `position` değerleri değişmez.
    func removeExercise(workoutExerciseId: Int64) async throws

    /// `set`'i `workoutExerciseId`'li antrenman egzersizinin sonuna (`max + 1`) ekler ve id'sini döndürür.
    /// `set.id` ve `set.position` yok sayılır.
    func addSet(workoutExerciseId: Int64, set: WorkoutSet) async throws -> Int64

    /// `set.id` ile aynı id'li setin değerlerini (`weightKg`, `reps`, `durationSec`, `rpe`, `completed`)
    /// günceller; `position` değişmez. Yoksa no-op.
    func updateSet(_ set: WorkoutSet) async throws

    /// `id`'li seti siler; yoksa no-op. Kalan setlerin `position` değerleri değişmez.
    func deleteSet(id: Int64) async throws
}
