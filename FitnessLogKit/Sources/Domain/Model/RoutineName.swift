import Foundation

/// Geçersiz rutin adı.
public enum RoutineNameError: Error, Equatable {
    /// Kırpıldıktan sonra boş.
    case empty
    /// Kırpıldıktan sonra `RoutineLimits.nameMaxLength` karakterden uzun.
    case tooLong
}

/// Rutin adı kuralı (spec §6): kırpılmış, boş değil, ≤ 50 karakter; aynı ad serbest.
public enum RoutineName {
    /// Kırpılmış adı döndürür; boşsa .empty, > nameMaxLength ise .tooLong fırlatır.
    ///
    /// Kırpma boşluk ve satır sonlarını kapsar; uzunluk `String.count` (görünen karakter) ile ölçülür.
    public static func validated(_ raw: String) throws(RoutineNameError) -> String {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty { throw .empty }
        if trimmed.count > RoutineLimits.nameMaxLength { throw .tooLong }
        return trimmed
    }
}
