import Foundation
import SwiftData

enum RoutineKind: String, CaseIterable, Identifiable {
    /// Bloc horaire du programme de la journée.
    case schedule
    /// Suivi quotidien (compléments, lecture…).
    case tracker
    /// Habitude avec série sur 7 jours.
    case habit

    var id: String { rawValue }

    var label: String {
        switch self {
        case .schedule: "Programme"
        case .tracker: "Suivi"
        case .habit: "Habitude"
        }
    }
}

/// Élément récurrent coché chaque jour : bloc du programme, suivi ou habitude.
@Model
final class RoutineItem {
    var kindRaw: String = RoutineKind.habit.rawValue
    var title: String = ""
    var subtitle: String = ""
    /// Heure du bloc (programme), en minutes depuis minuit.
    var minuteOfDay: Int?
    /// Jours où l'élément s'applique (bit 0 = dimanche).
    var weekdaysMask: Int = WeekdayMask.everyDay
    var order: Int = 0
    var isArchived: Bool = false
    var createdAt: Date = Date()
    @Relationship(deleteRule: .cascade, inverse: \RoutineLog.item)
    var logs: [RoutineLog]? = []

    init(kind: RoutineKind, title: String, subtitle: String = "", minuteOfDay: Int? = nil, order: Int = 0) {
        self.kindRaw = kind.rawValue
        self.title = title
        self.subtitle = subtitle
        self.minuteOfDay = minuteOfDay
        self.order = order
        self.createdAt = .now
    }

    var kind: RoutineKind { RoutineKind(rawValue: kindRaw) ?? .habit }

    func applies(on day: Date) -> Bool {
        !isArchived && WeekdayMask.contains(weekdaysMask, weekday: day.weekday)
    }

    func isDone(on day: Date) -> Bool {
        (logs ?? []).contains { $0.day.isSameDay(as: day) }
    }
}

/// Trace d'un élément coché un jour donné.
@Model
final class RoutineLog {
    var day: Date = Date()
    var item: RoutineItem?

    init(day: Date, item: RoutineItem) {
        self.day = day.startOfDay
        self.item = item
    }
}

/// Données libres d'une journée : libellé, eau, humeur, énergie.
@Model
final class DayLog {
    var day: Date = Date()
    var label: String = ""
    var water: Int = 0
    var waterGoal: Int = 8
    /// 0 = Lourde … 4 = Rayonnante
    var mood: Int?
    /// 1 … 5
    var energy: Int?

    init(day: Date) { self.day = day.startOfDay }

    static let moods = ["Lourde", "Basse", "Moyenne", "Bonne", "Rayonnante"]
}

/// Rappel qui reste affiché chaque jour jusqu'à ce qu'il soit coché.
@Model
final class ReminderItem {
    var title: String = ""
    var isDone: Bool = false
    var createdAt: Date = Date()
    var doneAt: Date?

    init(title: String) {
        self.title = title
        self.createdAt = .now
    }
}
