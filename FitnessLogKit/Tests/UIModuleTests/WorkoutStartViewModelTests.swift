import Domain
import Foundation
import Synchronization
import TestSupport
import Testing

@testable import UI

/// Başlat ekranı: bildirim izni başlatta istenir, izin sonucu başlatmayı etkilemez, tek aktif antrenman.
@MainActor
struct WorkoutStartViewModelTests {
    private let store = InMemoryStore()
    private let workouts: FakeWorkoutRepository
    private let clock = AppClock.fixed(Date(timeIntervalSince1970: 1_000_000))
    private let scheduler: AuthorizationRecordingScheduler
    private let viewModel: WorkoutStartViewModel

    init() {
        workouts = FakeWorkoutRepository(store: store)
        scheduler = AuthorizationRecordingScheduler(workouts: workouts)
        viewModel = WorkoutStartViewModel(
            workoutRepository: workouts, routineRepository: FakeRoutineRepository(store: store), clock: clock,
            notificationScheduler: scheduler)
    }

    @Test func startRequestsAuthorizationOnceBeforeCreatingTheWorkout() async throws {
        viewModel.onEvent(.startTapped)
        await viewModel.lastTask?.value

        #expect(scheduler.requests.withLock { $0 } == 1)
        #expect(scheduler.activeWorkoutExistedAtRequest.withLock { $0 } == [false])
        #expect(try await activeWorkout() != nil)
    }

    /// Fake planlayıcı izni hiç vermez (reddedilmiş gibi); antrenman yine başlar.
    @Test func workoutStartsEvenWhenAuthorizationIsDenied() async throws {
        viewModel.onEvent(.startTapped)
        await viewModel.lastTask?.value

        let active = try #require(try await activeWorkout())
        #expect(active.startedAt == clock.now())
        #expect(viewModel.uiState == WorkoutStartUiState())
    }

    @Test func startingAgainWithAnActiveWorkoutDoesNotCreateAnother() async throws {
        let existingId = try await workouts.createWorkout(startedAt: clock.now().addingTimeInterval(-600), name: nil)

        viewModel.onEvent(.startTapped)
        await viewModel.lastTask?.value

        #expect(try await activeWorkout()?.id == existingId)
        // Fake id'leri sırayla verir: yeni bir antrenman oluşsaydı bu id'yi alırdı.
        #expect(try await firstValue(workouts.observeWorkout(id: existingId + 1)) == .some(nil))
        #expect(viewModel.uiState.message == nil)
    }

    private func activeWorkout() async throws -> Workout? {
        guard case .some(let active?) = try await firstValue(workouts.observeActiveWorkout()) else { return nil }
        return active
    }
}

/// İzin isteklerini sayar ve istek anında aktif antrenman olup olmadığını kaydeder; izni vermez.
private final class AuthorizationRecordingScheduler: RestNotificationScheduler {
    let requests = Mutex(0)
    let activeWorkoutExistedAtRequest = Mutex<[Bool]>([])
    private let workouts: FakeWorkoutRepository

    init(workouts: FakeWorkoutRepository) {
        self.workouts = workouts
    }

    func requestAuthorizationIfNeeded() async {
        requests.withLock { $0 += 1 }
        let active = try? await firstValue(workouts.observeActiveWorkout())
        activeWorkoutExistedAtRequest.withLock { $0.append(active??.id != nil) }
    }

    func schedule(at date: Date) {}
    func cancel() {}
}
