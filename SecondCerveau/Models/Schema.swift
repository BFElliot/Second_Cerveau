import Foundation
import SwiftData

enum AppSchema {
    static let models: [any PersistentModel.Type] = [
        StoredTheme.self, StoredThemeSlot.self,
        TaskItem.self,
        RoutineItem.self, RoutineLog.self, DayLog.self, ReminderItem.self,
        CalendarEvent.self,
    ]

    /// Synchro iCloud active seulement quand l'app est compilée avec CLOUD_SYNC
    /// (Team ID + conteneur iCloud renseignés dans project.yml).
    static var isCloudSyncEnabled: Bool {
        #if CLOUD_SYNC
        true
        #else
        false
        #endif
    }

    static func makeContainer(inMemory: Bool = false) -> ModelContainer {
        let schema = Schema(models)
        let config = ModelConfiguration(
            schema: schema,
            isStoredInMemoryOnly: inMemory,
            cloudKitDatabase: isCloudSyncEnabled && !inMemory ? .automatic : .none)
        do {
            return try ModelContainer(for: schema, configurations: config)
        } catch {
            fatalError("Impossible d'ouvrir la base de données : \(error)")
        }
    }
}
