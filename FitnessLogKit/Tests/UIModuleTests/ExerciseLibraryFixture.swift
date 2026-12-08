import Domain
import Foundation
import TestSupport
import Testing

@testable import UI

/// Egzersiz kütüphanesi ViewModel testlerinin ortak kurulumu: `library` ile dolu fake repository'yi gözleyen bir
/// `ExercisesViewModel`. Gözlem görevi fixture bırakılınca iptal edilir.
@MainActor
final class ExerciseLibraryFixture {
    static let benchPressId: Int64 = 1
    static let myPressId: Int64 = 8
    static let isikId: Int64 = 9

    /// Fake id'leri 1'den sırayla verdiği için id'ler dizideki sıraya eşittir.
    static let library: [Exercise] = [
        builtIn("Bench Press", "Göğüs Pres", .chest),
        builtIn("Incline Dumbbell Press", "İncline Dumbbell Press", .chest),
        builtIn("Push-up", "Şınav", .chest),
        builtIn("Cable Crossover", "Çapraz Kablo", .chest),
        builtIn("Lat Pulldown", "Lat Çekiş", .back),
        builtIn("Pull-up", "Barfiks", .back),
        builtIn("Squat", "Squat", .quads),
        Exercise(name: "My Press", muscleGroup: .shoulders, equipment: .dumbbell, type: .weightReps, isCustom: true),
        Exercise(
            name: "Işık Yürüyüşü", muscleGroup: .fullBody, equipment: .bodyweight, type: .duration, isCustom: true),
    ]

    let store: InMemoryStore
    let repository: FakeExerciseRepository
    let viewModel: ExercisesViewModel
    let observation: Task<Void, Never>

    /// - Parameter wrap: ViewModel'e verilecek repository'yi sarar (ör. yazmayı başarısız kılmak için).
    init(
        language: String = "en",
        wrap: (FakeExerciseRepository) -> any ExerciseRepository = { $0 }
    ) async throws {
        let store = InMemoryStore()
        let repository = FakeExerciseRepository(store: store)
        for exercise in Self.library {
            _ = try await repository.addExercise(exercise)
        }
        let viewModel = ExercisesViewModel(repository: wrap(repository), locale: Locale(identifier: language))
        self.store = store
        self.repository = repository
        self.viewModel = viewModel
        observation = Task { await viewModel.observeExercises() }
        try await eventually { viewModel.uiState.content != .loading }
    }

    deinit {
        observation.cancel()
    }

    var state: ExercisesUiState { viewModel.uiState }

    var items: [ExerciseListItem] {
        guard case .sections(let sections) = state.content else { return [] }
        return sections.flatMap(\.items)
    }

    var ids: [Int64] { items.map(\.id) }

    var names: [String] { items.map(\.displayName) }

    /// Repository'deki (arşivlenmemiş) egzersizler.
    func storedExercises() async throws -> [Exercise] {
        try await firstValue(repository.observeExercises()) ?? []
    }

    /// Ekle editörünü açar ve geçerli bir form doldurur (ad hariç).
    func openAddEditor(name: String) {
        viewModel.onEvent(.addTapped)
        viewModel.editorName = name
        viewModel.onEvent(.editor(.muscleGroupChanged(.chest)))
        viewModel.onEvent(.editor(.equipmentChanged(.cable)))
    }

    private static func builtIn(_ name: String, _ nameTr: String, _ group: MuscleGroup) -> Exercise {
        Exercise(
            name: name, nameTr: nameTr, muscleGroup: group, equipment: .barbell, type: .weightReps, isCustom: false)
    }
}

/// `condition` doğru olana kadar bekler; `timeout` dolarsa test başarısız olur (sabit bekleme yok).
@MainActor
func eventually(
    timeout: Duration = .seconds(5),
    sourceLocation: SourceLocation = #_sourceLocation,
    _ condition: () -> Bool
) async throws {
    let deadline = ContinuousClock.now + timeout
    while !condition(), ContinuousClock.now < deadline {
        await Task.yield()
    }
    try #require(condition(), sourceLocation: sourceLocation)
}

/// Gözlem dizisinin ilk (güncel) değeri.
func firstValue<Element>(_ sequence: any AsyncSequence<Element, any Error>) async throws -> Element? {
    for try await value in sequence {
        return value
    }
    return nil
}
