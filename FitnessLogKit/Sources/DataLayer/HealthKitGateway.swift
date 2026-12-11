#if canImport(HealthKit)
    import Domain
    import Foundation
    import HealthKit
    import os

    /// `HealthGateway`'in HealthKit implementasyonu (spec §9): antrenman başına, sync id'siyle anahtarlanan tek
    /// `HKWorkout`. Upsert aynı sync id ve daha yüksek sync version ile yeniden kaydetmektir; HealthKit eski kaydı
    /// kendisi değiştirir.
    ///
    /// Hatalar burada loglanır ve fırlatılır (giriş kuyrukta kalır); çağıranın iptali loglanmadan iletilir.
    public struct HealthKitGateway: HealthGateway {
        /// `upsert`'e bitmemiş antrenman geldi (`SyncHealth` bunu yapmaz).
        struct UnfinishedWorkoutError: Error {}
        /// `finishWorkout()` hata vermeden kayıt döndürmedi; giriş kuyrukta kalsın diye hata sayılır.
        struct WorkoutNotSavedError: Error {}

        private static let logger = Logger(subsystem: "com.efenlbnt.fitnesslog", category: "HealthSync")

        private let store: HKHealthStore

        public init() {
            store = HKHealthStore()
        }

        public var isAvailable: Bool {
            HKHealthStore.isHealthDataAvailable()
        }

        public func authorizationStatus() -> HealthAuthorizationStatus {
            guard isAvailable else { return .notDetermined }
            switch store.authorizationStatus(for: .workoutType()) {
            case .sharingAuthorized: return .authorized
            case .sharingDenied: return .denied
            case .notDetermined: return .notDetermined
            @unknown default: return .notDetermined
            }
        }

        public func requestAuthorization() async {
            guard isAvailable else { return }
            do {
                try await store.requestAuthorization(toShare: [.workoutType()], read: [])
            } catch {
                Self.logger.error("Could not request Health authorization: \(error, privacy: .public)")
            }
        }

        /// Hata fırlatır (runner loglar ve giriş kuyrukta kalır). Başlayan ama kaydedilemeyen builder atılır.
        public func upsert(_ workout: Workout, version: Int64) async throws {
            guard let finishedAt = workout.finishedAt else { throw UnfinishedWorkoutError() }
            let configuration = HKWorkoutConfiguration()
            configuration.activityType = .traditionalStrengthTraining
            let builder = HKWorkoutBuilder(healthStore: store, configuration: configuration, device: .local())
            try await builder.beginCollection(at: workout.startedAt)
            do {
                try await builder.addMetadata(
                    HealthKitWorkoutMapping.metadata(for: workout, version: version, timeZone: .current)
                )
                try await builder.endCollection(
                    at: HealthKitWorkoutMapping.endDate(startedAt: workout.startedAt, finishedAt: finishedAt)
                )
                guard try await builder.finishWorkout() != nil else { throw WorkoutNotSavedError() }
            } catch {
                builder.discardWorkout()
                throw error
            }
        }

        /// Silinecek kayıt yoksa başarılıdır. Yalnızca bu uygulamanın yazdığı kayıtlar silinir. Hata fırlatır (runner
        /// loglar ve giriş kuyrukta kalır).
        public func delete(workoutId: Int64) async throws {
            let predicate = NSCompoundPredicate(andPredicateWithSubpredicates: [
                HKQuery.predicateForObjects(
                    withMetadataKey: HKMetadataKeySyncIdentifier,
                    allowedValues: [HealthKitWorkoutMapping.syncIdentifier(workoutId: workoutId)]
                ),
                HKQuery.predicateForObjects(from: HKSource.default()),
            ])
            _ = try await store.deleteObjects(of: .workoutType(), predicate: predicate)
        }
    }
#endif
