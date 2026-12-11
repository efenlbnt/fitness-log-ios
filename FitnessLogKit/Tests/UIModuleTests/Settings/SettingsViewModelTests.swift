import Domain
import Foundation
import TestSupport
import Testing

@testable import UI

/// Ayarlar ekranı: kullanıcı ayarları, hatırlatıcı, CSV dışa aktarma ve sağlık bölümü; gerçek use case'ler ve
/// fake'lerle. Senkronu açmanın etkisi kuyruktan (`enqueueAllFinished`) ve anahtardan okunur.
/// Şimdi: 1 Ocak 1970 perşembe 00:16 (UTC).
@MainActor
struct SettingsViewModelTests {
    let store = InMemoryStore()
    let gateway = FakeHealthGateway()
    let workouts: FakeWorkoutRepository
    let healthSync: FakeHealthSyncRepository
    let settings = FakeSettingsRepository()
    let reminders = FakeReminderScheduler()
    let clock = AppClock.fixed(Date(timeIntervalSince1970: 1_000))

    init() {
        workouts = FakeWorkoutRepository(store: store)
        healthSync = FakeHealthSyncRepository(store: store, clock: clock)
    }

    private var authorizationRequests: Int {
        gateway.calls.filter { $0 == .requestAuthorization }.count
    }

    /// Senkronlanmış bitmiş antrenman: bitirmenin kuyruğa eklediği giriş temizlenir ki kuyruk yalnız ViewModel'in
    /// yaptığını göstersin.
    func finishedWorkout() async throws -> Int64 {
        let id = try await workouts.createWorkout(startedAt: Date(timeIntervalSince1970: 0), name: nil)
        try await workouts.finishWorkout(id: id, finishedAt: Date(timeIntervalSince1970: 60))
        for entry in healthSync.queued {
            try await healthSync.deleteIfVersion(workoutId: entry.workoutId, version: entry.version)
        }
        return id
    }

    /// ViewModel'i (gateway'in o anki izin durumuyla) kurar, anahtarı ve ayarları izlerken `body`'yi çalıştırır.
    func withViewModel(
        healthSync: (any HealthSyncRepository)? = nil,
        workoutRepository: (any WorkoutRepository)? = nil,
        _ body: (SettingsViewModel) async throws -> Void
    ) async throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt
        let viewModel = SettingsViewModel(
            gateway: gateway,
            healthSync: healthSync ?? self.healthSync,
            settingsRepository: settings,
            reminderScheduler: reminders,
            workoutRepository: workoutRepository ?? workouts,
            clock: clock,
            calendar: calendar,
            locale: Locale(identifier: "en_US")
        )
        let observing = Task { await viewModel.observeSyncEnabled() }
        let observingSettings = Task { await viewModel.observeSettings() }
        defer {
            observing.cancel()
            observingSettings.cancel()
        }
        try await body(viewModel)
    }

    func send(_ event: SettingsUiEvent, to viewModel: SettingsViewModel) async {
        viewModel.onEvent(event)
        await viewModel.lastUpdate?.value
        await viewModel.lastTask?.value
    }

    @Test func unsupportedDeviceHidesTheSection() async throws {
        gateway.isAvailable = false
        try await healthSync.setEnabled(true)

        try await withViewModel { viewModel in
            await Task.yield()
            #expect(viewModel.uiState.health == nil)
        }
    }

    @Test func sectionAppearsOnceTheSwitchIsReadAndFollowsIt() async throws {
        try await withViewModel { viewModel in
            try await eventually { viewModel.uiState.health != nil }
            #expect(viewModel.uiState.health == HealthSectionUi(isSyncEnabled: false))

            // Anahtar başka yerden değişirse (ör. kompozisyon kökü) ekran izler.
            try await healthSync.setEnabled(true)
            try await eventually { viewModel.uiState.health?.isSyncEnabled == true }
        }
    }

    @Test func turningOnWithPermissionQueuesAllFinishedAndTurnsOn() async throws {
        let first = try await finishedWorkout()
        let second = try await finishedWorkout()

        try await withViewModel { viewModel in
            try await eventually { viewModel.uiState.health != nil }
            await send(.healthSyncToggled(true), to: viewModel)

            #expect(viewModel.uiState.health == HealthSectionUi(isSyncEnabled: true))
            #expect(Set(healthSync.queued.map(\.workoutId)) == [first, second])
            #expect(authorizationRequests == 0)
        }
    }

    @Test func turningOnAsksForPermissionIfNotAskedYet() async throws {
        gateway.authorization = .notDetermined
        let workoutId = try await finishedWorkout()

        try await withViewModel { viewModel in
            try await eventually { viewModel.uiState.health != nil }
            await send(.healthSyncToggled(true), to: viewModel)

            #expect(authorizationRequests == 1)
            #expect(viewModel.uiState.health == HealthSectionUi(isSyncEnabled: true))
            #expect(healthSync.queued.map(\.workoutId) == [workoutId])
        }
    }

    /// iOS bir daha sormaz: senkron yine açılır, kart Ayarlar'a yönlendirir.
    @Test func turningOnAndDenyingShowsTheOpenSettingsCard() async throws {
        gateway.authorization = .notDetermined
        gateway.authorizationAfterRequest = .denied

        try await withViewModel { viewModel in
            try await eventually { viewModel.uiState.health != nil }
            await send(.healthSyncToggled(true), to: viewModel)

            #expect(viewModel.uiState.health == HealthSectionUi(isSyncEnabled: true, permissionCard: .openSettings))
        }
    }

    @Test func turningOnWhenDeniedDoesNotAskAgain() async throws {
        gateway.authorization = .denied

        try await withViewModel { viewModel in
            try await eventually { viewModel.uiState.health != nil }
            await send(.healthSyncToggled(true), to: viewModel)

            #expect(authorizationRequests == 0)
            #expect(viewModel.uiState.health == HealthSectionUi(isSyncEnabled: true, permissionCard: .openSettings))
        }
    }

    @Test func cardOnlyShowsWhileSyncIsOnWithoutPermission() async throws {
        gateway.authorization = .notDetermined

        try await withViewModel { viewModel in
            try await eventually { viewModel.uiState.health != nil }
            #expect(viewModel.uiState.health?.permissionCard == nil)

            try await healthSync.setEnabled(true)
            try await eventually { viewModel.uiState.health?.permissionCard == .request }
        }
    }

    @Test func grantingPermissionFromTheCardResyncsEverything() async throws {
        gateway.authorization = .notDetermined
        let workoutId = try await finishedWorkout()
        try await healthSync.setEnabled(true)

        try await withViewModel { viewModel in
            try await eventually { viewModel.uiState.health?.permissionCard == .request }
            await send(.grantHealthPermissionTapped, to: viewModel)

            #expect(authorizationRequests == 1)
            #expect(viewModel.uiState.health == HealthSectionUi(isSyncEnabled: true))
            #expect(healthSync.queued.map(\.workoutId) == [workoutId])
        }
    }

    @Test func denyingFromTheCardSwitchesToOpenSettingsWithoutResync() async throws {
        gateway.authorization = .notDetermined
        gateway.authorizationAfterRequest = .denied
        _ = try await finishedWorkout()
        try await healthSync.setEnabled(true)

        try await withViewModel { viewModel in
            try await eventually { viewModel.uiState.health?.permissionCard == .request }
            await send(.grantHealthPermissionTapped, to: viewModel)

            #expect(viewModel.uiState.health == HealthSectionUi(isSyncEnabled: true, permissionCard: .openSettings))
            #expect(healthSync.queued.isEmpty)
        }
    }

    /// İzin sistem Ayarları'nda verilip uygulamaya dönülünce kart kalkar ve her şey yeniden senkronlanır.
    @Test func permissionGrantedInSystemSettingsIsPickedUpOnReturnAndResyncs() async throws {
        gateway.authorization = .denied
        let workoutId = try await finishedWorkout()
        try await healthSync.setEnabled(true)

        try await withViewModel { viewModel in
            try await eventually { viewModel.uiState.health?.permissionCard == .openSettings }
            await send(.screenActive, to: viewModel)
            #expect(viewModel.uiState.health?.permissionCard == .openSettings)
            #expect(healthSync.queued.isEmpty)

            gateway.authorization = .authorized
            await send(.screenActive, to: viewModel)

            #expect(viewModel.uiState.health == HealthSectionUi(isSyncEnabled: true))
            #expect(healthSync.queued.map(\.workoutId) == [workoutId])
        }
    }

    @Test func permissionRevokedInSystemSettingsShowsTheCardOnReturn() async throws {
        try await healthSync.setEnabled(true)

        try await withViewModel { viewModel in
            try await eventually { viewModel.uiState.health != nil }
            #expect(viewModel.uiState.health?.permissionCard == nil)

            gateway.authorization = .denied
            await send(.screenActive, to: viewModel)

            #expect(viewModel.uiState.health == HealthSectionUi(isSyncEnabled: true, permissionCard: .openSettings))
        }
    }

    @Test func turningOffTurnsOffAndLeavesTheQueue() async throws {
        let workoutId = try await finishedWorkout()

        try await withViewModel { viewModel in
            try await eventually { viewModel.uiState.health != nil }
            await send(.healthSyncToggled(true), to: viewModel)
            let queued = healthSync.queued

            await send(.healthSyncToggled(false), to: viewModel)

            #expect(viewModel.uiState.health == HealthSectionUi(isSyncEnabled: false))
            #expect(healthSync.queued == queued)
            #expect(queued.map(\.workoutId) == [workoutId])
        }
    }

    @Test func switchWriteFailureKeepsTheSwitchAndShowsTheGenericError() async throws {
        let failing = FailingSwitchHealthSyncRepository(base: healthSync)

        try await withViewModel(healthSync: failing) { viewModel in
            try await eventually { viewModel.uiState.health != nil }
            await send(.healthSyncToggled(true), to: viewModel)

            #expect(viewModel.uiState.health == HealthSectionUi(isSyncEnabled: false))
            let message = try #require(viewModel.uiState.message)
            #expect(message.kind == .genericError)

            viewModel.onEvent(.messageDismissed(id: message.id))
            #expect(viewModel.uiState.message == nil)
        }
    }
}

/// Anahtarı yazamayan depo; geri kalanı `base`'e aktarır.
private struct FailingSwitchHealthSyncRepository: HealthSyncRepository {
    struct WriteError: Error {}

    let base: FakeHealthSyncRepository

    func observeIsEnabled() -> any AsyncSequence<Bool, any Error> & Sendable { base.observeIsEnabled() }
    func setEnabled(_ enabled: Bool) async throws { throw WriteError() }
    func pendingEntries() async throws -> [PendingHealthSync] { try await base.pendingEntries() }
    func observePending() -> any AsyncSequence<[PendingHealthSync], any Error> & Sendable { base.observePending() }
    func enqueueAllFinished() async throws { try await base.enqueueAllFinished() }
    func deleteIfVersion(workoutId: Int64, version: Int64) async throws {
        try await base.deleteIfVersion(workoutId: workoutId, version: version)
    }
}
