import Domain
import Foundation

/// Antrenman sekmesinin aktif antrenman durumu. Set alanlarının metni burada değildir:
/// `ActiveWorkoutViewModel.inputs` (metin alanlarının senkron sahibi, spec §11).
struct ActiveWorkoutUiState: Equatable {
    enum Content: Equatable {
        /// Veritabanından ilk değer henüz gelmedi.
        case loading
        /// Devam eden antrenman yok: başlat ekranı gösterilir.
        case noActiveWorkout
        case active(ActiveWorkoutUi)
    }

    var content: Content
    /// Açık onay diyaloğu; `nil` = yok.
    var dialog: WorkoutDialog?
    /// Egzersiz seçici açık mı.
    var isPickerPresented = false
    /// Gösterilecek tek seferlik mesaj; gösterilince `.messageShown(id:)` gönderilir. "Antrenman kaydedildi"
    /// zamanla kapanmaz (eylemlidir): kapatılınca, yeni mesaj gelince veya yeni antrenman başlayınca kalkar.
    var message: WorkoutMessage?
    /// Bitirilen antrenman 1RM rekoru kırdıysa kutlaması; açıkken "Antrenman kaydedildi" mesajı bekler ve kapatılınca
    /// (`.celebrationDismissed`) gösterilir. 1RM rekoru yoksa `nil`.
    var celebration: RecordCelebration?

    /// "Rutin olarak kaydet" eyleminin antrenmanı: yalnız başlat ekranında ve "Antrenman kaydedildi" mesajı
    /// görünürken; aksi halde `nil` (eylem sunulmaz).
    var saveAsRoutineOffer: (workoutId: Int64, name: String?)? {
        guard content == .noActiveWorkout, case .workoutSaved(let workoutId, let name)? = message?.kind else {
            return nil
        }
        return (workoutId, name)
    }
}

struct ActiveWorkoutUi: Equatable {
    let workoutId: Int64
    /// Rutinden başlatıldıysa rutinin adı.
    let name: String?
    let startedAt: Date
    let exercises: [ActiveExerciseUi]
}

struct ActiveExerciseUi: Equatable, Identifiable {
    /// Antrenman egzersizinin id'si.
    let id: Int64
    /// Uygulama diline göre çözülmüş görünen ad.
    let name: String
    let type: ExerciseType
    let sets: [SetRowUi]
}

struct SetRowUi: Equatable, Identifiable {
    /// Setin id'si.
    let id: Int64
    /// Egzersiz içindeki 0 tabanlı sıra (set numarası `index + 1`).
    let index: Int
    let completed: Bool
    let previous: WorkoutSet?
    let hint: WorkoutSet?
    /// Tamamlama denemesinde boş kalan zorunlu alanlar; alan düzenlenince o alan temizlenir.
    let missingFields: Set<SetField>
}

enum WorkoutDialog: Equatable {
    /// Bitirme onayı; tamamlanmamış setler silinecek.
    case confirmFinish(incompleteSetCount: Int)
    /// Tamamlanmış set yok: bitirilemez, iptal önerilir.
    case noCompletedSets
    case confirmDiscard
}

/// Tek seferlik kullanıcı mesajı. Her mesaj yeni bir `id` alır; böylece art arda aynı mesaj da yeniden gösterilir.
struct WorkoutMessage: Equatable {
    enum Kind: Equatable {
        /// Antrenman bitirildi; toast "Rutin olarak kaydet" eylemini sunar (ad alanı antrenmanın adıyla açılır).
        case workoutSaved(workoutId: Int64, name: String?)
        /// Bir yazma başarısız oldu.
        case genericError
    }

    let kind: Kind
    let id: Int
}

enum ActiveWorkoutUiEvent {
    /// Alanın yeni metni (giriş filtresinden geçmiş); hemen ayrıştırılıp kaydedilir.
    case setTextChanged(setId: Int64, field: SetField, text: String)
    /// Seti o an alanlarda görünen değerlerle tamamlar; tamamlanmışsa tamamlamayı geri alır.
    case completeTapped(setId: Int64)
    case addSetTapped(workoutExerciseId: Int64)
    case deleteSetTapped(setId: Int64)
    case removeExerciseTapped(workoutExerciseId: Int64)
    case addExercisesTapped
    case pickerDismissed
    /// Seçicinin sonucu, seçim sırasıyla.
    case exercisesPicked([Int64])
    case finishTapped
    case finishConfirmed
    case discardTapped
    case discardConfirmed
    case dialogDismissed
    /// `id`'li mesaj gösterildi; arada daha yeni bir mesaj gelmediyse mesajı temizler.
    case messageShown(id: Int)
    /// Rekor kutlaması kapatıldı; ardından "Antrenman kaydedildi" mesajı gösterilir.
    case celebrationDismissed
    /// Ağırlık birimi (ayar) değişti veya ekran ilk kez göründü: ağırlık metinleri yeniden yazılır, kaydedilmez.
    case weightUnitChanged(WeightUnit)
}
