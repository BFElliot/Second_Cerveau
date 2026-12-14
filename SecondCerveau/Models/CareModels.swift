import Foundation
import SwiftData

enum CareRoutineKind: String, CaseIterable, Identifiable {
    case morning, evening, hair, other
    var id: String { rawValue }

    var label: String {
        switch self {
        case .morning: "Matin"
        case .evening: "Soir"
        case .hair: "Cheveux"
        case .other: "Autre"
        }
    }

    var icon: String {
        switch self {
        case .morning: "sunrise"
        case .evening: "moon.stars"
        case .hair: "wind"
        case .other: "sparkles"
        }
    }
}

/// Routine de soins (matin, soir, cheveux…), faite d'étapes dans l'ordre.
@Model
final class CareRoutine {
    var name: String = ""
    var kindRaw: String = CareRoutineKind.morning.rawValue
    /// Jours où la routine est prévue (bit 0 = dimanche).
    var weekdaysMask: Int = WeekdayMask.everyDay
    var order: Int = 0
    var createdAt: Date = Date()
    @Relationship(deleteRule: .cascade, inverse: \CareStep.routine)
    var steps: [CareStep]? = []

    init(name: String, kind: CareRoutineKind, order: Int = 0) {
        self.name = name
        self.kindRaw = kind.rawValue
        self.order = order
        self.createdAt = .now
    }

    var kind: CareRoutineKind {
        get { CareRoutineKind(rawValue: kindRaw) ?? .other }
        set { kindRaw = newValue.rawValue }
    }

    var sortedSteps: [CareStep] { (steps ?? []).sorted { $0.order < $1.order } }

    func applies(on day: Date) -> Bool { WeekdayMask.contains(weekdaysMask, weekday: day.weekday) }

    /// Étapes prévues ce jour-là, selon le type du jour.
    func steps(for dayType: UUID?) -> [CareStep] {
        sortedSteps.filter { CarePlanner.stepApplies(filter: $0.dayTypeIDs, dayType: dayType) }
    }

    var weekdaysLabel: String {
        if weekdaysMask == WeekdayMask.everyDay { return "Tous les jours" }
        return WeekdayMask.mondayFirst.filter { WeekdayMask.contains(weekdaysMask, weekday: $0.weekday) }
            .map(\.letter).joined(separator: " ")
    }
}

@Model
final class CareStep {
    var title: String = ""
    var detail: String = ""
    var order: Int = 0
    /// Durée indicative en minutes (0 = aucune).
    var minutes: Int = 0
    /// Types de jour où l'étape s'applique, identifiants séparés par des virgules. Vide = tous les jours.
    var dayTypeIDsRaw: String = ""
    var product: CareProduct?
    var routine: CareRoutine?
    @Relationship(deleteRule: .cascade, inverse: \CareStepLog.step)
    var logs: [CareStepLog]? = []

    init(title: String, detail: String = "", order: Int = 0, minutes: Int = 0) {
        self.title = title
        self.detail = detail
        self.order = order
        self.minutes = minutes
    }

    var dayTypeIDs: Set<UUID> {
        get { Set(dayTypeIDsRaw.split(separator: ",").compactMap { UUID(uuidString: String($0)) }) }
        set { dayTypeIDsRaw = newValue.map(\.uuidString).sorted().joined(separator: ",") }
    }

    func isDone(on day: Date) -> Bool { (logs ?? []).contains { $0.day.isSameDay(as: day) } }
}

/// Étape cochée un jour donné.
@Model
final class CareStepLog {
    var day: Date = Date()
    var step: CareStep?

    init(day: Date, step: CareStep) {
        self.day = day.startOfDay
        self.step = step
    }
}

/// Type de jour de soins (exfoliation, rétinol, récupération…), avec ses jours dans le cycle de la semaine.
@Model
final class CareDayType {
    var typeID: UUID = UUID()
    var name: String = ""
    var colorRaw: String = EventColor.special.rawValue
    /// Jours du cycle (bit 0 = dimanche), 0 = seulement quand on le choisit.
    var weekdaysMask: Int = 0
    var notes: String = ""
    var order: Int = 0

    init(name: String, color: EventColor, weekdaysMask: Int = 0, notes: String = "", order: Int = 0) {
        self.typeID = UUID()
        self.name = name
        self.colorRaw = color.rawValue
        self.weekdaysMask = weekdaysMask
        self.notes = notes
        self.order = order
    }

    var color: EventColor {
        get { EventColor(rawValue: colorRaw) ?? .special }
        set { colorRaw = newValue.rawValue }
    }

    var snapshot: CareDayTypeSnapshot { CareDayTypeSnapshot(id: typeID, weekdaysMask: weekdaysMask, order: order) }
}

/// Type choisi pour un jour précis, à la place du cycle (`typeID` vide = aucun type ce jour-là).
@Model
final class CareDayOverride {
    var day: Date = Date()
    var typeID: UUID?

    init(day: Date, typeID: UUID?) {
        self.day = day.startOfDay
        self.typeID = typeID
    }

    var choice: CareDayChoice { CareDayChoice(day: day, typeID: typeID) }
}

enum CareProductCategory: String, CaseIterable, Identifiable {
    case face, body, hair, makeup, other
    var id: String { rawValue }

    var label: String {
        switch self {
        case .face: "Visage"
        case .body: "Corps"
        case .hair: "Cheveux"
        case .makeup: "Maquillage"
        case .other: "Autre"
        }
    }
}

enum ProductLevel: Int, CaseIterable, Identifiable {
    case full, opened, low, empty
    var id: Int { rawValue }

    var label: String {
        switch self {
        case .full: "Plein"
        case .opened: "Entamé"
        case .low: "Presque vide"
        case .empty: "Vide"
        }
    }

    /// Nombre de barres pleines sur 4.
    var bars: Int {
        switch self {
        case .full: 4
        case .opened: 3
        case .low: 1
        case .empty: 0
        }
    }
}

/// Produit de soin de l'inventaire.
@Model
final class CareProduct {
    var name: String = ""
    var brand: String = ""
    var categoryRaw: String = CareProductCategory.face.rawValue
    var levelRaw: Int = ProductLevel.full.rawValue
    /// « À racheter » coché à la main.
    var needsRestock: Bool = false
    var openedAt: Date?
    var notes: String = ""
    var createdAt: Date = Date()
    @Relationship(deleteRule: .nullify, inverse: \CareStep.product)
    var steps: [CareStep]? = []

    init(name: String, brand: String = "", category: CareProductCategory = .face, level: ProductLevel = .full) {
        self.name = name
        self.brand = brand
        self.categoryRaw = category.rawValue
        self.levelRaw = level.rawValue
        self.createdAt = .now
    }

    var category: CareProductCategory {
        get { CareProductCategory(rawValue: categoryRaw) ?? .other }
        set { categoryRaw = newValue.rawValue }
    }

    var level: ProductLevel {
        get { ProductLevel(rawValue: levelRaw) ?? .full }
        set { levelRaw = newValue.rawValue }
    }

    /// Badge « À racheter » : coché à la main, ou produit presque vide / vide.
    var showsRestockBadge: Bool { needsRestock || level.rawValue >= ProductLevel.low.rawValue }
}
