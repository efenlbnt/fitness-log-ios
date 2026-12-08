import Domain
import Foundation
import Testing

@testable import UI

/// Kütüphane ViewModel'inde arama, kas grubu filtresi, boş durumlar ve görünen ad (spec §2, §4).
@MainActor
struct ExerciseLibrarySearchTests {
    nonisolated static let searches: [(query: String, ids: [Int64])] = [
        ("ışık", [9]), ("IŞIK", [9]), ("Işık yürüyüşü", [9]),
        ("incline", [2]), ("İNCLİNE", [2]), ("ınclıne", [2]), ("İncline", [2]),
        ("Pull-up", [6]), ("PULL-UP", [6]), ("pull-", [6]),
        ("barfiks", [6]), ("BARFİKS", [6]), ("ŞINAV", [3]), ("lat çekiş", [5]),
        ("  squat  ", [7]),
    ]

    @Test(arguments: searches, ["en", "tr"])
    func searchMatchesBothNamesIgnoringCaseAndTurkishI(search: (query: String, ids: [Int64]), language: String)
        async throws
    {
        let fixture = try await ExerciseLibraryFixture(language: language)

        fixture.viewModel.query = search.query

        #expect(fixture.ids == search.ids)
    }

    @Test func searchAndFilterCombineAndAnotherChipReplacesTheSelection() async throws {
        let fixture = try await ExerciseLibraryFixture()
        let viewModel = fixture.viewModel

        viewModel.query = "press"
        #expect(fixture.ids == [1, 2, 8])

        viewModel.onEvent(.muscleGroupTapped(.chest))
        #expect(fixture.ids == [1, 2])

        viewModel.onEvent(.muscleGroupTapped(.shoulders))
        #expect(fixture.state.selectedMuscleGroup == .shoulders)
        #expect(fixture.ids == [8])
    }

    @Test func noResultsIsReportedForQueryOrFilterAndClearsAgain() async throws {
        let fixture = try await ExerciseLibraryFixture()
        let viewModel = fixture.viewModel

        viewModel.query = "zzz"
        #expect(fixture.state.content == .noResults)

        viewModel.query = ""
        #expect(fixture.ids.count == ExerciseLibraryFixture.library.count)

        viewModel.onEvent(.muscleGroupTapped(.calves))
        #expect(fixture.state.content == .noResults)

        viewModel.onEvent(.muscleGroupTapped(.calves))
        #expect(fixture.ids.count == ExerciseLibraryFixture.library.count)
    }

    @Test(arguments: [
        (
            "en",
            [
                ["Bench Press", "Cable Crossover", "Incline Dumbbell Press", "Push-up"],
                ["Lat Pulldown", "Pull-up"], ["My Press"], ["Squat"], ["Işık Yürüyüşü"],
            ]
        ),
        (
            "tr",
            [
                // Türkçe sıralama: Ç, C ile D arasında; İ, I'dan sonra; Ş, S'den sonra.
                ["Çapraz Kablo", "Göğüs Pres", "İncline Dumbbell Press", "Şınav"],
                // İngilizce ada göre değil, Türkçe görünen ada göre sıralı.
                ["Barfiks", "Lat Çekiş"],
                // `nameTr`'si olmayan özel egzersiz `name` ile görünür.
                ["My Press"], ["Squat"], ["Işık Yürüyüşü"],
            ]
        ),
    ])
    func displayNamesFollowLocaleAndAreSortedWithinGroups(language: String, expected: [[String]]) async throws {
        let fixture = try await ExerciseLibraryFixture(language: language)

        guard case .sections(let sections) = fixture.state.content else {
            Issue.record("expected sections, got \(fixture.state.content)")
            return
        }
        #expect(sections.map(\.muscleGroup) == [.chest, .back, .shoulders, .quads, .fullBody])
        #expect(sections.map { $0.items.map(\.displayName) } == expected)
    }
}
