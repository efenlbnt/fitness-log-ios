import Domain
import SwiftUI

/// Antrenman hatırlatıcısı (spec §10): anahtar; açıkken gün seçimi (hafta başlangıcı ve gün adları locale'den) ve
/// saat.
struct ReminderSection: View {
    let reminder: ReminderSettings
    let onEvent: (SettingsUiEvent) -> Void

    @Environment(\.calendar) private var calendar
    @Environment(\.locale) private var locale

    var body: some View {
        SettingsSection(title: "settings.reminder.section", accessibilityIdentifier: "settings.reminder.section") {
            SettingsToggleRow(
                title: "settings.reminder.title",
                description: "settings.reminder.description",
                isOn: reminder.isEnabled,
                accessibilityIdentifier: "settings.reminder.toggle"
            ) { onEvent(.reminderToggled($0)) }
            if reminder.isEnabled {
                days
                DatePicker(selection: time, displayedComponents: .hourAndMinute) {
                    Text("settings.reminder.time", bundle: .module)
                }
                .frame(minHeight: 44)
                .accessibilityIdentifier("settings.reminder.time")
            }
        }
    }

    private var days: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("settings.reminder.days", bundle: .module)
            // Yedi gün tek satırda, eşit genişlikte: her gün satırın yedide biri (iPhone'larda ≥ 44 pt).
            HStack(spacing: 0) {
                ForEach(weekdays, id: \.self) { day in
                    Toggle(
                        isOn: Binding(
                            get: { reminder.days.contains(day) },
                            set: { _ in onEvent(.reminderDayToggled(day)) }
                        )
                    ) {
                        Text(verbatim: symbol(day, in: localizedCalendar.veryShortStandaloneWeekdaySymbols))
                    }
                    .toggleStyle(DayToggleStyle())
                    // Tek harf ("P") ekran okuyucuda belirsiz: tam ad.
                    .accessibilityLabel(Text(verbatim: symbol(day, in: localizedCalendar.standaloneWeekdaySymbols)))
                    .accessibilityIdentifier("settings.reminder.day.\(day.rawValue)")
                }
            }
            if reminder.days.isEmpty {
                Text("settings.reminder.noDays", bundle: .module)
                    .font(.footnote)
                    .foregroundStyle(.red)
                    .accessibilityIdentifier("settings.reminder.noDays")
            }
        }
        .padding(.vertical, 4)
    }

    /// Ortamdaki takvim, gün adları ekranın dilinde olsun diye `locale` ile.
    private var localizedCalendar: Calendar {
        var calendar = calendar
        calendar.locale = locale
        return calendar
    }

    /// Haftanın günleri locale'in ilk gününden başlayarak (tr: pazartesi, en_US: pazar).
    private var weekdays: [Weekday] {
        (0..<7).compactMap { Weekday(rawValue: (calendar.firstWeekday - 1 + $0) % 7 + 1) }
    }

    private func symbol(_ day: Weekday, in symbols: [String]) -> String {
        symbols.indices.contains(day.rawValue - 1) ? symbols[day.rawValue - 1] : ""
    }

    /// `DatePicker` için saklanan saat ve dakika sabit bir günde (yaz saati geçişi olmayan 1 Ocak 2001); yalnız saat ve
    /// dakika geri okunur.
    private var time: Binding<Date> {
        let referenceDay = calendar.startOfDay(for: Date(timeIntervalSinceReferenceDate: 0))
        return Binding(
            get: {
                calendar.date(bySettingHour: reminder.hour, minute: reminder.minute, second: 0, of: referenceDay)
                    ?? referenceDay
            },
            set: { date in
                let components = calendar.dateComponents([.hour, .minute], from: date)
                onEvent(.reminderTimeChanged(hour: components.hour ?? 0, minute: components.minute ?? 0))
            }
        )
    }
}

/// Gün düğmesi: hücrenin tamamı (en az 44 pt yüksek) dokunma alanı; seçiliyken vurgu renkli daire. Harf büyük Dynamic
/// Type'ta hücreye sığacak kadar küçülür.
private struct DayToggleStyle: ToggleStyle {
    func makeBody(configuration: Configuration) -> some View {
        Button {
            configuration.isOn.toggle()
        } label: {
            configuration.label
                .font(.subheadline.weight(.semibold))
                .lineLimit(1)
                .minimumScaleFactor(0.5)
                .foregroundStyle(configuration.isOn ? AnyShapeStyle(Palette.onAccent) : AnyShapeStyle(.primary))
                .frame(width: 36, height: 36)
                .background(
                    configuration.isOn ? AnyShapeStyle(Palette.accent) : AnyShapeStyle(.fill.tertiary), in: .circle
                )
                .frame(maxWidth: .infinity, minHeight: 44)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(configuration.isOn ? [.isToggle, .isSelected] : .isToggle)
    }
}
