extension UserSettings {
    /// Aralık dışı alanları sınıra çekilmiş kopya (spec §10): varsayılan dinlenme `defaultRestSecRange`, seri hedefi
    /// `WeeklyProgress.streakTargetDaysRange`, hatırlatıcı `ReminderSettings.coerced()`. Depolar hem yazarken hem
    /// okurken uygular; fake ile gerçek depo aynı kuralı buradan alır.
    public func coerced() -> UserSettings {
        var settings = self
        settings.defaultRestSec = defaultRestSec.clamped(to: Self.defaultRestSecRange)
        settings.weeklyStreakTargetDays = weeklyStreakTargetDays.clamped(to: WeeklyProgress.streakTargetDaysRange)
        settings.reminder = reminder.coerced()
        return settings
    }
}

extension ReminderSettings {
    public static let hourRange = 0...23
    public static let minuteRange = 0...59

    /// Saati `hourRange`'e, dakikayı `minuteRange`'e çekilmiş kopya.
    public func coerced() -> ReminderSettings {
        var reminder = self
        reminder.hour = hour.clamped(to: Self.hourRange)
        reminder.minute = minute.clamped(to: Self.minuteRange)
        return reminder
    }
}

extension Int {
    fileprivate func clamped(to range: ClosedRange<Int>) -> Int {
        Swift.min(Swift.max(self, range.lowerBound), range.upperBound)
    }
}
