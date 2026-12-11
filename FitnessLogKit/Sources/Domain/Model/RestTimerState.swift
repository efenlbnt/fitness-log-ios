import Foundation

/// Çalışan (veya yeni bitmiş) bir dinlenme sayacı. İçinde hiçbir şey saymaz: kalan süre `endsAt` ve şu anki
/// zamandan (`AppClock`) hesaplanır, böylece uygulamanın askıya alınması sayacı bozmaz.
///
/// Geçişler saftır: başlat `started(durationSec:now:)`, ±15 sn `adjusted(bySec:now:)`, atla = durumu `nil` yap.
public struct RestTimerState: Sendable, Hashable {
    /// Varsayılan dinlenme ayarının varsayılanı, saniye (`UserSettings.defaultRestSec`).
    public static let defaultRestSec = 90
    /// Sayaçtaki +/- düğmelerinin adımı, saniye.
    public static let adjustStepSec = 15

    /// Dinlenmenin bittiği an.
    public var endsAt: Date
    /// Ayarlamalar dahil dinlenmenin uzunluğu, saniye; ilerleme göstergesi içindir.
    public var totalSec: Int

    public init(endsAt: Date, totalSec: Int) {
        self.endsAt = endsAt
        self.totalSec = totalSec
    }

    /// `workoutExercise`'ın bir seti tamamlanınca başlayacak dinlenme, saniye: egzersizin `restSec`'i, yoksa
    /// `defaultRestSec` (ayardaki varsayılan dinlenme). `0` dinlenme yok demektir (yeni sayaç başlamaz, çalışan
    /// sayaç durdurulur).
    public static func restSec(for workoutExercise: WorkoutExercise, defaultRestSec: Int) -> Int {
        workoutExercise.restSec ?? defaultRestSec
    }

    /// `now`'dan başlayan `durationSec` (> 0) saniyelik yeni sayaç; varsa öncekinin yerini alır.
    public static func started(durationSec: Int, now: Date) -> RestTimerState {
        RestTimerState(endsAt: now.addingTimeInterval(TimeInterval(durationSec)), totalSec: durationSec)
    }

    /// Bitişi `deltaSec` kadar kaydırılmış sayaç (kısaltmak için negatif); bitiş hiçbir zaman `now`'dan önceye,
    /// `totalSec` 0'ın altına inmez. Sayaç zaten bitmişse değişmeden döner.
    public func adjusted(bySec deltaSec: Int, now: Date) -> RestTimerState {
        guard !isFinished(now: now) else { return self }
        return RestTimerState(
            endsAt: max(endsAt.addingTimeInterval(TimeInterval(deltaSec)), now),
            totalSec: max(totalSec + deltaSec, 0)
        )
    }

    /// Kalan tam saniye, yukarı yuvarlanır (sonuna kadar "1" görünür); bittiyse 0.
    public func remainingSec(now: Date) -> Int {
        let remainingMillis = max(Int64((endsAt.timeIntervalSince(now) * 1_000).rounded(.down)), 0)
        return Int((remainingMillis + 999) / 1_000)
    }

    public func isFinished(now: Date) -> Bool {
        now >= endsAt
    }
}
