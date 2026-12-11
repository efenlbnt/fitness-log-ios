import Foundation

/// Antrenman hatırlatıcısının yerel bildirimlerini planlar (spec §10). Hatırlatıcılar ayrı bir bildirim
/// kategorisindedir; dinlenme bildirimine (`RestNotificationScheduler`) dokunulmaz. Hatalar sessizce yutulur.
public protocol ReminderScheduler: Sendable {
    func authorizationStatus() async -> NotificationAuthorizationStatus

    /// İzin henüz sorulmadıysa kullanıcıya sorar; izin varsa (yeni verildiyse de) `true` döner. Reddedilmişse sormaz
    /// (sistem diyaloğu bir kez gösterilir) ve `false` döner. Hatırlatıcı açılırken çağrılır.
    func requestAuthorization() async -> Bool

    /// Bekleyen bütün hatırlatıcıları kaldırıp `dates`'in her anı için tekil (tekrarsız) bir hatırlatıcı planlar;
    /// boş `dates` yalnızca kaldırır.
    func replaceReminders(at dates: [Date]) async
}
