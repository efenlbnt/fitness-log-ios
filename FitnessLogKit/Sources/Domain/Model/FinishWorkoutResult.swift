import Foundation

/// Bir antrenmanı bitirme denemesinin sonucu.
public enum FinishWorkoutResult: Sendable, Hashable {
    /// Tamamlanmamış setler ve setsiz kalan egzersizler silindi, antrenman bitirildi.
    case finished
    /// Hiçbir şey değişmedi: antrenmanda tamamlanmış set yok. UI iptal etmeyi önerebilir.
    case noCompletedSets
    /// Hiçbir şey değişmedi: antrenman yok (artık), ör. bitirme beklerken iptal edildi. UI mesaj ve "rutin olarak
    /// kaydet" seçeneği göstermez.
    case notFound
}
