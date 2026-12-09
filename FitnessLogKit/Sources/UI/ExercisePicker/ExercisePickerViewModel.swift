import Domain
import Foundation
import Observation

/// Egzersiz seçicinin durumu. Arama metni burada değildir: `ExercisePickerViewModel.query`.
struct ExercisePickerUiState: Equatable {
    enum Content: Equatable {
        case loading
        /// Kütüphanede (arşivlenmemiş) hiç egzersiz yok.
        case emptyLibrary
        /// Aramayla eşleşen yok.
        case noResults
        /// Eşleşen egzersizler kas grubuna göre gruplu (kütüphaneyle aynı düzen).
        case sections([ExerciseSection])
    }

    var content: Content
    /// Seçilen egzersizler, seçim sırasıyla; aramadan bağımsızdır (filtrelenen seçim kaybolmaz).
    var selectedIds: [Int64]
}

/// Çoklu seçimli egzersiz seçicinin ViewModel'i. Seçicinin ömrü kadar yaşar (sheet'in `@State`'inde), böylece
/// sheet yeniden çizilince seçim kaybolmaz.
@MainActor
@Observable
final class ExercisePickerViewModel {
    /// Arama metni; `.searchable`'a doğrudan bağlanır ve senkron tutulur.
    var query = ""

    private var exercises: [Exercise]?
    private var selectedIds: [Int64] = []

    private let repository: any ExerciseRepository
    private let locale: Locale

    init(repository: any ExerciseRepository, locale: Locale = .current) {
        self.repository = repository
        self.locale = locale
    }

    var uiState: ExercisePickerUiState {
        ExercisePickerUiState(content: content, selectedIds: selectedIds)
    }

    /// Seçili değilse seçimin sonuna ekler, seçiliyse çıkarır.
    func toggle(id: Int64) {
        if let index = selectedIds.firstIndex(of: id) {
            selectedIds.remove(at: index)
        } else {
            selectedIds.append(id)
        }
    }

    /// Kütüphaneyi izler; çağıran görev iptal edilince döner.
    func observeExercises() async {
        do {
            for try await exercises in repository.observeExercises() {
                self.exercises = exercises
                // Bu arada arşivlenen egzersiz seçimde kalmasın.
                let ids = Set(exercises.map(\.id))
                selectedIds.removeAll { !ids.contains($0) }
            }
        } catch {
            // Okuma hatası: liste son gelen değerde kalır.
        }
    }

    private var content: ExercisePickerUiState.Content {
        guard let exercises else { return .loading }
        guard !exercises.isEmpty else { return .emptyLibrary }
        let sections = exerciseSections(exercises, query: query, muscleGroup: nil, locale: locale)
        return sections.isEmpty ? .noResults : .sections(sections)
    }
}
