import Foundation
import SwiftData

enum EventColor: String, CaseIterable, Identifiable {
    case neutral, success, progress, highlight, info, special
    var id: String { rawValue }

    func color(in palette: ThemePalette) -> RGBA {
        switch self {
        case .neutral: palette.textSecondary
        case .success: palette.success
        case .progress: palette.progress
        case .highlight: palette.highlight
        case .info: palette.info
        case .special: palette.special
        }
    }
}

/// Événement de l'onglet Calendrier.
@Model
final class CalendarEvent {
    var title: String = ""
    var start: Date = Date()
    var end: Date = Date()
    var isAllDay: Bool = true
    var notes: String = ""
    var colorRaw: String = EventColor.neutral.rawValue
    /// Mis en avant dans « Temps forts du mois ».
    var isHighlight: Bool = false

    init(title: String, start: Date, end: Date? = nil, isAllDay: Bool = true) {
        self.title = title
        self.start = start
        self.end = end ?? start
        self.isAllDay = isAllDay
    }

    var color: EventColor {
        get { EventColor(rawValue: colorRaw) ?? .neutral }
        set { colorRaw = newValue.rawValue }
    }

    /// Vrai si l'événement couvre ce jour.
    func occurs(on day: Date) -> Bool {
        let d = day.startOfDay
        return d >= start.startOfDay && d <= end.startOfDay
    }
}
