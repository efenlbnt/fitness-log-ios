import Domain
import Foundation

/// Rutin editörüne geçiş rotası; yeni rutin için `routineId == nil`.
struct RoutineEditorRoute: Hashable {
    let routineId: Int64?
}

/// Rutin editörünün durumu. Ad metni burada değildir: `RoutineEditorViewModel.name` (senkron alan, spec §11).
struct RoutineEditorUiState: Equatable {
    /// Yeni rutin mi (başlık için).
    var isNew: Bool
    /// Düzenlenecek rutin okunuyor.
    var isLoading = false
    /// Düzenlenecek rutin yok (ör. silinmiş).
    var isMissing = false
    /// Düzenlenecek rutin okunamadı (genel hata); kaydedilemez.
    var loadFailed = false
    /// Seçilen egzersizler ekleniyor; bitene kadar kaydet ve kapat devre dışı.
    var isAddingExercises = false
    /// Gösterilen (ve kaydedilecek) sırayla egzersiz satırları.
    var rows: [RoutineEditorRowUi] = []
    /// Son kaydetme denemesinin ad hatası; ad değişince temizlenir.
    var nameError: RoutineNameError?
    /// Egzersizsiz kaydetme denendi; egzersiz eklenince temizlenir.
    var showsNoExercisesError = false
    /// Kaydedilmemiş değişiklikle geri çıkılırken onay.
    var isDiscardDialogPresented = false
    var isPickerPresented = false
    /// Kaydetme sürüyor; ikinci kez kaydedilemez, geri çıkılamaz.
    var isSaving = false
    /// Editör işini bitirdi (kaydedildi veya vazgeçildi); ekran geri döner.
    var isClosed = false
    /// Kaydetme başarısız olduysa genel hata mesajı; gösterilince `.messageShown(id:)` gönderilir.
    var errorMessageId: Int?
}

/// Editördeki bir egzersiz satırı.
struct RoutineEditorRowUi: Equatable, Identifiable {
    /// Editör içinde benzersiz, sıralama boyunca sabit (aynı egzersiz iki kez eklenebilir).
    let id: Int
    /// Uygulama diline göre çözülmüş egzersiz adı.
    let name: String
    let targetSets: Int
    /// DURATION egzersizinde `false`: hedef tekrar alanı yok.
    let showsReps: Bool
    /// Hedef tekrar alanının metni; boş = hedef yok.
    let reps: String
    /// Dinlenme alanının metni (saniye); boş = varsayılan dinlenme.
    let rest: String
    let isRepsValid: Bool
    let isRestValid: Bool
}

enum RoutineEditorUiEvent {
    case addExercisesTapped
    case pickerDismissed
    /// Seçicinin sonucu, seçim sırasıyla; her biri varsayılan set sayısıyla sona eklenir.
    case exercisesPicked([Int64])
    /// Sürükle-bırak (`List.onMove`).
    case rowsMoved(from: IndexSet, destination: Int)
    /// VoiceOver "Yukarı taşı" / "Aşağı taşı".
    case moveUpTapped(rowId: Int)
    case moveDownTapped(rowId: Int)
    case rowRemoved(rowId: Int)
    case targetSetsChanged(rowId: Int, targetSets: Int)
    case repsChanged(rowId: Int, text: String)
    case restChanged(rowId: Int, text: String)
    /// Doğrular, gösterilen sırayla kaydeder ve editörü kapatır.
    case saveTapped
    /// Kaydedilmemiş değişiklik varsa onay sorar, yoksa kapatır.
    case backTapped
    case discardConfirmed
    case discardCancelled
    case messageShown(id: Int)
}
