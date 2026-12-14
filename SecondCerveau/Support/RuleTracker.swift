import Foundation

/// Copie figée d'une règle, pour les calculs de suivi (testable sans base de données).
struct RuleSnapshot: Hashable {
    var startDay: Date
    /// Exclu. `nil` = règle toujours active.
    var endDay: Date?
    var weekdaysMask: Int = WeekdayMask.everyDay
    var doneDays: Set<Date> = []

    func applies(on day: Date) -> Bool {
        let d = day.startOfDay
        return d >= startDay.startOfDay
            && (endDay.map { d < $0.startOfDay } ?? true)
            && WeekdayMask.contains(weekdaysMask, weekday: d.weekday)
    }
}

/// Bilan d'une journée de règles.
struct RuleDayResult: Equatable {
    var done: Int
    var total: Int

    /// Aucune règle ce jour-là : ni respectée, ni manquée.
    var isNeutral: Bool { total == 0 }
    var isRespected: Bool { total > 0 && done == total }
    var ratio: Double { total == 0 ? 0 : Double(done) / Double(total) }
}

/// Suivi des règles journalières : séries et jours respectés.
///
/// - Une journée est respectée quand toutes les règles qui s'y appliquent sont cochées.
/// - Les jours sans règle sont neutres : ils ne comptent pas et ne cassent pas la série.
/// - La journée en cours ne casse pas la série tant qu'elle n'est pas respectée.
struct RuleTracker {
    var rules: [RuleSnapshot]

    var firstDay: Date? { rules.map { $0.startDay.startOfDay }.min() }

    func result(on day: Date) -> RuleDayResult {
        let d = day.startOfDay
        let active = rules.filter { $0.applies(on: d) }
        return RuleDayResult(done: active.filter { $0.doneDays.contains(d) }.count, total: active.count)
    }

    /// Nombre de jours respectés d'affilée jusqu'à aujourd'hui.
    func currentStreak(today: Date = .now) -> Int {
        guard let first = firstDay else { return 0 }
        var day = today.startOfDay
        var streak = 0
        if result(on: day).isRespected { streak = 1 }
        day = day.adding(days: -1)
        while day >= first {
            let r = result(on: day)
            if !r.isNeutral {
                guard r.isRespected else { break }
                streak += 1
            }
            day = day.adding(days: -1)
        }
        return streak
    }

    /// Plus longue série depuis la première règle.
    func bestStreak(today: Date = .now) -> Int {
        var best = 0, run = 0
        forEachDay(today: today) { day, r in
            if r.isNeutral { return }
            if r.isRespected {
                run += 1
                best = max(best, run)
            } else if !day.isSameDay(as: today) {
                run = 0
            }
        }
        return best
    }

    /// Nombre total de jours respectés.
    func respectedDays(today: Date = .now) -> Int {
        var count = 0
        forEachDay(today: today) { _, r in if r.isRespected { count += 1 } }
        return count
    }

    /// Part des jours respectés sur les `days` derniers jours (aujourd'hui compté seulement s'il est respecté).
    func successRate(days: Int = 30, today: Date = .now) -> Double? {
        guard let first = firstDay else { return nil }
        var respected = 0, counted = 0
        var day = max(first, today.startOfDay.adding(days: -(days - 1)))
        while day <= today.startOfDay {
            let r = result(on: day)
            let isToday = day.isSameDay(as: today)
            if !r.isNeutral && (!isToday || r.isRespected) {
                counted += 1
                if r.isRespected { respected += 1 }
            }
            day = day.adding(days: 1)
        }
        return counted == 0 ? nil : Double(respected) / Double(counted)
    }

    private func forEachDay(today: Date, _ body: (Date, RuleDayResult) -> Void) {
        guard let first = firstDay else { return }
        var day = first
        while day <= today.startOfDay {
            body(day, result(on: day))
            day = day.adding(days: 1)
        }
    }
}
