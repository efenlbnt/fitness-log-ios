import Domain
import Foundation

/// Antrenman adı ve notunun en fazla uzunluğu; fazlası girişte kesilir (Android ile aynı).
enum WorkoutTextLimits {
    static let nameMaxLength = 50
    static let noteMaxLength = 500
}

/// Antrenman detayı ekranının durumu. Düzenleme alanlarının metinleri burada değildir:
/// `WorkoutDetailViewModel.name`, `.note`, `.inputs`, `.routineName` (senkron alanlar, spec §11).
struct WorkoutDetailUiState: Equatable {
    enum Content: Equatable {
        case loading
        /// Antrenman yok (artık).
        case notFound
        /// Okuma hatası (hiç değer gelmeden).
        case loadFailed
        case loaded(WorkoutDetailUi)
    }

    var content: Content
    /// Düzenleme modu; `nil` = yalnız görüntüleme.
    var edit: WorkoutEditUi?
    var dialog: WorkoutDetailDialog?
    /// "Rutin olarak kaydet" sheet'i; `nil` = kapalı.
    var saveAsRoutine: SaveAsRoutineDialog?
    /// Gösterilecek tek seferlik mesaj; kapanınca `.messageDismissed(id:)` gönderilir.
    var message: WorkoutDetailMessage?
    /// Kullanıcı silmeyi onayladı: ekran silme isteğini Geçmiş'e iletir ve kapanır (detay kendisi silmez).
    var isDeletionRequested = false
}

/// Görüntülenen bitmiş antrenman.
struct WorkoutDetailUi: Equatable {
    let id: Int64
    let name: String?
    let note: String?
    let startedAt: Date
    let finishedAt: Date?
    let duration: TimeInterval?
    /// Spec §7 hacmi; 0 ise "—".
    let volumeKg: Double
    let exercises: [DetailExerciseUi]
}

/// Antrenmandaki egzersiz; ad uygulama diline göre çözülmüş.
struct DetailExerciseUi: Equatable, Identifiable {
    /// Antrenman egzersizinin id'si.
    let id: Int64
    let name: String
    let type: ExerciseType
    let sets: [WorkoutSet]
}

/// Düzenleme modu: egzersiz ve set satırları (gösterilen ve kaydedilecek sırayla).
struct WorkoutEditUi: Equatable {
    var exercises: [EditExerciseUi]
    /// Kaydetme sürüyor; ikinci kaydetme ve iptal yok sayılır.
    var isSaving = false
}

struct EditExerciseUi: Equatable, Identifiable {
    /// Antrenman egzersizinin id'si.
    let id: Int64
    let name: String
    let type: ExerciseType
    var sets: [EditSetUi]
}

/// Düzenlemedeki set. Bitmiş antrenmanın her seti tamamlanmıştır; tamamla tiki yoktur.
struct EditSetUi: Equatable, Identifiable {
    /// Kayıtlı setlerde set id'si, düzenlemede eklenenlerde negatif anahtar.
    let id: Int64
    /// Kaydederken boş bulunan zorunlu alanlar; alan düzenlenince o alanın hatası kalkar.
    var missingFields: Set<SetField> = []
}

enum WorkoutDetailDialog: Equatable {
    /// Kaydedilmemiş değişiklikle iptal: onay.
    case discardChanges
    /// Kaydederken hiç set kalmadı: antrenmanı silmeyi önerir.
    case noSets
}

/// Detayın tek seferlik mesajı; her mesaj yeni bir `id` alır.
struct WorkoutDetailMessage: Equatable {
    enum Kind: Equatable {
        case routineSaved
        /// Kaydedilemedi: işaretli zorunlu alanlar boş.
        case missingValues
        /// Bir yazma başarısız oldu; hiçbir şey yazılmadı.
        case genericError
    }

    let kind: Kind
    let id: Int
}

enum WorkoutDetailUiEvent {
    case editTapped
    case nameChanged(String)
    case noteChanged(String)
    /// Set alanının metni değişti; yalnız kaydederken ayrıştırılır. Alanın eksik değer hatasını temizler.
    case setTextChanged(setId: Int64, field: SetField, text: String)
    case addSetTapped(workoutExerciseId: Int64)
    case deleteSetTapped(setId: Int64)
    case removeExerciseTapped(workoutExerciseId: Int64)
    /// Değişiklik yoksa yalnız düzenlemeden çıkar.
    case saveTapped
    /// Değişiklik varsa önce onay ister.
    case cancelTapped
    case discardConfirmed
    /// Menüden "Sil": onaysız silme isteği (geri alma Geçmiş'te; Android ile aynı).
    case deleteTapped
    /// "Set kalmadı" önerisinden "Sil".
    case deleteConfirmed
    case dialogDismissed
    /// Ad alanı antrenmanın adıyla açılır.
    case saveAsRoutineTapped
    case saveAsRoutineConfirmed
    case saveAsRoutineDismissed
    case messageDismissed(id: Int)
    /// Ağırlık birimi (ayar) değişti veya ekran ilk kez göründü: açık düzenleyicinin ağırlık metinleri yeniden
    /// yazılır, kaydedilmez.
    case weightUnitChanged(WeightUnit)
}
