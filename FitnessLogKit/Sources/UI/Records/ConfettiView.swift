import SwiftUI

/// Alanın üstünden altına bir kez, `duration` içinde düşen konfeti (özel çizim; dış paket yok). Dekoratif:
/// VoiceOver'dan gizlidir ve dokunmaları geçirir. Hareketi Azalt açıkken çağıran hiç göstermez.
struct ConfettiView: View {
    private static let duration: TimeInterval = 2.5
    private static let particleCount = 48
    private static let colors: [Color] = [Palette.accent, .yellow, .pink, .teal]

    @State private var start = Date.now
    @State private var particles = (0..<particleCount).map { _ in ConfettiParticle.random() }
    @State private var isFinished = false

    var body: some View {
        Group {
            if !isFinished {
                TimelineView(.animation) { timeline in
                    Canvas { context, size in
                        let time = timeline.date.timeIntervalSince(start) / Self.duration
                        for particle in particles {
                            particle.draw(in: context, size: size, time: time, colors: Self.colors)
                        }
                    }
                }
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .task {
            try? await Task.sleep(for: .seconds(Self.duration))
            isFinished = true
        }
    }
}

/// Bir konfeti parçası; konumlar alanın, zamanlar tüm animasyonun kesri.
private struct ConfettiParticle {
    /// Düşüşün en geç başlangıcı; `maxDelay` + en uzun düşüş en fazla 1.
    private static let maxDelay = 0.35
    private static let minFall = 0.5
    private static let fallRange = 0.15
    private static let maxSway: CGFloat = 16
    private static let maxSpins = 3.0
    private static let particleSize = CGSize(width: 8, height: 5)

    let startX: Double
    let delay: Double
    let fall: Double
    let swayPhase: Double
    let spins: Double
    let colorIndex: Int

    static func random() -> Self {
        ConfettiParticle(
            startX: .random(in: 0...1),
            delay: .random(in: 0...maxDelay),
            fall: minFall + .random(in: 0...fallRange),
            swayPhase: .random(in: 0...(2 * .pi)),
            spins: .random(in: -maxSpins...maxSpins),
            colorIndex: .random(in: 0..<Int.max)
        )
    }

    func draw(in context: GraphicsContext, size: CGSize, time: Double, colors: [Color]) {
        let fallen = (time - delay) / fall
        guard fallen > 0, fallen < 1 else { return }
        let piece = Self.particleSize
        let sway = sin(fallen * 3 * .pi + swayPhase) * Self.maxSway
        let center = CGPoint(
            x: startX * size.width + sway,
            y: -piece.width + fallen * (size.height + 2 * piece.width)
        )
        var pieceContext = context
        pieceContext.translateBy(x: center.x, y: center.y)
        pieceContext.rotate(by: .degrees(spins * fallen * 360))
        pieceContext.fill(
            Path(CGRect(x: -piece.width / 2, y: -piece.height / 2, width: piece.width, height: piece.height)),
            with: .color(colors[colorIndex % colors.count])
        )
    }
}
