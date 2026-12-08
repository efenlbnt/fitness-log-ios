import Foundation

/// Bir antrenman oturumu.
public struct Workout: Sendable, Hashable {
    /// Kaydedilene kadar `0`.
    public var id: Int64
    public var startedAt: Date
    /// Antrenman sürerken `nil`.
    public var finishedAt: Date?
    /// Başlatıldığı rutinin adı (başlangıçta kopyalanır; rutin değişse de geçmiş değişmez); boş antrenmanda `nil`.
    public var name: String?
    public var note: String?
    /// `position` artan sıralı.
    public var exercises: [WorkoutExercise]

    public init(
        id: Int64 = 0,
        startedAt: Date,
        finishedAt: Date? = nil,
        name: String? = nil,
        note: String? = nil,
        exercises: [WorkoutExercise] = []
    ) {
        self.id = id
        self.startedAt = startedAt
        self.finishedAt = finishedAt
        self.name = name
        self.note = note
        self.exercises = exercises
    }
}
