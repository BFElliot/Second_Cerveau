import Foundation

/// Une plage horaire pendant laquelle un thème s'applique automatiquement.
struct ThemeSlot: Codable, Hashable, Identifiable {
    var id: UUID = UUID()
    var themeID: UUID
    /// Minutes depuis minuit (0...1439).
    var startMinute: Int
    var endMinute: Int
    /// Jours concernés (`Calendar` weekday : 1 = dimanche … 7 = samedi). Vide = tous les jours.
    var weekdays: Set<Int> = []
    var isEnabled: Bool = true

    /// La plage couvre toute la journée quand début = fin.
    var isAllDay: Bool { startMinute == endMinute }
    /// La plage passe minuit (ex. 22:00 → 06:00).
    var crossesMidnight: Bool { endMinute < startMinute }
}

/// Mode de choix du thème, réglé par appareil.
enum ThemeMode: String, CaseIterable, Identifiable {
    /// Un thème choisi à la main.
    case fixed
    /// Un thème clair et un thème sombre qui suivent le réglage du système.
    case system
    /// Les plages horaires définies dans Personnalisation.
    case schedule

    var id: String { rawValue }

    var label: String {
        switch self {
        case .fixed: "Thème fixe"
        case .system: "Suivre le système"
        case .schedule: "Selon mes plages"
        }
    }
}

enum ThemeScheduler {
    /// Thème de la première plage active qui couvre `date`, ou `nil` si aucune.
    static func activeThemeID(at date: Date, slots: [ThemeSlot], calendar: Calendar = .current) -> UUID? {
        slots.first { matches($0, at: date, calendar: calendar) }?.themeID
    }

    static func matches(_ slot: ThemeSlot, at date: Date, calendar: Calendar = .current) -> Bool {
        guard slot.isEnabled else { return false }
        let parts = calendar.dateComponents([.hour, .minute, .weekday], from: date)
        let minute = (parts.hour ?? 0) * 60 + (parts.minute ?? 0)
        let weekday = parts.weekday ?? 1

        func dayAllowed(_ day: Int) -> Bool { slot.weekdays.isEmpty || slot.weekdays.contains(day) }

        if slot.isAllDay { return dayAllowed(weekday) }

        if !slot.crossesMidnight {
            return minute >= slot.startMinute && minute < slot.endMinute && dayAllowed(weekday)
        }
        // Plage de nuit : la partie avant minuit appartient au jour courant,
        // la partie après minuit appartient au jour où la plage a commencé (la veille).
        if minute >= slot.startMinute { return dayAllowed(weekday) }
        if minute < slot.endMinute {
            let previous = weekday == 1 ? 7 : weekday - 1
            return dayAllowed(previous)
        }
        return false
    }

    /// « 22:00 → 06:00 »
    static func describe(_ slot: ThemeSlot) -> String {
        if slot.isAllDay { return "Toute la journée" }
        return "\(clock(slot.startMinute)) → \(clock(slot.endMinute))"
    }

    static func clock(_ minute: Int) -> String {
        String(format: "%02d:%02d", minute / 60, minute % 60)
    }
}
