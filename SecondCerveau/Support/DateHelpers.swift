import Foundation

enum AppLocale {
    /// Interface en français pour l'instant (voir Memoire/Décisions.md).
    static let current = Locale(identifier: "fr_FR")
}

extension Calendar {
    /// Calendrier de l'app : semaine du lundi au dimanche.
    static let app: Calendar = {
        var cal = Calendar(identifier: .gregorian)
        cal.locale = AppLocale.current
        cal.timeZone = .current
        cal.firstWeekday = 2
        return cal
    }()
}

extension Date {
    var startOfDay: Date { Calendar.app.startOfDay(for: self) }

    func adding(days: Int) -> Date { Calendar.app.date(byAdding: .day, value: days, to: self) ?? self }
    func adding(months: Int) -> Date { Calendar.app.date(byAdding: .month, value: months, to: self) ?? self }

    /// Lundi de la semaine.
    var startOfWeek: Date {
        Calendar.app.dateInterval(of: .weekOfYear, for: self)?.start ?? startOfDay
    }

    var startOfMonth: Date {
        Calendar.app.dateInterval(of: .month, for: self)?.start ?? startOfDay
    }

    /// Les 7 jours de la semaine (lundi → dimanche).
    var weekDays: [Date] { (0..<7).map { startOfWeek.adding(days: $0) } }

    func isSameDay(as other: Date) -> Bool { Calendar.app.isDate(self, inSameDayAs: other) }
    var isToday: Bool { isSameDay(as: .now) }

    /// 1 = dimanche … 7 = samedi
    var weekday: Int { Calendar.app.component(.weekday, from: self) }
    var dayNumber: Int { Calendar.app.component(.day, from: self) }

    /// Minutes depuis minuit.
    var minuteOfDay: Int {
        let c = Calendar.app.dateComponents([.hour, .minute], from: self)
        return (c.hour ?? 0) * 60 + (c.minute ?? 0)
    }

    func at(minute: Int) -> Date {
        Calendar.app.date(bySettingHour: minute / 60, minute: minute % 60, second: 0, of: self) ?? self
    }

    // MARK: Formats français

    private func fr(_ template: String) -> String {
        let f = DateFormatter()
        f.locale = AppLocale.current
        f.setLocalizedDateFormatFromTemplate(template)
        return f.string(from: self)
    }

    /// « samedi » → « Samedi »
    var weekdayName: String { fr("EEEE").capitalizedFirst }
    /// « Sam »
    var weekdayShort: String {
        let s = fr("EEE").replacingOccurrences(of: ".", with: "")
        return s.prefix(1).uppercased() + s.dropFirst()
    }
    /// « 5 déc. »
    var dayMonthShort: String { fr("d MMM") }
    /// « Lundi 7 décembre »
    var longDayTitle: String { fr("EEEEdMMMM").capitalizedFirst }
    /// « Lun 7 déc. »
    var shortDayTitle: String { "\(weekdayShort) \(dayMonthShort)" }
    /// « Décembre 2026 »
    var monthYearTitle: String { fr("MMMMy").capitalizedFirst }
    /// « 09:30 »
    var clock: String { fr("HH:mm") }
}

extension String {
    /// Majuscule sur la première lettre seulement (« lundi 7 décembre » → « Lundi 7 décembre »).
    var capitalizedFirst: String { prefix(1).uppercased() + dropFirst() }

    /// Ordre alphabétique français (« Œufs » avec les « O », sans tenir compte des majuscules).
    func frenchPrecedes(_ other: String) -> Bool {
        compare(other, options: [.caseInsensitive], range: nil, locale: AppLocale.current) == .orderedAscending
    }
}

enum DateRange {
    /// « 30 nov. – 6 déc. »
    static func week(_ day: Date) -> String {
        let start = day.startOfWeek
        return "\(start.dayMonthShort) – \(start.adding(days: 6).dayMonthShort)"
    }
}

/// Masque de jours (bit 0 = dimanche … bit 6 = samedi).
struct WeekdayMask {
    static let everyDay = 0b111_1111

    static func contains(_ mask: Int, weekday: Int) -> Bool { mask & (1 << (weekday - 1)) != 0 }
    static func toggled(_ mask: Int, weekday: Int) -> Int { mask ^ (1 << (weekday - 1)) }

    /// Jours de la semaine dans l'ordre lundi → dimanche, avec leur initiale.
    static let mondayFirst: [(weekday: Int, letter: String)] = [
        (2, "L"), (3, "M"), (4, "M"), (5, "J"), (6, "V"), (7, "S"), (1, "D")
    ]

    /// Nom abrégé d'un jour (1 = dimanche) : « lun. ».
    static func name(_ weekday: Int) -> String {
        ["dim.", "lun.", "mar.", "mer.", "jeu.", "ven.", "sam."][(weekday - 1 + 7) % 7]
    }
}
