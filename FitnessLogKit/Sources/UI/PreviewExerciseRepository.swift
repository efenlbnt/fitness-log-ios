#if DEBUG
    import Domain

    /// Yalnızca `#Preview`'lar için sabit listeli repository (TestSupport UI'dan import edilemez).
    struct PreviewExerciseRepository: ExerciseRepository {
        var exercises: [Exercise] = [
            Exercise(
                id: 1, name: "Bench Press", nameTr: "Bench Press", muscleGroup: .chest, equipment: .barbell,
                type: .weightReps, isCustom: false),
            Exercise(
                id: 2, name: "Push-Up", nameTr: "Şınav", muscleGroup: .chest, equipment: .bodyweight,
                type: .bodyweightReps, isCustom: false),
            Exercise(
                id: 3, name: "Pull-Up", nameTr: "Barfiks", muscleGroup: .back, equipment: .bodyweight,
                type: .bodyweightReps, isCustom: false),
            Exercise(
                id: 4, name: "Plank", nameTr: "Plank", muscleGroup: .core, equipment: .bodyweight, type: .duration,
                isCustom: false),
            Exercise(
                id: 5, name: "Sled Push", muscleGroup: .fullBody, equipment: .other, type: .weightReps,
                isCustom: true),
        ]

        func observeExercises() -> any AsyncSequence<[Exercise], any Error> & Sendable {
            AsyncThrowingStream { $0.yield(exercises) }
        }

        func addExercise(_ exercise: Exercise) async throws -> Int64 { 0 }

        func updateExercise(_ exercise: Exercise) async throws {}

        func deleteOrArchive(id: Int64) async throws -> ExerciseRemoval { .deleted }
    }
#endif
