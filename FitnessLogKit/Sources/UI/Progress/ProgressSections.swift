import Charts
import Domain
import SwiftUI

private let chartHeight: CGFloat = 200

/// Bu haftanın antrenman sayısı, hacmi ve haftalık seri; sığmazsa (büyük yazı) alt alta.
struct ProgressSummary: View {
    let thisWeek: WeekSummary
    let streak: WeeklyStreak

    @Environment(\.locale) private var locale
    @Environment(\.weightUnit) private var weightUnit

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .top, spacing: 16) { tiles }
            VStack(alignment: .leading, spacing: 16) { tiles }
        }
        .padding(.vertical, 8)
    }

    @ViewBuilder
    private var tiles: some View {
        SummaryTile(title: Text("progress.summary.workouts", bundle: .module)) {
            Text(thisWeek.workoutCount, format: .number)
        }
        .accessibilityIdentifier("progress.summary.workouts")
        SummaryTile(title: Text("progress.summary.volume", bundle: .module)) {
            progressWeightText(
                DisplayNumberFormat.volume(weightUnit.fromKg(thisWeek.volumeKg), locale: locale), unit: weightUnit)
        }
        .accessibilityIdentifier("progress.summary.volume")
        SummaryTile(
            title: Text("progress.summary.streak", bundle: .module),
            caption: streak.daysThisWeek >= streak.targetDays
                ? Text("progress.streak.reached \(streak.daysThisWeek)", bundle: .module)
                : Text("progress.streak.days \(streak.daysThisWeek) \(streak.targetDays)", bundle: .module)
        ) {
            Text("progress.streak.weeks \(streak.weeks)", bundle: .module)
        }
        .accessibilityIdentifier("progress.summary.streak")
    }
}

private struct SummaryTile<Value: View>: View {
    let title: Text
    var caption: Text?
    @ViewBuilder let value: Value

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            title
                .font(.subheadline)
                .foregroundStyle(.secondary)
            value
                .font(.title2.bold())
                .monospacedDigit()
            if let caption {
                caption
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

/// Son 12 haftanın hacmi (bar); hepsi 0 ise mesaj.
struct WeeklyVolumeChart: View {
    let weeks: [WeekVolume]

    @Environment(\.locale) private var locale
    @Environment(\.weightUnit) private var weightUnit

    var body: some View {
        if weeks.allSatisfy({ $0.volumeKg == 0 }) {
            SectionMessage(Text("progress.volumeChart.empty", bundle: .module))
        } else {
            Chart(weeks, id: \.weekStart) { week in
                let weekText = week.weekStart.formatted(.dateTime.month(.wide).day().locale(locale))
                BarMark(
                    x: .value(Text("progress.chart.week", bundle: .module), week.weekStart, unit: .weekOfYear),
                    y: .value(
                        Text("progress.chart.volume \(weightUnit.symbol)", bundle: .module),
                        weightUnit.fromKg(week.volumeKg))
                )
                .foregroundStyle(Palette.accent)
                .accessibilityLabel(Text("progress.volumeChart.week \(weekText)", bundle: .module))
                .accessibilityValue(
                    progressWeightText(
                        DisplayNumberFormat.volume(weightUnit.fromKg(week.volumeKg), locale: locale), unit: weightUnit))
            }
            .frame(height: chartHeight)
            .padding(.vertical, 8)
            // Kapsayıcı özet; bar etiketleri alt öğe olarak kalır.
            .accessibilityElement(children: .contain)
            .accessibilityLabel(Text("progress.volumeChart.title", bundle: .module))
            .accessibilityValue(summary)
            .accessibilityIdentifier("progress.weeklyVolumeChart")
        }
    }

    /// "Son 12 hafta, en yüksek 2.250 kg".
    private var summary: Text {
        let highest = DisplayNumberFormat.volume(weightUnit.fromKg(weeks.map(\.volumeKg).max() ?? 0), locale: locale)
        return Text("progress.volumeChart.summary \(weeks.count) \(highest) \(weightUnit.symbol)", bundle: .module)
    }
}

/// Egzersiz seçici, aralık seçici ve seçili egzersizin 1RM çizgisi (gerçek zaman ekseni).
struct OneRepMaxSection: View {
    let overview: ProgressOverviewUi
    let onEvent: (ProgressUiEvent) -> Void

    @Environment(\.locale) private var locale
    @Environment(\.weightUnit) private var weightUnit

    var body: some View {
        Section {
            if let selectedId = overview.selectedExerciseId {
                Picker(
                    selection: Binding(get: { selectedId }, set: { onEvent(.exerciseSelected($0)) })
                ) {
                    ForEach(overview.exercises) { Text(verbatim: $0.displayName).tag($0.id) }
                } label: {
                    Text("progress.exercise", bundle: .module)
                }
                .pickerStyle(.menu)
                .accessibilityIdentifier("progress.exercisePicker")
                rangePicker
                chart
            } else {
                SectionMessage(Text("progress.oneRepMax.noExercises", bundle: .module))
            }
        } header: {
            Text("progress.oneRepMax.title", bundle: .module)
        }
    }

    private var rangePicker: some View {
        Picker(
            selection: Binding(get: { overview.range }, set: { onEvent(.rangeSelected($0)) })
        ) {
            ForEach(ProgressRange.allCases, id: \.self) { range in
                Text(LocalizedStringKey(range.key), bundle: .module)
                    .accessibilityLabel(Text(LocalizedStringKey(range.key + ".description"), bundle: .module))
                    .accessibilityIdentifier(range.key)
                    .tag(range)
            }
        } label: {
            Text("progress.range", bundle: .module)
        }
        .pickerStyle(.segmented)
        .accessibilityIdentifier("progress.rangePicker")
    }

    @ViewBuilder
    private var chart: some View {
        let points = overview.oneRepMaxHistory
        if points.isEmpty {
            SectionMessage(Text("progress.range.empty", bundle: .module))
                .frame(minHeight: chartHeight)
        } else {
            Chart(points, id: \.workoutId) { point in
                LineMark(
                    x: .value(Text("progress.chart.date", bundle: .module), point.date),
                    y: .value(
                        Text("progress.chart.oneRepMax \(weightUnit.symbol)", bundle: .module),
                        weightUnit.fromKg(point.oneRepMaxKg))
                )
                .foregroundStyle(Palette.accent)
                // Noktalar zaten okunur; çizgi VoiceOver'da tekrar etmesin.
                .accessibilityHidden(true)
                PointMark(
                    x: .value(Text("progress.chart.date", bundle: .module), point.date),
                    y: .value(
                        Text("progress.chart.oneRepMax \(weightUnit.symbol)", bundle: .module),
                        weightUnit.fromKg(point.oneRepMaxKg))
                )
                .foregroundStyle(Palette.accent)
                .accessibilityLabel(Text(point.date.formatted(.dateTime.day().month(.wide).year().locale(locale))))
                .accessibilityValue(
                    progressWeightText(
                        DisplayNumberFormat.estimate(weightUnit.fromKg(point.oneRepMaxKg), locale: locale),
                        unit: weightUnit))
            }
            .chartXScale(domain: overview.oneRepMaxDomain)
            .chartYScale(domain: .automatic(includesZero: false))
            .frame(height: chartHeight)
            .padding(.vertical, 8)
            // Kapsayıcı özet; nokta etiketleri alt öğe olarak kalır.
            .accessibilityElement(children: .contain)
            .accessibilityLabel(Text("progress.oneRepMax.title", bundle: .module))
            .accessibilityValue(chartSummary(latest: points[points.count - 1]))
            .accessibilityIdentifier("progress.oneRepMaxChart")
            if points.count == 1 {
                SectionMessage(Text("progress.oneRepMax.singlePoint", bundle: .module))
            }
        }
    }

    /// "Bench Press, Son 3 ay, son değer 105 kg".
    private func chartSummary(latest: OneRepMaxPoint) -> Text {
        let name = overview.exercises.first { $0.id == overview.selectedExerciseId }?.displayName ?? ""
        let range = Text(LocalizedStringKey(overview.range.key + ".description"), bundle: .module)
        let value = DisplayNumberFormat.estimate(weightUnit.fromKg(latest.oneRepMaxKg), locale: locale)
        return Text(
            "progress.oneRepMaxChart.summary \(name) \(range) \(value) \(weightUnit.symbol)", bundle: .module)
    }
}

extension ProgressRange {
    /// String Catalog anahtarı ve erişilebilirlik tanımlayıcısı: "progress.range.month" vb.
    fileprivate var key: String { "progress.range.\(self)" }
}

/// Seçili egzersizin bir rekoru: tür, değer ve kırıldığı gün.
struct RecordRow: View {
    let type: RecordType
    let record: RecordValue

    @Environment(\.locale) private var locale
    @Environment(\.weightUnit) private var weightUnit

    var body: some View {
        LabeledContent {
            VStack(alignment: .trailing, spacing: 2) {
                progressWeightText(
                    DisplayNumberFormat.recordValue(weightUnit.fromKg(record.valueKg), type: type, locale: locale),
                    unit: weightUnit
                )
                .font(.body.weight(.semibold))
                .monospacedDigit()
                .foregroundStyle(.primary)
                Text(record.achievedAt, format: .dateTime.day().month(.abbreviated).year())
                    .font(.caption)
            }
        } label: {
            type.title
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("progress.recordRow")
    }
}

/// Bölüm içinde ortalanmış ikincil bilgi metni (boş grafik vb.).
private struct SectionMessage: View {
    let text: Text

    init(_ text: Text) {
        self.text = text
    }

    var body: some View {
        text
            .font(.subheadline)
            .foregroundStyle(.secondary)
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 8)
    }
}
