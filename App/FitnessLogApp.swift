import SwiftUI
import UI

@main
struct FitnessLogApp: App {
    private let container = AppContainer()

    var body: some Scene {
        WindowGroup {
            RootView(exerciseRepository: container.exerciseRepository)
        }
    }
}
