import SwiftUI

/// Aylık takvim: önceki/sonraki ay düğmeleriyle ay başlığı, gün adları (haftanın ilk günü locale'den) ve günler.
/// Antrenman olan günler noktayla işaretli, bugün çerçeveli, seçili gün dolu.
struct MonthCalendarView: View {
    let state: HistoryUiState
    let onEvent: (HistoryUiEvent) -> Void

    var body: some View {
        VStack(spacing: 8) {
            header
            HStack(spacing: 0) {
                ForEach(Array(state.weekdaySymbols.enumerated()), id: \.offset) { _, symbol in
                    Text(verbatim: symbol)
                        .font(.caption.weight(.medium))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.5)
                        .frame(maxWidth: .infinity)
                }
            }
            // Her gün kendi tam tarihini okur; gün adları VoiceOver'da tekrar edilmez.
            .accessibilityHidden(true)
            VStack(spacing: 4) {
                ForEach(Array(state.weeks.enumerated()), id: \.offset) { _, week in
                    HStack(spacing: 0) {
                        ForEach(Array(week.enumerated()), id: \.offset) { _, day in
                            if let day {
                                DayCell(day: day) { onEvent(.dayTapped(day.date)) }
                            } else {
                                Color.clear.frame(maxWidth: .infinity, minHeight: 44)
                            }
                        }
                    }
                }
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("historyCalendar")
    }

    private var header: some View {
        HStack(spacing: 8) {
            Button {
                onEvent(.previousMonthTapped)
            } label: {
                Image(systemName: "chevron.left")
                    .frame(minWidth: 44, minHeight: 44)
                    .contentShape(.rect)
            }
            .accessibilityLabel(Text("history.previousMonth", bundle: .module))
            .accessibilityIdentifier("historyCalendar.previousMonth")
            Text(state.month.start, format: .dateTime.month(.wide).year())
                .font(.headline)
                .frame(maxWidth: .infinity)
                .accessibilityAddTraits(.isHeader)
            Button {
                onEvent(.nextMonthTapped)
            } label: {
                Image(systemName: "chevron.right")
                    .frame(minWidth: 44, minHeight: 44)
                    .contentShape(.rect)
            }
            .disabled(!state.canGoToNextMonth)
            .accessibilityLabel(Text("history.nextMonth", bundle: .module))
            .accessibilityIdentifier("historyCalendar.nextMonth")
        }
        .buttonStyle(.borderless)
        .tint(Palette.accent)
    }
}

/// Takvimin bir günü; 44 pt dokunma alanı.
private struct DayCell: View {
    let day: CalendarDayUi
    let action: () -> Void

    @ScaledMetric(relativeTo: .body) private var circleSize: CGFloat = 36
    @Environment(\.locale) private var locale

    var body: some View {
        Button(action: action) {
            ZStack {
                Circle()
                    .fill(day.isSelected ? AnyShapeStyle(Palette.accent) : AnyShapeStyle(.clear))
                if day.isToday && !day.isSelected {
                    Circle().strokeBorder(Palette.accent, lineWidth: 1)
                }
                Text(verbatim: "\(day.day)")
                    .font(.callout.weight(day.isToday || day.isSelected ? .bold : .regular))
                    .monospacedDigit()
                    // Erişilebilirlik yazı boyutlarında iki basamaklı gün "…" oluyordu.
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                    .foregroundStyle(foreground)
                if day.hasWorkout {
                    Circle()
                        .fill(day.isSelected ? AnyShapeStyle(Palette.onAccent) : AnyShapeStyle(Palette.accent))
                        .frame(width: 5, height: 5)
                        .frame(maxHeight: .infinity, alignment: .bottom)
                        .padding(.bottom, 4)
                }
            }
            // Büyük yazı boyutunda daire sütun genişliğini aşmasın (komşu günlerle çakışmasın).
            .aspectRatio(1, contentMode: .fit)
            .frame(maxWidth: circleSize, maxHeight: circleSize)
            .frame(maxWidth: .infinity, minHeight: 44)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(accessibilityLabel)
        .accessibilityAddTraits(day.isSelected ? .isSelected : [])
        .accessibilityIdentifier("historyCalendar.day.\(day.day)")
    }

    private var foreground: AnyShapeStyle {
        // Beyaz, koyu moddaki açık vurgu zemininde okunmuyordu (1.71:1).
        if day.isSelected { return AnyShapeStyle(Palette.onAccent) }
        if day.isToday { return AnyShapeStyle(Palette.accent) }
        return AnyShapeStyle(.primary)
    }

    private var accessibilityLabel: Text {
        var parts = [day.date.formatted(.dateTime.weekday(.wide).day().month(.wide).locale(locale))]
        if day.isToday { parts.append(localized("history.day.today")) }
        if day.hasWorkout { parts.append(localized("history.day.hasWorkout")) }
        return Text(verbatim: parts.joined(separator: ", "))
    }
}

#if DEBUG
    #Preview("Calendar · Light") {
        @Previewable @State var viewModel = HistoryViewModel(
            repository: PreviewWorkoutRepository.sample, clock: .system)
        MonthCalendarView(state: viewModel.uiState, onEvent: viewModel.onEvent)
            .padding()
            .task { await viewModel.observeWorkouts() }
    }

    #Preview("Calendar · Dark") {
        @Previewable @State var viewModel = HistoryViewModel(
            repository: PreviewWorkoutRepository.sample, clock: .system)
        MonthCalendarView(state: viewModel.uiState, onEvent: viewModel.onEvent)
            .padding()
            .task { await viewModel.observeWorkouts() }
            .preferredColorScheme(.dark)
    }
#endif
