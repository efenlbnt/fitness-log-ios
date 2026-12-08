import Domain

/// Egzersiz kütüphanesi ekranının durumu. Arama metni burada değildir: `ExercisesViewModel.query`
/// (metin alanının senkron sahibi, spec §11).
struct ExercisesUiState: Equatable {
    enum Content: Equatable {
        /// İlk liste henüz gelmedi.
        case loading
        /// Kütüphanede (arşivlenmemiş) hiç egzersiz yok.
        case emptyLibrary
        /// Kütüphane dolu ama arama/filtreyle eşleşen yok.
        case noResults
        /// Eşleşen egzersizler, `MuscleGroup` sırasında; boş grup yok.
        case sections([ExerciseSection])
    }

    var selectedMuscleGroup: MuscleGroup?
    var content: Content
    /// Ekle/düzenle sheet'inin form durumu; `nil` = sheet kapalı. Ad metni `ExercisesViewModel.editorName`'dedir.
    var editor: ExerciseEditorState?
    /// Silme onayı bekleyen özel egzersizin id'si; `nil` = onay diyaloğu kapalı.
    var pendingDeletionId: Int64?
    /// Gösterilecek tek seferlik mesaj; gösterilince `.messageShown(id:)` gönderilir.
    var message: ExercisesMessage?
}

enum ExercisesUiEvent {
    /// Kas grubu chip'ine dokunuldu: seçer; seçili olana tekrar dokunulursa seçimi kaldırır.
    case muscleGroupTapped(MuscleGroup)
    /// Yeni özel egzersiz için boş editörü açar.
    case addTapped
    /// Egzersiz özelse düzenleme editörünü açar; hazır egzersizler salt okunurdur, yok sayılır.
    case exerciseTapped(id: Int64)
    /// Açık editördeki eylemler; editör kapalıyken yok sayılır.
    case editor(ExerciseEditorEvent)
    /// Özel egzersiz için silme onayı ister; hazır egzersizler yok sayılır.
    case deleteRequested(id: Int64)
    /// Onay bekleyen egzersizi siler (kullanılıyorsa arşivler).
    case deleteConfirmed
    case deleteCancelled
    /// `id`'li mesaj gösterildi; arada daha yeni bir mesaj gelmediyse mesajı temizler.
    case messageShown(id: Int)
}

/// Ekle/düzenle sheet'indeki eylemler. Ad alanı olay değil, `ExercisesViewModel.editorName`'e doğrudan bağlıdır.
enum ExerciseEditorEvent {
    case muscleGroupChanged(MuscleGroup)
    case equipmentChanged(Equipment)
    case typeChanged(ExerciseType)
    /// Formu doğrular; geçerliyse editörü kapatıp kaydeder.
    case saveTapped
    case dismissed
}

/// Özel egzersiz adının en fazla uzunluğu (kırpılmış, karakter sayısı).
let exerciseNameMaxLength = 50

enum ExerciseEditorMode: Hashable {
    case add
    case edit(id: Int64)
}

/// Ekle/düzenle sheet'inin form durumu. Hatalar kaydetmede belirlenir; bir alan değişince yalnızca o alanın
/// hatası temizlenir.
struct ExerciseEditorState: Equatable, Identifiable {
    var mode: ExerciseEditorMode
    var muscleGroup: MuscleGroup?
    var equipment: Equipment?
    var type: ExerciseType = .weightReps
    var nameError: ExerciseNameError?
    var isMuscleGroupMissing = false
    var isEquipmentMissing = false

    var id: ExerciseEditorMode { mode }
}

enum ExerciseNameError: Equatable {
    /// Kırpıldıktan sonra boş.
    case blank
    /// Kırpıldıktan sonra `exerciseNameMaxLength`'ten uzun.
    case tooLong
    /// Başka bir (arşivlenmemiş) egzersizin `name` ya da `nameTr`'siyle aynı; büyük/küçük harf ve Türkçe I duyarsız.
    case duplicate
}

/// Tek seferlik kullanıcı mesajı. Her mesaj yeni bir `id` alır; böylece art arda aynı mesaj da yeniden gösterilir.
struct ExercisesMessage: Equatable {
    enum Kind: Equatable {
        case exerciseDeleted
        case exerciseArchived
        /// Kaydetme ya da silme başarısız oldu.
        case genericError
    }

    let kind: Kind
    let id: Int
}

/// Bir kas grubunun egzersizleri, görünen ada göre sıralı.
struct ExerciseSection: Equatable, Identifiable {
    let muscleGroup: MuscleGroup
    let items: [ExerciseListItem]

    var id: MuscleGroup { muscleGroup }
}

/// Kütüphane satırı; `displayName` uygulama diline göre çözülmüştür.
struct ExerciseListItem: Equatable, Identifiable {
    let id: Int64
    let displayName: String
    let equipment: Equipment
    let isCustom: Bool
}
