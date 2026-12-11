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
/// - Sağlık senkron kuyruğu (spec §9, bkz. `HealthSyncRepository`): antrenmanı bitiren (`finishWorkout`,
///   `finishWorkoutKeepingCompletedSets` `.finished` döndüğünde), düzenleyen (`saveEditedWorkout`), **bitmiş**
///   antrenmanı silen (`deleteWorkout`) ve **bitmiş** antrenmanı geri yükleyen (`restoreWorkout`) yazmalar antrenmanı
///   aynı transaction'da kuyruğa ekler (kuyruktaysa yeni version: `PendingHealthSync.nextVersion(after: eski
///   version, now: saat.now())`). Senkron kapalıyken de eklenir. Bulunamayan id (no-op) eklenmez. Devam eden
///   antrenmanın oluşturulması, egzersiz/set işlemleri ve silinmesi (iptal) kuyruğa girmez.
public protocol WorkoutRepository: Sendable {
    /// Devam eden antrenmanı (`finishedAt == nil`) yayar; yoksa `nil`. Birden fazlaysa `startedAt` en yeni olanı
    /// (eşitlikte `id` en büyük olanı) yayar.
    func observeActiveWorkout() -> any AsyncSequence<Workout?, any Error> & Sendable

    /// Bitmiş antrenmanları `startedAt` azalan, eşitlikte `id` azalan sırayla yayar.
    func observeFinishedWorkouts() -> any AsyncSequence<[Workout], any Error> & Sendable

    /// `startedAt`'i yarı açık `[interval.start, interval.end)` aralığında olan bitmiş antrenmanları `startedAt`
    /// azalan, eşitlikte `id` azalan sırayla yayar (spec §7; ay aralığını çağıran yerel takvimle hesaplar).
    func observeFinishedWorkouts(in interval: DateInterval) -> any AsyncSequence<[Workout], any Error> & Sendable

    /// `id`'li antrenmanı (bitmiş veya devam eden) yayar; yoksa veya silinince `nil`.
    func observeWorkout(id: Int64) -> any AsyncSequence<Workout?, any Error> & Sendable

    /// "Önceki" ipuçları: `exerciseIds`'teki her egzersiz için, o egzersizin en az bir **tamamlanmış** setinin
    /// bulunduğu **bitmiş** (`finishedAt != nil`) antrenmanlardan en son başlayanı (`startedAt` azalan, eşitlikte
    /// `id` azalan) seçer ve o egzersizin o antrenmandaki yalnızca tamamlanmış setlerini yayar. Devam eden
    /// antrenman bitmemiş olduğu için hiçbir zaman kaynak olmaz.
    /// - Egzersiz o antrenmanda birden fazla kez geçiyorsa tüm geçişlerin setleri art arda eklenir: önce antrenman
    ///   egzersizinin, sonra setin sırasına göre (`position` artan, eşitlikte `id` artan).
    /// - Böyle bir antrenmanı olmayan egzersiz sözlükte anahtar olarak yoktur; boş `exerciseIds` `[:]` yayar.
    func observePreviousSets(exerciseIds: Set<Int64>)
        -> any AsyncSequence<[Int64: [WorkoutSet]], any Error> & Sendable

    /// `startedAt` anında başlayan, verilen `name`'li boş, devam eden bir antrenman oluşturur ve id'sini döndürür.
    func createWorkout(startedAt: Date, name: String?) async throws -> Int64

    /// Tek transaction'da `routineId`'li rutinden `startedAt` anında başlayan devam eden bir antrenman oluşturur ve
    /// id'sini döndürür (spec §6 "Rutinden başlat"):
    /// - Antrenmanın `name`'i rutinin adıdır; antrenman rutine bağlı tutulmaz (yalnızca kopyalanır).
    /// - Rutinin her egzersizi, rutindeki sırayla (`position` artan, eşitlikte `id` artan) `position` 0, 1, 2…
    ///   olan bir antrenman egzersizi olur; `targetReps` ve `restSec` aynen kopyalanır.
    /// - Her antrenman egzersizine `targetSets` kadar boş set açılır (`position` 0, 1, 2…, tüm değerler `nil`,
    ///   tamamlanmamış).
    /// - Rutin yoksa hiçbir şey yazmaz ve `nil` döner. Devam eden başka antrenman olup olmadığına bakmaz.
    func createWorkoutFromRoutine(routineId: Int64, startedAt: Date) async throws -> Int64?

    /// `id`'li antrenmanın `finishedAt` değerini yazar; yoksa no-op.
    func finishWorkout(id: Int64, finishedAt: Date) async throws

    /// Tek transaction'da `id`'li antrenmanı yalnızca tamamlanmış setleriyle bitirir; kontrol ve yazmalar aynı
    /// transaction'dadır (araya başka yazma giremez):
    /// - Antrenman yoksa hiçbir şey yazmaz, `.notFound` döner.
    /// - Hiçbir egzersizinde tamamlanmış set yoksa hiçbir şey yazmaz, `.noCompletedSets` döner.
    /// - Aksi halde tamamlanmamış setleri siler, tamamlanmış seti olmayan antrenman egzersizlerini siler,
    ///   `finishedAt`'i yazar ve `.finished` döner. Kalan egzersiz ve setlerin `position` değerleri değişmez.
    ///
    /// Antrenmanın zaten bitmiş olup olmadığına bakmaz (bitmişse `finishedAt` üzerine yazılır).
    func finishWorkoutKeepingCompletedSets(id: Int64, finishedAt: Date) async throws -> FinishWorkoutResult

    /// `id`'li antrenmanı egzersizleri ve setleriyle birlikte siler (CASCADE); yoksa no-op.
    func deleteWorkout(id: Int64) async throws

    /// "Geri al" (spec §7): silinmiş `workout`'u egzersizleri ve setleriyle birlikte **aynı id'lerle** ve tüm
    /// alanlarıyla tek transaction'da yeniden yazar. Bu id'lerden biri zaten varsa veya bir egzersiz referansı
    /// bulunamazsa hata fırlatır ve hiçbir şey yazılmaz.
    func restoreWorkout(_ workout: Workout) async throws

    /// Geçmişte düzenleme kaydı (spec §7), tek transaction'da: `workout.id`'li antrenmanın `name` ve `note`'unu
    /// yazar ve egzersiz/set listesini verilenle eşitler:
    /// - Egzersizler yalnızca antrenmanın mevcut antrenman egzersizi id'leriyle gelir (düzenlemede ekleme yok;
    ///   başka id hata fırlatır ve hiçbir şey yazılmaz). Listede olmayan antrenman egzersizleri setleriyle silinir;
    ///   kalanların yalnızca `position`'ı yazılır (`exercise`, `targetReps`, `restSec` değişmez).
    /// - Setler: `id != 0` olan mevcut set değerleri ve `position`'ıyla güncellenir, `id == 0` olan yeni set olarak
    ///   eklenir, listede olmayan setler silinir.
    /// - `startedAt` ve `finishedAt` değişmez. Antrenman yoksa no-op.
    func saveEditedWorkout(_ workout: Workout) async throws

    /// `exerciseId`'li egzersizi `workoutId`'li antrenmanın sonuna (`max + 1`) verilen `targetReps` ve `restSec`
    /// ile ekler ve yeni antrenman egzersizinin id'sini döndürür.
    func addExercise(workoutId: Int64, exerciseId: Int64, targetReps: Int?, restSec: Int?) async throws -> Int64

    /// Tek transaction'da `exerciseIds`'i verilen sırayla `workoutId`'li antrenmanın sonuna (`max + 1`, art arda)
    /// `targetReps` ve `restSec` `nil` ile ekler ve her birine tek boş set (`position` 0, tamamlanmamış) açar. Aynı
    /// egzersiz birden fazla kez geçebilir; her geçiş ayrı bir antrenman egzersizi olur. Antrenman veya
    /// listedeki herhangi bir egzersiz yoksa hata fırlatır ve hiçbir şey yazılmaz. Boş `exerciseIds` hiçbir şey
    /// yazmaz.
    func addExercises(workoutId: Int64, exerciseIds: [Int64]) async throws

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
