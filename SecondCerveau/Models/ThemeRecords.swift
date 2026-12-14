import Foundation
import SwiftData

/// Thème créé ou modifié par l'utilisateur (les thèmes intégrés vivent dans le code).
/// Stocké en JSON pour que l'ajout d'un rôle de couleur ne demande pas de migration.
@Model
final class StoredTheme {
    var themeID: UUID = UUID()
    var payload: Data = Data()
    var updatedAt: Date = Date()

    init(theme: AppTheme) {
        themeID = theme.id
        payload = (try? JSONEncoder().encode(theme)) ?? Data()
        updatedAt = .now
    }

    var theme: AppTheme? { try? JSONDecoder().decode(AppTheme.self, from: payload) }

    func update(with theme: AppTheme) {
        payload = (try? JSONEncoder().encode(theme)) ?? payload
        updatedAt = .now
    }
}

/// Plage horaire de thème, synchronisée entre appareils.
@Model
final class StoredThemeSlot {
    var slotID: UUID = UUID()
    var themeID: UUID = AppTheme.cremeID
    var startMinute: Int = 0
    var endMinute: Int = 0
    var weekdaysMask: Int = 0
    var isEnabled: Bool = true
    var order: Int = 0

    init(slot: ThemeSlot, order: Int) {
        slotID = slot.id
        themeID = slot.themeID
        startMinute = slot.startMinute
        endMinute = slot.endMinute
        weekdaysMask = slot.weekdays.reduce(0) { $0 | (1 << ($1 - 1)) }
        isEnabled = slot.isEnabled
        self.order = order
    }

    var slot: ThemeSlot {
        ThemeSlot(id: slotID, themeID: themeID, startMinute: startMinute, endMinute: endMinute,
                  weekdays: Set((1...7).filter { WeekdayMask.contains(weekdaysMask, weekday: $0) }),
                  isEnabled: isEnabled)
    }
}
