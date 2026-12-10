import Domain
import Foundation
import Observation

/// Geçmiş sekmesinin ViewModel'i: aylık takvim, o ayın bitmiş antrenmanları ve "geri al"lı silme (spec §7).
///
/// Silmeyi detay ekranı ister ama burada yapılır, çünkü "Geri al" toast'u burada gösterilir: antrenman hemen silinir
/// ve kopyası, mesajı kapanana (`.messageDismissed`), ekran görünmez olana (`.screenHidden`) veya geri alınana kadar
/// tutulur. Yalnızca son silme geri alınabilir.
@MainActor
@Observable
final class HistoryViewModel {
    private var month: DateInterval
    private var selectedDay: Date?
    /// Yüklendiği ayla birlikte: ay değişince önceki ayın listesi gösterilmez.
    private var loaded: (month: DateInterval, workouts: [Workout])?
    /// Okuması hiç değer gelmeden başarısız olan ay.
    private var failedMonth: DateInterval?
    private var message: HistoryMessage?
    /// Her `.screenHidden`'da artar: ekran gizlendikten sonra biten silme mesaj göstermez, kopya tutmaz.
    @ObservationIgnored private var hiddenCount = 0
    /// Son silinen antrenmanın kopyası ve "Geri al"ının ait olduğu mesajın id'si.
    @ObservationIgnored private var deleted: (messageId: Int, workout: Workout)?
    @ObservationIgnored private var nextMessageId = 0

    /// Son başlatılan yazma (silme, geri alma); testler bekleyebilsin diye okunabilir.
    @ObservationIgnored private(set) var lastWrite: Task<Void, Never>?

    private let repository: any WorkoutRepository
    private let clock: AppClock
    private let calendar: Calendar

    /// - Parameter calendar: Ay ve gün sınırlarının saat dilimi, haftanın ilk günü ve gün adları bundan okunur.
    init(repository: any WorkoutRepository, clock: AppClock, calendar: Calendar = .current) {
        self.repository = repository
        self.clock = clock
        self.calendar = calendar
        month = MonthInterval.containing(clock.now(), calendar: calendar)
    }

    var uiState: HistoryUiState {
        let today = calendar.startOfDay(for: clock.now())
        let workouts = loaded.flatMap { $0.month == month ? $0.workouts : nil }
        let workoutDays = Set((workouts ?? []).map { calendar.startOfDay(for: $0.startedAt) })
        return HistoryUiState(
            month: month,
            weekdaySymbols: weekdaySymbols,
            weeks: weeks(today: today, workoutDays: workoutDays),
            canGoToNextMonth: month.end <= clock.now(),
            selectedDay: selectedDay,
            workouts: workouts?
                .filter { selectedDay == nil || calendar.startOfDay(for: $0.startedAt) == selectedDay }
                .map(Self.row),
            message: message,
            loadFailed: workouts == nil && failedMonth == month
        )
    }

    func onEvent(_ event: HistoryUiEvent) {
        switch event {
        case .previousMonthTapped, .nextMonthTapped:
            onMonthEvent(event)
        case .dayTapped(let date):
            let day = calendar.startOfDay(for: date)
            selectedDay = selectedDay == day ? nil : day
        case .dayFilterCleared:
            selectedDay = nil
        case .deleteRequested(let workoutId):
            delete(workoutId)
        case .undoTapped(let messageId):
            undoDelete(messageId: messageId)
        case .messageDismissed(let id):
            if message?.id == id { dropMessage() }
        case .screenHidden:
            hiddenCount += 1
            dropMessage()
        }
    }

    private func onMonthEvent(_ event: HistoryUiEvent) {
        switch event {
        case .previousMonthTapped:
            guard let start = calendar.date(byAdding: .month, value: -1, to: month.start) else { return }
            changeMonth(containing: start)
        case .nextMonthTapped:
            if month.end <= clock.now() { changeMonth(containing: month.end) }
        default: break
        }
    }

    /// Gösterilen ayın antrenmanlarını izler; çağıran görev iptal edilince döner. Görünüm ay değişince yeniden çağırır
    /// (`.task(id: month)`).
    func observeWorkouts() async {
        let month = month
        do {
            for try await workouts in repository.observeFinishedWorkouts(in: month) {
                // İptal edilmiş eski ay görevi yeni ayın verisini ezmesin.
                guard !Task.isCancelled, self.month == month else { return }
                loaded = (month, workouts)
            }
        } catch {
            guard !Task.isCancelled, self.month == month else { return }
            // Okuma hatası: liste son gelen değerde kalır; hiç gelmediyse hata gösterilir.
            if loaded?.month != month { failedMonth = month }
        }
    }

    private func changeMonth(containing date: Date) {
        month = MonthInterval.containing(date, calendar: calendar)
        selectedDay = nil
    }

    /// Mesaj kalkınca geri alma kopyası da bırakılır: silme kalıcı olur.
    private func dropMessage() {
        message = nil
        deleted = nil
    }

    /// Yeni mesaj öncekinin yerini alır; önceki silme artık geri alınamaz.
    @discardableResult
    private func showMessage(_ kind: HistoryMessage.Kind) -> Int {
        let id = nextMessageId
        nextMessageId += 1
        deleted = nil
        message = HistoryMessage(kind: kind, id: id)
        return id
    }

    private func delete(_ workoutId: Int64) {
        let hiddenCountAtRequest = hiddenCount
        lastWrite = Task { [repository] in
            do {
                var workout: Workout?
                for try await value in repository.observeWorkout(id: workoutId) {
                    workout = value
                    break
                }
                // Bu arada silinmiş: bildirilecek bir şey yok.
                guard let workout else { return }
                try await repository.deleteWorkout(id: workoutId)
                // Ekran bu arada gizlendiyse silme kalıcıdır: geri alma sunulmaz.
                guard hiddenCount == hiddenCountAtRequest else { return }
                let messageId = showMessage(.workoutDeleted)
                deleted = (messageId, workout)
            } catch {
                if hiddenCount == hiddenCountAtRequest { showMessage(.genericError) }
            }
        }
    }

    /// Yalnızca o silmenin mesajı hâlâ güncelken.
    private func undoDelete(messageId: Int) {
        guard message?.id == messageId, let deleted, deleted.messageId == messageId else { return }
        dropMessage()
        lastWrite = Task { [repository] in
            do {
                try await repository.restoreWorkout(deleted.workout)
            } catch {
                showMessage(.restoreFailed)
            }
        }
    }

    private var weekdaySymbols: [String] {
        let symbols = calendar.shortStandaloneWeekdaySymbols
        let first = calendar.firstWeekday - 1
        return Array(symbols[first...] + symbols[..<first])
    }

    /// Ayın günleri, haftanın ilk günü takvimden; ilk ve son haftanın ay dışındaki günleri `nil`.
    private func weeks(today: Date, workoutDays: Set<Date>) -> [[CalendarDayUi?]] {
        let dayCount = calendar.range(of: .day, in: .month, for: month.start)?.count ?? 0
        let leading = (calendar.component(.weekday, from: month.start) - calendar.firstWeekday + 7) % 7
        let days: [CalendarDayUi?] = (0..<dayCount).map { offset in
            // Gün başlangıcına göre: ayın ilk anı DST yüzünden 00:00 olmayabilir.
            let date = calendar.startOfDay(
                for: calendar.date(byAdding: .day, value: offset, to: month.start) ?? month.start)
            return CalendarDayUi(
                date: date,
                day: offset + 1,
                isToday: date == today,
                hasWorkout: workoutDays.contains(date),
                isSelected: date == selectedDay
            )
        }
        let cells = [CalendarDayUi?](repeating: nil, count: leading) + days
        return stride(from: 0, to: cells.count, by: 7).map { start in
            let week = Array(cells[start..<min(start + 7, cells.count)])
            return week + [CalendarDayUi?](repeating: nil, count: 7 - week.count)
        }
    }

    private static func row(_ workout: Workout) -> HistoryRowUi {
        HistoryRowUi(
            id: workout.id,
            name: workout.name,
            startedAt: workout.startedAt,
            duration: workout.duration,
            exerciseCount: workout.exercises.count,
            volumeKg: workout.totalVolumeKg
        )
    }
}
