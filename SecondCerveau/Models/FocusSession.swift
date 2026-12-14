import Foundation
import SwiftData

/// Session de Focus terminée (Pomodoro). Chaque minute rapporte de l'XP.
@Model
final class FocusSession {
    var start: Date = Date()
    var end: Date = Date()
    /// Jour de la session (début de journée).
    var day: Date = Date()
    var minutes: Int = 0
    var label: String = ""

    init(start: Date, end: Date, minutes: Int, label: String = "") {
        self.start = start
        self.end = end
        self.day = start.startOfDay
        self.minutes = minutes
        self.label = label
    }
}
