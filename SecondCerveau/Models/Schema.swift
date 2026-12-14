import Foundation
import SwiftData

enum AppSchema {
    static let models: [any PersistentModel.Type] = [
        StoredTheme.self, StoredThemeSlot.self,
        TaskItem.self,
        RoutineItem.self, RoutineLog.self, DayLog.self, ReminderItem.self,
        CalendarEvent.self,
        DailyRule.self, RuleLog.self,
        FocusSession.self,
        Recipe.self, RecipeIngredient.self, PlannedMeal.self, MealItem.self, PantryItem.self,
        GroceryWeek.self, GroceryPurchase.self,
        CareRoutine.self, CareStep.self, CareStepLog.self, CareDayType.self, CareDayOverride.self, CareProduct.self,
        WorkoutTemplate.self, TemplateExercise.self, WorkoutSession.self, SessionExercise.self, SessionSet.self,
        FitnessSettings.self, RestDayException.self, StepLog.self,
    ]

    static func makeContainer(inMemory: Bool = false) -> ModelContainer {
        let schema = Schema(models)
        let config = ModelConfiguration(
            schema: schema,
            isStoredInMemoryOnly: inMemory,
            // Données locales uniquement pour l'instant (voir Memoire/Décisions.md).
            // Les modèles restent compatibles CloudKit pour une éventuelle synchro plus tard.
            cloudKitDatabase: .none)
        do {
            return try ModelContainer(for: schema, configurations: config)
        } catch {
            fatalError("Impossible d'ouvrir la base de données : \(error)")
        }
    }
}
