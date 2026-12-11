import Domain
import SwiftUI

extension View {
    /// Dinlenme sayacı çalışırken içeriğin üstünde (navigation bar'ın hemen altında) banner gösterir; sayaç yokken
    /// hiçbir şey göstermez. Her sekmenin `NavigationStack` kök ekranına uygulanır: `TabView`'a uygulanınca
    /// sekmelerin navigation bar'ı aşağı itilmiyor, banner başlığı ve toolbar düğmelerini (ör. "Bitir") örtüyordu.
    ///
    /// Banner ekranda geri sayımın sıfıra geldiğini görürse bir kez titreşir ve sayacı kapatır; uygulama ön
    /// plana döndüğünde sayaç zaten bitmişse (bildirim bitişi haber vermiştir) sessizce kapatır (spec §5).
    public func restTimerBanner(_ timer: RestTimer) -> some View {
        modifier(RestTimerBannerModifier(timer: timer))
    }
}

private struct RestTimerBannerModifier: ViewModifier {
    let timer: RestTimer

    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// Her artışta bir kez "bitti" titreşimi.
    @State private var finishedCount = 0

    func body(content: Content) -> some View {
        content
            .safeAreaInset(edge: .top, spacing: 0) {
                if let state = timer.state {
                    banner(for: state)
                        .transition(reduceMotion ? .opacity : .move(edge: .top).combined(with: .opacity))
                }
            }
            .animation(reduceMotion ? nil : .default, value: timer.state == nil)
            .sensoryFeedback(.success, trigger: finishedCount)
            .task(id: FinishWatch(state: timer.state, isVisible: scenePhase != .background)) {
                await watchForFinish()
            }
    }

    private func banner(for state: RestTimerState) -> some View {
        // Saniye sınırları `endsAt`'e hizalı: ±15 sn tam saniye kaydırdığı için başlangıç anı sabit kalır.
        let anchor = state.endsAt.addingTimeInterval(-TimeInterval(state.totalSec))
        return TimelineView(.periodic(from: anchor, by: 1)) { _ in
            RestTimerBannerView(
                remainingSec: state.remainingSec(now: timer.clock.now()),
                totalSec: state.totalSec,
                onShorten: { timer.adjust(bySec: -RestTimerState.adjustStepSec) },
                onExtend: { timer.adjust(bySec: RestTimerState.adjustStepSec) },
                onSkip: { timer.skip() }
            )
        }
    }

    /// Android `RestTimerHost` ile aynı kural: sayaç bu izleme sırasında çalışırken görüldüyse bitişte titreşim,
    /// izleme başladığında zaten bitmişse sessizce kapat. Uygulama arka plandayken izleme yapılmaz.
    private func watchForFinish() async {
        guard let state = timer.state, scenePhase != .background else { return }
        var hasShownCountdown = false
        while !Task.isCancelled {
            let now = timer.clock.now()
            if state.isFinished(now: now) {
                if hasShownCountdown {
                    finishedCount += 1
                    AccessibilityNotification.Announcement(localized("rest.announcement.finished")).post()
                }
                timer.skip()
                return
            }
            hasShownCountdown = true
            try? await Task.sleep(for: .seconds(state.endsAt.timeIntervalSince(now)))
        }
    }
}

/// İzleme görevinin kimliği: sayaç değişince veya uygulama arka plana geçip dönünce izleme baştan başlar.
private struct FinishWatch: Equatable {
    let state: RestTimerState?
    let isVisible: Bool
}

/// Banner'ın stateless içeriği: kalan süre, ilerleme çubuğu, −15 / +15 / Atla.
struct RestTimerBannerView: View {
    let remainingSec: Int
    let totalSec: Int
    let onShorten: () -> Void
    let onExtend: () -> Void
    let onSkip: () -> Void

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var step: Int { RestTimerState.adjustStepSec }
    private var remaining: Duration { .seconds(remainingSec) }
    private var progress: Double {
        totalSec > 0 ? min(max(Double(remainingSec) / Double(totalSec), 0), 1) : 0
    }

    var body: some View {
        // Büyük yazı boyutlarında düğmeler süre metninin altına iner.
        let layout =
            dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8))
            : AnyLayout(HStackLayout(spacing: 8))
        VStack(spacing: 0) {
            layout {
                VStack(alignment: .leading, spacing: 0) {
                    Text("rest.label", bundle: .module)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.secondary)
                    Text(remaining, format: .time(pattern: .minuteSecond))
                        .font(.title.weight(.semibold))
                        .monospacedDigit()
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text("rest.label", bundle: .module))
                .accessibilityValue(Text(remaining, format: .units(allowed: [.minutes, .seconds], width: .wide)))

                HStack(spacing: 8) {
                    bannerButton(
                        Text("rest.shorten \(step)", bundle: .module),
                        accessibilityLabel: Text("rest.shorten.a11y \(step)", bundle: .module),
                        action: onShorten
                    )
                    bannerButton(
                        Text("rest.extend \(step)", bundle: .module),
                        accessibilityLabel: Text("rest.extend.a11y \(step)", bundle: .module),
                        action: onExtend
                    )
                    bannerButton(
                        Text("rest.skip", bundle: .module),
                        accessibilityLabel: Text("rest.skip.a11y", bundle: .module),
                        action: onSkip
                    )
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            // Geniş ekranda içerikle aynı okunabilir genişlik (spec §11); zemin ve çubuk tam genişlik.
            .frame(maxWidth: 720)

            ProgressView(value: progress)
                .tint(Palette.accent)
                .animation(reduceMotion ? nil : .linear(duration: 1), value: progress)
                // Kalan süre zaten okunuyor; her saniyelik değişimi ayrıca seslendirme.
                .accessibilityHidden(true)
        }
        .background(.bar)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text("rest.pane", bundle: .module))
    }

    private func bannerButton(_ title: Text, accessibilityLabel: Text, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            title
                .monospacedDigit()
                // Erişilebilirlik yazı boyutlarında "−15 s" / "Atla" harf harf bölünüyordu.
                .lineLimit(1)
                .minimumScaleFactor(0.5)
                .frame(minWidth: 44, minHeight: 44)
        }
        .buttonStyle(.bordered)
        .buttonBorderShape(.capsule)
        .tint(Palette.accent)
        .accessibilityLabel(accessibilityLabel)
    }
}

#if DEBUG
    /// Önizlemede ileri sarılabilen saat.
    private final class PreviewNow: @unchecked Sendable {
        var date = Date(timeIntervalSinceReferenceDate: 0)
    }

    /// Örnek sekme görünümü üstünde `totalSec` saniyelik sayaç, `remainingSec` saniyesi kalmış halde.
    @MainActor
    private func previewTabs(remainingSec: Int, totalSec: Int) -> some View {
        let now = PreviewNow()
        let timer = RestTimer(clock: AppClock { now.date }, scheduler: PreviewRestNotificationScheduler())
        timer.start(durationSec: totalSec)
        now.date.addTimeInterval(TimeInterval(totalSec - remainingSec))
        return TabView {
            ForEach(AppTab.allCases, id: \.self) { tab in
                Tab {
                    NavigationStack {
                        List(1..<20) { Text(verbatim: "\($0)") }
                            .navigationTitle(tab.title)
                    }
                } label: {
                    Label {
                        tab.title
                    } icon: {
                        Image(systemName: tab.systemImage)
                    }
                }
            }
        }
        .tint(Palette.accent)
        .restTimerBanner(timer)
    }

    #Preview("Çalışan · Light") {
        previewTabs(remainingSec: 83, totalSec: 90)
    }

    #Preview("Çalışan · Dark") {
        previewTabs(remainingSec: 83, totalSec: 90)
            .preferredColorScheme(.dark)
    }

    #Preview("Az kaldı · Light") {
        previewTabs(remainingSec: 4, totalSec: 105)
    }

    #Preview("Az kaldı · Dark") {
        previewTabs(remainingSec: 4, totalSec: 105)
            .preferredColorScheme(.dark)
    }

    // Android'deki gibi bitmiş sayaç banner'ı kapatır: yalnız sekmeler görünür.
    #Preview("Bitmiş · Light") {
        previewTabs(remainingSec: 0, totalSec: 90)
    }

    #Preview("Bitmiş · Dark") {
        previewTabs(remainingSec: 0, totalSec: 90)
            .preferredColorScheme(.dark)
    }
#endif
