import Domain
import Foundation

extension String {
    /// Arama için normalize eder: kırpar, büyük/küçük harfi katlar ve Türkçe `İ`/`ı` ile Latin `I`/`i`'yi aynı
    /// harf sayar; böylece cihaz dilinden bağımsız olarak "incline" "İncline" ile, "ıs" "Is" ile eşleşir.
    func normalizedForSearch() -> String {
        let folded = trimmingCharacters(in: .whitespacesAndNewlines)
            .map { $0 == "İ" || $0 == "I" || $0 == "ı" ? "i" : $0 }
        return String(folded).lowercased()
    }
}

/// `muscleGroup`'a (`nil` = hepsi) VE `query`'ye uyan egzersizleri `MuscleGroup` sırasında gruplar; boş grup
/// yoktur. Grup içinde görünen ada göre `locale`'e duyarlı sıralar. Boş/boşluk sorgu hepsiyle eşleşir.
func exerciseSections(
    _ exercises: [Exercise],
    query: String,
    muscleGroup: MuscleGroup?,
    locale: Locale
) -> [ExerciseSection] {
    let normalizedQuery = query.normalizedForSearch()
    let byMuscleGroup = Dictionary(
        grouping: exercises.filter {
            (muscleGroup == nil || $0.muscleGroup == muscleGroup) && $0.matches(normalizedQuery)
        },
        by: \.muscleGroup
    )
    return MuscleGroup.allCases.compactMap { group in
        guard let exercises = byMuscleGroup[group] else { return nil }
        let items =
            exercises
            .map { ExerciseListItem($0, locale: locale) }
            .sorted {
                $0.displayName.compare($1.displayName, options: [], range: nil, locale: locale) == .orderedAscending
            }
        return ExerciseSection(muscleGroup: group, items: items)
    }
}

extension Exercise {
    /// İki adda da arar; `normalizedQuery` önceden normalize edilmiş olmalı. Boş sorgu her şeyle eşleşir.
    fileprivate func matches(_ normalizedQuery: String) -> Bool {
        normalizedQuery.isEmpty
            || name.normalizedForSearch().contains(normalizedQuery)
            || nameTr?.normalizedForSearch().contains(normalizedQuery) == true
    }
}

extension ExerciseListItem {
    fileprivate init(_ exercise: Exercise, locale: Locale) {
        self.init(
            id: exercise.id,
            displayName: exercise.displayName(for: locale),
            equipment: exercise.equipment,
            isCustom: exercise.isCustom
        )
    }
}
