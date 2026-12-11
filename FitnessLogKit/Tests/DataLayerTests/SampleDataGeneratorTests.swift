#if DEBUG
    import DataLayer
    import Domain
    import Foundation
    import GRDB
    import Testing

    /// Debug örnek veri üreticisi (spec §8) hazır egzersizli bellek içi veritabanına karşı.
    struct SampleDataGeneratorTests {
        /// Cumartesi 22:00 (İstanbul); hafta pazar başlar, bu haftanın bugünden önceki 6 günü 5 antrenmana yeter.
        private static let now = Date(timeIntervalSince1970: 1_796_497_200)  // 2026-12-05T19:00:00Z
        private static let calendar: Calendar = {
            var calendar = Calendar(identifier: .gregorian)
            calendar.timeZone = TimeZone(identifier: "Europe/Istanbul") ?? .gmt
            calendar.firstWeekday = 1
            return calendar
        }()

        private let writer: any DatabaseWriter
        private let generator: SampleDataGenerator

        init() throws {
            writer = try AppDatabase.makeInMemory()
            generator = SampleDataGenerator(writer: writer, clock: .fixed(Self.now))
        }

        @Test func generateWritesFortyFinishedWorkoutsAndThreeRoutines() async throws {
            let written = try await generator.generate(calendar: Self.calendar)

            #expect(written == (workouts: 40, routines: 3))
            #expect(try count("workout") == 40)
            #expect(try count("workout", where: "finished_at IS NULL") == 0)
            #expect(try count("workout_exercise") == 160)
            #expect(try count("workout_set") == 520)
            #expect(try count("workout_set", where: "completed = 0") == 0)
            #expect(try names("SELECT name FROM routine ORDER BY name") == ["Legs", "Pull", "Push"])
            #expect(try count("routine_exercise") == 12)
        }

        /// Açık bir rutin gözlemi (Antrenman sekmesi) üretimi görür: boş listeden sonra üç rutin gelir.
        @Test func runningRoutineObservationSeesTheGeneratedRoutines() async throws {
            var emitted: [[String]] = []
            for try await routines in GRDBRoutineRepository(writer: writer).observeRoutines() {
                emitted.append(routines.map(\.name))
                guard routines.isEmpty else { break }
                try await generator.generate(calendar: Self.calendar)
            }

            #expect(emitted == [[], ["Legs", "Pull", "Push"]])
        }

        @Test func workoutDatesAreInTheLastTwelveWeeksAndBeforeToday() async throws {
            try await generator.generate(calendar: Self.calendar)

            let startedAt = try await writer.read { db in
                try Int64.fetchAll(db, sql: "SELECT started_at FROM workout").map {
                    Date(timeIntervalSince1970: Double($0) / 1000)
                }
            }
            let today = Self.calendar.startOfDay(for: Self.now)
            let currentWeek = try #require(Self.calendar.dateInterval(of: .weekOfYear, for: Self.now)?.start)
            let firstWeek = try #require(Self.calendar.date(byAdding: .weekOfYear, value: -11, to: currentWeek))
            #expect(startedAt.count == 40)
            #expect(startedAt.allSatisfy { $0 >= firstWeek && $0 < today })
        }

        @Test func generatingAgainOrOnAnotherDatabaseWritesTheSameData() async throws {
            try await generator.generate(calendar: Self.calendar)
            let first = try snapshot(writer)

            try await generator.generate(calendar: Self.calendar)
            let other = try AppDatabase.makeInMemory()
            try await SampleDataGenerator(writer: other, clock: .fixed(Self.now)).generate(calendar: Self.calendar)

            #expect(try snapshot(writer) == first)
            #expect(try snapshot(other) == first)
            #expect(try count("routine") == 3)
        }

        @Test func generatedDataHasCompletedWeightedSetsForRecordsAndVolume() async throws {
            try await generator.generate(calendar: Self.calendar)

            let weightedSets = try await writer.read { db in
                try Int.fetchOne(
                    db,
                    sql: """
                        SELECT COUNT(*) FROM workout_set s
                        JOIN workout_exercise we ON we.id = s.workout_exercise_id
                        JOIN exercise e ON e.id = we.exercise_id
                        WHERE e.type = 'WEIGHT_REPS' AND s.completed = 1 AND s.weight_kg > 0 AND s.reps > 0
                        """
                ) ?? 0
            }
            #expect(weightedSets > 0)
        }

        @Test func eachWeightedExerciseHasItsHighestWeightInItsLastWorkout() async throws {
            try await generator.generate(calendar: Self.calendar)

            // Son haftada hafif gün yok: her grafik zirvesinde biter.
            let rows = try await writer.read { db in
                try Row.fetchAll(
                    db,
                    sql: """
                        SELECT e.name AS name, MAX(s.weight_kg) AS top FROM workout_set s
                        JOIN workout_exercise we ON we.id = s.workout_exercise_id
                        JOIN workout w ON w.id = we.workout_id
                        JOIN exercise e ON e.id = we.exercise_id
                        WHERE e.type = 'WEIGHT_REPS'
                        GROUP BY w.id, e.id ORDER BY w.started_at
                        """
                )
                .map { (name: $0["name"] as String, top: $0["top"] as Double) }
            }
            let topsByExercise = Dictionary(grouping: rows, by: \.name).mapValues { $0.map(\.top) }
            #expect(topsByExercise.count == 9)
            for (name, tops) in topsByExercise {
                #expect(tops.last == tops.max(), "\(name)")
            }
        }

        @Test func generateReplacesWorkoutsAndRoutinesButKeepsExercises() async throws {
            try await insertUserData()
            let exercises = try count("exercise")

            try await generator.generate(calendar: Self.calendar)

            #expect(try count("workout") == 40)
            #expect(try count("workout", where: "name = 'Mine'") == 0)
            #expect(try count("routine", where: "name = 'Mine'") == 0)
            #expect(try count("exercise") == exercises)
        }

        @Test func deleteAllRemovesWorkoutsAndRoutinesButKeepsExercises() async throws {
            try await generator.generate(calendar: Self.calendar)
            try await insertUserData()
            let exercises = try count("exercise")

            try await generator.deleteAll()

            for table in ["workout", "workout_exercise", "workout_set", "routine", "routine_exercise"] {
                #expect(try count(table) == 0, "\(table)")
            }
            #expect(try count("exercise") == exercises)
            #expect(exercises == 64)
        }

        @Test func generateQueuesEveryWrittenWorkoutForHealthSync() async throws {
            try await generator.generate(calendar: Self.calendar)

            let queued = try names("SELECT CAST(workout_id AS TEXT) FROM health_sync_queue ORDER BY workout_id")
            #expect(queued == (try names("SELECT CAST(id AS TEXT) FROM workout ORDER BY id")))
            #expect(queued.count == 40)
        }

        /// Android'deki gibi: silinen bitmiş antrenmanlar kuyruğa girer (sağlık kayıtları da silinsin), devam eden
        /// girmez; kuyruk temizlenmez.
        @Test func deleteAllQueuesTheDeletedFinishedWorkoutsOnly() async throws {
            try await generator.generate(calendar: Self.calendar)
            try await insertUserData()
            let finishedIds = try names(
                "SELECT CAST(id AS TEXT) FROM workout WHERE finished_at IS NOT NULL ORDER BY id")

            try await generator.deleteAll()

            let queued = try names("SELECT CAST(workout_id AS TEXT) FROM health_sync_queue ORDER BY workout_id")
            #expect(finishedIds.count == 41)
            #expect(queued == finishedIds)
        }

        // MARK: - Yardımcılar

        /// Kullanıcının kendi verisi: bitmiş ve devam eden antrenman, bir rutin.
        private func insertUserData() async throws {
            try await writer.write { db in
                try db.execute(sql: "INSERT INTO workout (started_at, finished_at, name) VALUES (1, 2, 'Mine')")
                try db.execute(sql: "INSERT INTO workout (started_at) VALUES (3)")
                try db.execute(sql: "INSERT INTO routine (name) VALUES ('Mine')")
            }
        }

        private func count(_ table: String, where condition: String = "1") throws -> Int {
            try writer.read { db in try Int.fetchOne(db, sql: "SELECT COUNT(*) FROM \(table) WHERE \(condition)") ?? 0 }
        }

        private func names(_ sql: String) throws -> [String] {
            try writer.read { db in try String.fetchAll(db, sql: sql) }
        }

        /// id'ler hariç tüm antrenman, set ve rutin satırları, sıralı.
        private func snapshot(_ writer: any DatabaseWriter) throws -> [Row] {
            try writer.read { db in
                try Row.fetchAll(
                    db,
                    sql: """
                        SELECT w.started_at, w.finished_at, w.name, e.name, we.position, we.target_reps, we.rest_sec,
                            s.position, s.weight_kg, s.reps, s.duration_sec, s.completed
                        FROM workout w
                        JOIN workout_exercise we ON we.workout_id = w.id
                        JOIN exercise e ON e.id = we.exercise_id
                        JOIN workout_set s ON s.workout_exercise_id = we.id
                        ORDER BY w.started_at, we.position, s.position
                        """
                )
                    + Row.fetchAll(
                        db,
                        sql: """
                            SELECT r.name, e.name, re.position, re.target_sets, re.target_reps, re.rest_sec
                            FROM routine r
                            JOIN routine_exercise re ON re.routine_id = r.id
                            JOIN exercise e ON e.id = re.exercise_id
                            ORDER BY r.name, re.position
                            """
                    )
            }
        }
    }
#endif
