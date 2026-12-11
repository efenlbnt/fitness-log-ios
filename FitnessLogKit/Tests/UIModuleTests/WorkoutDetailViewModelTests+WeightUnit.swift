import Domain
import Foundation
import TestSupport
import Testing

@testable import UI

/// Geçmiş düzenlemede ağırlık birimi (spec §10): giriş seçili birimde, saklanan kg korunur, birim değişimi yalnız
/// metni yeniden yazar. Fikstür `WorkoutDetailViewModelTests`'te.
extension WorkoutDetailViewModelTests {
    /// lb'de açılan düzenleyici saklanan kg'ı lb gösterir; açıp kaydetmek ve birim değiştirmek kg'ı kaydırmaz.
    @Test func editingInPoundsKeepsTheStoredKg() async throws {
        let loaded = try await makeLoadedViewModel()
        let viewModel = loaded.viewModel
        let observation = loaded.observation
        let id = loaded.workoutId
        defer { observation.cancel() }
        viewModel.onEvent(.weightUnitChanged(.lb))
        viewModel.onEvent(.editTapped)
        let edit = try #require(viewModel.uiState.edit)
        let benchSets = edit.exercises[0].sets
        #expect(viewModel.inputs[benchSets[0].id]?.weight == "220.46")
        #expect(viewModel.inputs[benchSets[1].id]?.weight == "135")

        // Birim değişimi tek başına kaydedilmemiş değişiklik değildir.
        viewModel.onEvent(.weightUnitChanged(.kg))
        #expect(viewModel.inputs[benchSets[1].id]?.weight == "61.23")
        viewModel.onEvent(.cancelTapped)
        #expect(viewModel.uiState.dialog == nil)
        #expect(viewModel.uiState.edit == nil)

        viewModel.onEvent(.editTapped)
        viewModel.onEvent(.setTextChanged(setId: benchSets[0].id, field: .weight, text: "135"))  // kg
        viewModel.onEvent(.weightUnitChanged(.lb))
        #expect(viewModel.inputs[benchSets[0].id]?.weight == "297.62")
        viewModel.onEvent(.setTextChanged(setId: benchSets[0].id, field: .reps, text: "4"))
        viewModel.onEvent(.saveTapped)
        await viewModel.lastTask?.value

        let sets = try #require(try await stored(id)?.exercises[0].sets)
        // Lb'ye geçmek kg'da yazılan 135'i yuvarlamadı; dokunulmayan set aynen kaldı.
        #expect(sets.map(\.weightKg) == [135, 61.234_969_95])
        #expect(sets.map(\.reps) == [4, 8])
    }

    @Test func weightTypedInPoundsIsSavedAsKg() async throws {
        let loaded = try await makeLoadedViewModel()
        let viewModel = loaded.viewModel
        let observation = loaded.observation
        let id = loaded.workoutId
        defer { observation.cancel() }
        viewModel.onEvent(.weightUnitChanged(.lb))
        viewModel.onEvent(.editTapped)
        let benchSets = try #require(viewModel.uiState.edit?.exercises[0].sets)

        viewModel.onEvent(.setTextChanged(setId: benchSets[0].id, field: .weight, text: "135"))
        viewModel.onEvent(.saveTapped)
        await viewModel.lastTask?.value

        let saved = try #require(try await stored(id)?.exercises[0].sets[0].weightKg)
        #expect(abs(saved - 61.234_969_95) < 1e-9)
    }
}
