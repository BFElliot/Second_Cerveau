import Foundation
import SwiftData

/// Règle journalière personnelle (onglet Règles) : un objectif à cocher chaque jour.
@Model
final class DailyRule {
    var title: String = ""
    var detail: String = ""
    /// Jours où la règle s'applique (bit 0 = dimanche).
    var weekdaysMask: Int = WeekdayMask.everyDay
    var order: Int = 0
    var createdAt: Date = Date()
    /// Premier jour où la règle compte dans le suivi.
    var startDay: Date = Date()
    /// Jour d'archivage (exclu) : la règle ne compte plus à partir de ce jour.
    var archivedAt: Date?
    @Relationship(deleteRule: .cascade, inverse: \RuleLog.rule)
    var logs: [RuleLog]? = []

    init(title: String, detail: String = "", startDay: Date = .now, order: Int = 0) {
        self.title = title
        self.detail = detail
        self.startDay = startDay.startOfDay
        self.order = order
        self.createdAt = .now
    }

    var isArchived: Bool { archivedAt != nil }

    var snapshot: RuleSnapshot {
        RuleSnapshot(startDay: startDay.startOfDay, endDay: archivedAt?.startOfDay, weekdaysMask: weekdaysMask,
                     doneDays: Set((logs ?? []).map { $0.day.startOfDay }))
    }

    func applies(on day: Date) -> Bool { snapshot.applies(on: day) }

    func isDone(on day: Date) -> Bool { (logs ?? []).contains { $0.day.isSameDay(as: day) } }

    /// Résumé des jours : « Tous les jours », « En semaine », « L M J »…
    var weekdaysLabel: String {
        if weekdaysMask == WeekdayMask.everyDay { return "Tous les jours" }
        if weekdaysMask == 0b011_1110 { return "En semaine" }
        if weekdaysMask == 0b100_0001 { return "Le week-end" }
        return WeekdayMask.mondayFirst.filter { WeekdayMask.contains(weekdaysMask, weekday: $0.weekday) }
            .map(\.letter).joined(separator: " ")
    }
}

/// Trace d'une règle cochée un jour donné.
@Model
final class RuleLog {
    var day: Date = Date()
    var rule: DailyRule?

    init(day: Date, rule: DailyRule) {
        self.day = day.startOfDay
        self.rule = rule
    }
}
