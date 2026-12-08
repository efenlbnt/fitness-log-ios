import Foundation

/// Bir egzersizi kütüphaneden kaldırmanın sonucu.
public enum ExerciseRemoval: Sendable {
    /// Egzersiz hiçbir yerde kullanılmıyordu; kalıcı olarak silindi.
    case deleted
    /// Egzersiz bir antrenmanda veya rutinde kullanılıyor; kütüphaneden gizlendi, geçmiş için saklandı.
    case archived
}
