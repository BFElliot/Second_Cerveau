import Foundation
import SwiftData

enum MealSlot: String, CaseIterable, Identifiable {
    case breakfast, lunch, snack, dinner
    /// Articles de la semaine sans repas (produits ménagers, en-cas…).
    case extra

    var id: String { rawValue }

    static let meals: [MealSlot] = [.breakfast, .lunch, .snack, .dinner]

    var label: String {
        switch self {
        case .breakfast: "Petit-déjeuner"
        case .lunch: "Déjeuner"
        case .snack: "Goûter"
        case .dinner: "Dîner"
        case .extra: "Hors repas"
        }
    }

    var shortLabel: String {
        switch self {
        case .breakfast: "Petit-déj"
        case .lunch: "Déj"
        case .snack: "Goûter"
        case .dinner: "Dîner"
        case .extra: "Divers"
        }
    }

    var icon: String {
        switch self {
        case .breakfast: "cup.and.saucer"
        case .lunch: "fork.knife"
        case .snack: "carrot"
        case .dinner: "moon.stars"
        case .extra: "bag"
        }
    }
}

/// Recette enregistrée, avec ses quantités pour `servings` personnes.
@Model
final class Recipe {
    var name: String = ""
    var servings: Int = 2
    var notes: String = ""
    var createdAt: Date = Date()
    @Relationship(deleteRule: .cascade, inverse: \RecipeIngredient.recipe)
    var ingredients: [RecipeIngredient]? = []
    @Relationship(deleteRule: .nullify, inverse: \PlannedMeal.recipe)
    var meals: [PlannedMeal]? = []

    init(name: String, servings: Int = 2, notes: String = "") {
        self.name = name
        self.servings = servings
        self.notes = notes
        self.createdAt = .now
    }

    var sortedIngredients: [RecipeIngredient] { (ingredients ?? []).sorted { $0.order < $1.order } }
}

@Model
final class RecipeIngredient {
    var name: String = ""
    /// 0 = quantité non précisée.
    var quantity: Double = 0
    var unitRaw: String = GroceryUnit.piece.rawValue
    var order: Int = 0
    var recipe: Recipe?

    init(name: String, quantity: Double, unit: GroceryUnit, order: Int = 0) {
        self.name = name
        self.quantity = quantity
        self.unitRaw = unit.rawValue
        self.order = order
    }

    var unit: GroceryUnit {
        get { GroceryUnit(rawValue: unitRaw) ?? .piece }
        set { unitRaw = newValue.rawValue }
    }
}

/// Repas prévu un jour donné : une recette (pour `people` personnes) et/ou des aliments ajoutés à la main.
@Model
final class PlannedMeal {
    var day: Date = Date()
    var slotRaw: String = MealSlot.dinner.rawValue
    var people: Int = 2
    var recipe: Recipe?
    @Relationship(deleteRule: .cascade, inverse: \MealItem.meal)
    var items: [MealItem]? = []
    var createdAt: Date = Date()

    init(day: Date, slot: MealSlot, recipe: Recipe? = nil, people: Int = 2) {
        self.day = day.startOfDay
        self.slotRaw = slot.rawValue
        self.recipe = recipe
        self.people = people
        self.createdAt = .now
    }

    var slot: MealSlot { MealSlot(rawValue: slotRaw) ?? .dinner }
    var sortedItems: [MealItem] { (items ?? []).sorted { $0.createdAt < $1.createdAt } }

    /// Ce que ce repas demande d'acheter.
    func needs() -> [GroceryNeed] {
        let dayText = slot == .extra ? "" : day.weekdayShort.lowercased()
        var result: [GroceryNeed] = []
        if let recipe {
            for ingredient in recipe.sortedIngredients {
                result.append(GroceryNeed(
                    name: ingredient.name,
                    quantity: GroceryPlanner.scaled(ingredient.quantity, people: people, servings: recipe.servings),
                    unit: ingredient.unit,
                    source: recipe.name,
                    day: dayText))
            }
        }
        for item in sortedItems {
            result.append(GroceryNeed(name: item.name, quantity: item.quantity, unit: item.unit, source: slot.label, day: dayText))
        }
        return result
    }
}

/// Aliment ajouté à la main à un repas (ou hors repas).
@Model
final class MealItem {
    var name: String = ""
    var quantity: Double = 0
    var unitRaw: String = GroceryUnit.piece.rawValue
    var createdAt: Date = Date()
    var meal: PlannedMeal?

    init(name: String, quantity: Double, unit: GroceryUnit) {
        self.name = name
        self.quantity = quantity
        self.unitRaw = unit.rawValue
        self.createdAt = .now
    }

    var unit: GroceryUnit {
        get { GroceryUnit(rawValue: unitRaw) ?? .piece }
        set { unitRaw = newValue.rawValue }
    }
}

/// Produit en stock à la maison : déduit de la liste de courses.
@Model
final class PantryItem {
    var name: String = ""
    var quantity: Double = 0
    var unitRaw: String = GroceryUnit.piece.rawValue
    var updatedAt: Date = Date()

    init(name: String, quantity: Double, unit: GroceryUnit) {
        self.name = name
        self.quantity = quantity
        self.unitRaw = unit.rawValue
        self.updatedAt = .now
    }

    var unit: GroceryUnit {
        get { GroceryUnit(rawValue: unitRaw) ?? .piece }
        set { unitRaw = newValue.rawValue }
    }

    var level: StockLevel { StockLevel(name: name, quantity: quantity, unit: unit) }
}

/// Courses d'une semaine : articles cochés pendant les courses, puis historique une fois terminées.
@Model
final class GroceryWeek {
    var weekStart: Date = Date()
    var checkedKeysRaw: String = ""
    var completedAt: Date?
    @Relationship(deleteRule: .cascade, inverse: \GroceryPurchase.week)
    var purchases: [GroceryPurchase]? = []

    init(weekStart: Date) {
        self.weekStart = weekStart.startOfWeek
    }

    var checkedKeys: Set<String> {
        get { Set(checkedKeysRaw.split(separator: "\n").map(String.init)) }
        set { checkedKeysRaw = newValue.sorted().joined(separator: "\n") }
    }

    var sortedPurchases: [GroceryPurchase] { (purchases ?? []).sorted { $0.name.frenchPrecedes($1.name) } }
}

/// Ligne de l'historique des courses.
@Model
final class GroceryPurchase {
    var name: String = ""
    var quantityText: String = ""
    var bought: Bool = true
    var sources: String = ""
    var week: GroceryWeek?

    init(name: String, quantityText: String, bought: Bool, sources: String) {
        self.name = name
        self.quantityText = quantityText
        self.bought = bought
        self.sources = sources
    }
}
