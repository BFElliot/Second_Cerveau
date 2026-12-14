import Foundation

// Soins : type du jour et étapes applicables (logique pure, testée dans CareTests).

/// Copie figée d'un type de jour.
struct CareDayTypeSnapshot: Equatable {
    var id: UUID
    /// Jours du cycle de la semaine (bit 0 = dimanche), 0 = seulement à la demande.
    var weekdaysMask: Int
    var order: Int
}

/// Copie figée d'une routine, pour savoir quels jours elle a été faite en entier.
struct CareRoutineSnapshot {
    var weekdaysMask: Int
    var steps: [(filter: Set<UUID>, doneDays: [Date])]
}

/// Choix fait pour un jour précis : un type, ou explicitement aucun.
struct CareDayChoice: Equatable {
    var day: Date
    var typeID: UUID?
}

enum CarePlanner {
    /// Type du jour : celui choisi pour ce jour précis, sinon celui du cycle de la semaine
    /// (le premier dans l'ordre si plusieurs types tombent le même jour).
    static func dayTypeID(on day: Date, types: [CareDayTypeSnapshot], choices: [CareDayChoice]) -> UUID? {
        if let choice = choices.first(where: { $0.day.isSameDay(as: day) }) {
            guard let id = choice.typeID else { return nil }
            return types.contains { $0.id == id } ? id : nil
        }
        return types.sorted { $0.order < $1.order }
            .first { WeekdayMask.contains($0.weekdaysMask, weekday: day.weekday) }?.id
    }

    /// Une étape sans filtre s'applique tous les jours ; sinon seulement les jours des types choisis.
    static func stepApplies(filter: Set<UUID>, dayType: UUID?) -> Bool {
        if filter.isEmpty { return true }
        guard let dayType else { return false }
        return filter.contains(dayType)
    }

    /// Une routine est terminée quand toutes ses étapes applicables sont cochées (et qu'il y en a au moins une).
    static func isComplete(applicableDone: [Bool]) -> Bool {
        !applicableDone.isEmpty && applicableDone.allSatisfy { $0 }
    }

    /// Jours où la routine a été faite en entier (toutes les étapes prévues ce jour-là, selon son type).
    static func completedDays(_ routine: CareRoutineSnapshot, types: [CareDayTypeSnapshot],
                              choices: [CareDayChoice]) -> [Date] {
        let candidates = Set(routine.steps.flatMap(\.doneDays).map(\.startOfDay))
        return candidates.sorted().filter { day in
            guard WeekdayMask.contains(routine.weekdaysMask, weekday: day.weekday) else { return false }
            let dayType = dayTypeID(on: day, types: types, choices: choices)
            let applicable = routine.steps.filter { stepApplies(filter: $0.filter, dayType: dayType) }
            return isComplete(applicableDone: applicable.map { step in step.doneDays.contains { $0.isSameDay(as: day) } })
        }
    }

    /// Jours du cycle réclamés par plusieurs types (le premier l'emporte).
    static func conflictingWeekdays(_ types: [CareDayTypeSnapshot]) -> [Int] {
        (1...7).filter { weekday in types.filter { WeekdayMask.contains($0.weekdaysMask, weekday: weekday) }.count > 1 }
    }
}
