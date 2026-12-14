import Foundation
import SwiftData

enum TaskPriority: Int, CaseIterable, Identifiable {
    case none = 0, low, medium, high
    var id: Int { rawValue }

    var label: String {
        switch self {
        case .none: "Aucune"
        case .low: "Basse"
        case .medium: "Moyenne"
        case .high: "Haute"
        }
    }
}

/// Tâche de l'onglet Travail.
@Model
final class TaskItem {
    var title: String = ""
    var notes: String = ""
    /// Jour prévu (début de journée). `nil` = sans date.
    var day: Date?
    /// Heure précise, en minutes depuis minuit. `nil` = « N'importe quand ».
    var minuteOfDay: Int?
    var priorityRaw: Int = 0
    var isDone: Bool = false
    var completedAt: Date?
    var createdAt: Date = Date()

    init(title: String, day: Date?, minuteOfDay: Int? = nil, priority: TaskPriority = .none) {
        self.title = title
        self.day = day?.startOfDay
        self.minuteOfDay = minuteOfDay
        self.priorityRaw = priority.rawValue
        self.createdAt = .now
    }

    var priority: TaskPriority {
        get { TaskPriority(rawValue: priorityRaw) ?? .none }
        set { priorityRaw = newValue.rawValue }
    }

    func toggle() {
        isDone.toggle()
        completedAt = isDone ? .now : nil
    }
}
