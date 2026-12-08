import DataLayer
import Domain
import Foundation

/// Kompozisyon kökü: uygulamanın bağımlılıklarını tek yerde kurar.
@MainActor
final class AppContainer {
    let clock: AppClock
    let exerciseRepository: any ExerciseRepository
    let workoutRepository: any WorkoutRepository
    let routineRepository: any RoutineRepository

    /// `-uiTesting` başlatma argümanıyla her açılışta hazır egzersizlerle yüklü bellek içi veritabanı kullanılır.
    init(clock: AppClock = .system) {
        self.clock = clock
        do {
            let database =
                try ProcessInfo.processInfo.arguments.contains("-uiTesting")
                ? AppDatabase.makeInMemory() : AppDatabase.makeDefault()
            exerciseRepository = GRDBExerciseRepository(writer: database)
            workoutRepository = GRDBWorkoutRepository(writer: database)
            routineRepository = GRDBRoutineRepository(writer: database)
        } catch {
            // Veritabanı açılamıyor veya migration başarısız: uygulama veri olmadan çalışamaz.
            fatalError("Veritabanı açılamadı: \(error)")
        }
    }
}
