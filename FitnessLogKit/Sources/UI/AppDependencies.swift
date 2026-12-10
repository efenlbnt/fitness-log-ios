import Domain

/// Kompozisyon kökünün (`AppContainer`) ekranlara verdiği bağımlılıklar.
@MainActor
public struct AppDependencies {
    public let clock: AppClock
    public let exerciseRepository: any ExerciseRepository
    public let workoutRepository: any WorkoutRepository
    public let routineRepository: any RoutineRepository
    /// Uygulama ömrü boyunca tek örnek.
    public let restTimer: RestTimer
    /// Bildirim izni ilk "Antrenman başlat"ta bunun üzerinden istenir.
    public let restNotificationScheduler: any RestNotificationScheduler

    public init(
        clock: AppClock,
        exerciseRepository: any ExerciseRepository,
        workoutRepository: any WorkoutRepository,
        routineRepository: any RoutineRepository,
        restTimer: RestTimer,
        restNotificationScheduler: any RestNotificationScheduler
    ) {
        self.clock = clock
        self.exerciseRepository = exerciseRepository
        self.workoutRepository = workoutRepository
        self.routineRepository = routineRepository
        self.restTimer = restTimer
        self.restNotificationScheduler = restNotificationScheduler
    }
}
