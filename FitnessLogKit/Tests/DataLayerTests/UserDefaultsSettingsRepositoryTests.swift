import DataLayer
import Domain
import Foundation
import TestSupport
import Testing

/// `SettingsRepository` sözleşmesi (fake ve `UserDefaults` implementasyonu aynı testlerden geçer) ve `UserDefaults`'a
/// özgü kalıcılık / bozuk veri testleri. Her test kendi geçici suite'ini kullanır; suite test bitince silinir.
final class UserDefaultsSettingsRepositoryTests {
    enum Kind: CaseIterable, Sendable {
        case fake
        case userDefaults
    }

    private let suiteName = "UserDefaultsSettingsRepositoryTests-\(UUID().uuidString)"

    deinit {
        UserDefaults().removePersistentDomain(forName: suiteName)
    }

    private func defaults() throws -> UserDefaults {
        try #require(UserDefaults(suiteName: suiteName))
    }

    private func make(_ kind: Kind) throws -> any SettingsRepository {
        switch kind {
        case .fake: FakeSettingsRepository()
        case .userDefaults: UserDefaultsSettingsRepository(defaults: try defaults())
        }
    }

    // MARK: - Sözleşme (fake + gerçek)

    @Test(arguments: Kind.allCases)
    func startsWithDefaults(kind: Kind) throws {
        let settings = try make(kind).current

        #expect(settings == UserSettings())
        #expect(settings.weightUnit == .kg)
        #expect(settings.theme == .system)
        #expect(settings.defaultRestSec == 90)
        #expect(settings.weeklyStreakTargetDays == 4)
        #expect(settings.reminder == ReminderSettings(isEnabled: false, days: [], hour: 18, minute: 0))
    }

    @Test(arguments: Kind.allCases)
    func settersStoreEachField(kind: Kind) throws {
        let repository = try make(kind)

        repository.setWeightUnit(.lb)
        repository.setTheme(.dark)
        repository.setDefaultRestSec(150)
        repository.setWeeklyStreakTargetDays(7)
        repository.updateReminder { _ in
            ReminderSettings(isEnabled: true, days: [.monday, .friday], hour: 6, minute: 45)
        }

        #expect(
            repository.current
                == UserSettings(
                    weightUnit: .lb,
                    theme: .dark,
                    defaultRestSec: 150,
                    weeklyStreakTargetDays: 7,
                    reminder: ReminderSettings(isEnabled: true, days: [.monday, .friday], hour: 6, minute: 45)
                )
        )
    }

    @Test(arguments: Kind.allCases)
    func writesAreCoercedToTheirRanges(kind: Kind) throws {
        let repository = try make(kind)

        repository.setDefaultRestSec(-5)
        repository.setWeeklyStreakTargetDays(0)
        repository.updateReminder { _ in ReminderSettings(isEnabled: true, days: [.sunday], hour: -1, minute: 75) }
        #expect(repository.current.defaultRestSec == 0)
        #expect(repository.current.weeklyStreakTargetDays == 1)
        #expect(repository.current.reminder.hour == 0)
        #expect(repository.current.reminder.minute == 59)

        repository.setDefaultRestSec(601)
        repository.setWeeklyStreakTargetDays(8)
        repository.updateReminder { _ in ReminderSettings(isEnabled: true, days: [.sunday], hour: 24, minute: -1) }
        #expect(repository.current.defaultRestSec == 600)
        #expect(repository.current.weeklyStreakTargetDays == 7)
        #expect(repository.current.reminder.hour == 23)
        #expect(repository.current.reminder.minute == 0)
    }

    @Test(arguments: Kind.allCases)
    func updateReminderTransformsTheStoredValue(kind: Kind) throws {
        let repository = try make(kind)
        repository.updateReminder { _ in ReminderSettings(isEnabled: false, days: [.tuesday], hour: 7, minute: 30) }

        repository.updateReminder { reminder in
            var reminder = reminder
            reminder.isEnabled = true
            reminder.days.insert(.thursday)
            return reminder
        }

        #expect(
            repository.current.reminder
                == ReminderSettings(isEnabled: true, days: [.tuesday, .thursday], hour: 7, minute: 30)
        )
    }

    @Test(arguments: Kind.allCases)
    func concurrentReminderUpdatesAreAtomic(kind: Kind) async throws {
        let repository = try make(kind)

        await withTaskGroup { group in
            for _ in 0..<50 {
                group.addTask {
                    repository.updateReminder { reminder in
                        var reminder = reminder
                        reminder.minute += 1
                        return reminder
                    }
                }
            }
        }
        #expect(repository.current.reminder.minute == 50)
    }

    @Test(arguments: Kind.allCases)
    func observationEmitsCurrentThenChangesWithoutRepeats(kind: Kind) async throws {
        let repository = try make(kind)
        var values = repository.observeSettings().makeAsyncIterator()
        #expect(await values.next() == UserSettings())

        repository.setWeightUnit(.lb)
        #expect(await values.next()?.weightUnit == .lb)

        // Aynı değer (ve sınıra çekilince aynı kalan değer) yayılmaz: sıradaki değer tema değişikliğidir.
        repository.setWeightUnit(.lb)
        repository.setDefaultRestSec(90)
        repository.setWeeklyStreakTargetDays(4)
        repository.updateReminder { $0 }
        repository.setTheme(.light)
        let next = await values.next()
        #expect(next == UserSettings(weightUnit: .lb, theme: .light))
    }

    @Test(arguments: Kind.allCases)
    func newSubscriberGetsTheLatestValue(kind: Kind) async throws {
        let repository = try make(kind)
        repository.setWeeklyStreakTargetDays(2)

        var values = repository.observeSettings().makeAsyncIterator()

        #expect(await values.next()?.weeklyStreakTargetDays == 2)
    }

    // MARK: - UserDefaults

    @Test func settingsSurviveANewInstance() throws {
        let first = UserDefaultsSettingsRepository(defaults: try defaults())
        first.setWeightUnit(.lb)
        first.setTheme(.dark)
        first.setDefaultRestSec(45)
        first.setWeeklyStreakTargetDays(3)
        first.updateReminder { _ in ReminderSettings(isEnabled: true, days: [.saturday], hour: 9, minute: 5) }

        let reopened = UserDefaultsSettingsRepository(defaults: try defaults())

        #expect(reopened.current == first.current)
    }

    @Test func eachFieldUsesItsOwnKey() throws {
        let defaults = try defaults()
        let repository = UserDefaultsSettingsRepository(defaults: defaults)

        repository.setWeightUnit(.lb)
        repository.updateReminder { _ in
            ReminderSettings(isEnabled: true, days: [.friday, .monday], hour: 6, minute: 7)
        }

        #expect(defaults.string(forKey: "settings.weightUnit") == "lb")
        #expect(defaults.string(forKey: "settings.theme") == "system")
        #expect(defaults.integer(forKey: "settings.defaultRestSec") == 90)
        #expect(defaults.integer(forKey: "settings.weeklyStreakTargetDays") == 4)
        #expect(defaults.bool(forKey: "settings.reminder.enabled"))
        #expect(defaults.array(forKey: "settings.reminder.days") as? [Int] == [2, 6])
        #expect(defaults.integer(forKey: "settings.reminder.hour") == 6)
        #expect(defaults.integer(forKey: "settings.reminder.minute") == 7)
    }

    @Test func corruptFieldsFallBackToTheirDefaultsOneByOne() throws {
        let defaults = try defaults()
        // Geçerli alanlar.
        defaults.set("lb", forKey: "settings.weightUnit")
        defaults.set(120, forKey: "settings.defaultRestSec")
        defaults.set(true, forKey: "settings.reminder.enabled")
        defaults.set(30, forKey: "settings.reminder.minute")
        // Bozuk alanlar: bilinmeyen enum ham değeri, yanlış tipler.
        defaults.set("sepia", forKey: "settings.theme")
        defaults.set("five", forKey: "settings.weeklyStreakTargetDays")
        defaults.set(["x": 1], forKey: "settings.reminder.hour")

        let settings = UserDefaultsSettingsRepository(defaults: defaults).current

        #expect(
            settings
                == UserSettings(
                    weightUnit: .lb,
                    theme: .system,
                    defaultRestSec: 120,
                    weeklyStreakTargetDays: 4,
                    reminder: ReminderSettings(isEnabled: true, days: [], hour: 18, minute: 30)
                )
        )
    }

    @Test func wrongTypesForEveryFieldGiveTheDefaults() throws {
        let defaults = try defaults()
        defaults.set(1, forKey: "settings.weightUnit")
        defaults.set(true, forKey: "settings.theme")
        defaults.set("90", forKey: "settings.defaultRestSec")
        defaults.set(4.5, forKey: "settings.weeklyStreakTargetDays")
        defaults.set("yes", forKey: "settings.reminder.enabled")
        defaults.set("monday", forKey: "settings.reminder.days")
        defaults.set(Date(), forKey: "settings.reminder.hour")
        defaults.set([0], forKey: "settings.reminder.minute")

        #expect(UserDefaultsSettingsRepository(defaults: defaults).current == UserSettings())
    }

    @Test func invalidReminderDaysAreSkipped() throws {
        let defaults = try defaults()
        defaults.set([0, 2, 8, "x", 7, -1, 2] as [Any], forKey: "settings.reminder.days")

        let days = UserDefaultsSettingsRepository(defaults: defaults).current.reminder.days

        #expect(days == [.monday, .saturday])
    }

    @Test func storedOutOfRangeValuesAreCoercedOnRead() throws {
        let defaults = try defaults()
        defaults.set(10_000, forKey: "settings.defaultRestSec")
        defaults.set(-3, forKey: "settings.weeklyStreakTargetDays")
        defaults.set(99, forKey: "settings.reminder.hour")
        defaults.set(-10, forKey: "settings.reminder.minute")

        let settings = UserDefaultsSettingsRepository(defaults: defaults).current

        #expect(settings.defaultRestSec == 600)
        #expect(settings.weeklyStreakTargetDays == 1)
        #expect(settings.reminder.hour == 23)
        #expect(settings.reminder.minute == 0)
    }

    @Test func fakeCoercesItsInitialValue() {
        let fake = FakeSettingsRepository(initial: UserSettings(defaultRestSec: 1_000, weeklyStreakTargetDays: 9))

        #expect(fake.current.defaultRestSec == 600)
        #expect(fake.current.weeklyStreakTargetDays == 7)
    }
}
