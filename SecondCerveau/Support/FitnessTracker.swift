import Foundation

// Sport : état des séances, jours de repos, statistiques et performances (logique pure, testée dans FitnessTests).

enum ExerciseMode: String, CaseIterable, Identifiable, Codable {
    /// Répétitions avec une charge (kg).
    case weight
    /// Durée par série (gainage, course…).
    case time
    /// Répétitions sans charge.
    case bodyweight

    var id: String { rawValue }

    var label: String {
        switch self {
        case .weight: "Charge"
        case .time: "Durée"
        case .bodyweight: "Poids du corps"
        }
    }
}

enum SessionStatus: String, Codable {
    case planned, inProgress, done
}

/// État affiché d'une séance.
enum WorkoutState: Equatable {
    case planned, inProgress, done, missed

    var label: String {
        switch self {
        case .planned: "Prévue"
        case .inProgress: "En cours"
        case .done: "Faite"
        case .missed: "Non effectuée"
        }
    }
}

/// Performance d'une série.
struct SetPerformance: Equatable {
    var reps: Int = 0
    var weight: Double = 0
    var seconds: Int = 0
    var isDone = true
}

enum FitnessTracker {
    /// Une séance prévue dont le jour est passé sans être validée est « non effectuée ».
    static func state(status: SessionStatus, day: Date, today: Date = .now) -> WorkoutState {
        switch status {
        case .done: .done
        case .inProgress: .inProgress
        case .planned: day.startOfDay < today.startOfDay ? .missed : .planned
        }
    }

    /// Jour de repos : jour de repos de la semaine, sauf exception posée pour ce jour précis.
    static func isRestDay(_ day: Date, restMask: Int, exceptions: [(day: Date, isRest: Bool)]) -> Bool {
        if let exception = exceptions.first(where: { $0.day.isSameDay(as: day) }) { return exception.isRest }
        return WeekdayMask.contains(restMask, weekday: day.weekday)
    }

    /// Séances faites par semaine, de la plus ancienne à la semaine en cours.
    static func weeklyCounts(doneDays: [Date], weeks: Int, today: Date = .now) -> [Int] {
        let current = today.startOfWeek
        return (0..<weeks).reversed().map { back in
            let start = current.adding(days: -7 * back)
            let end = start.adding(days: 7)
            return doneDays.filter { $0 >= start && $0 < end }.count
        }
    }

    /// Part des séances faites parmi celles qui sont faites ou manquées.
    static func completionRate(_ states: [WorkoutState]) -> Double? {
        let done = states.filter { $0 == .done }.count
        let missed = states.filter { $0 == .missed }.count
        return done + missed == 0 ? nil : Double(done) / Double(done + missed)
    }

    /// Semaines d'affilée où l'objectif est atteint. La semaine en cours compte si l'objectif est déjà atteint,
    /// et ne casse pas la série sinon.
    static func weekStreak(doneDays: [Date], goal: Int, today: Date = .now) -> Int {
        guard goal > 0 else { return 0 }
        var counts = weeklyCounts(doneDays: doneDays, weeks: 104, today: today)
        var streak = 0
        if let current = counts.popLast(), current >= goal { streak += 1 }
        for count in counts.reversed() {
            guard count >= goal else { break }
            streak += 1
        }
        return streak
    }

    /// Meilleure valeur d'une séance pour un exercice : charge max, durée max ou répétitions max.
    static func best(_ sets: [SetPerformance], mode: ExerciseMode) -> Double? {
        let done = sets.filter(\.isDone)
        guard !done.isEmpty else { return nil }
        switch mode {
        case .weight: return done.filter { $0.reps > 0 }.map(\.weight).max()
        case .time: return done.map { Double($0.seconds) }.max()
        case .bodyweight: return done.map { Double($0.reps) }.max()
        }
    }

    /// Tonnage : somme répétitions × charge des séries faites.
    static func volume(_ sets: [SetPerformance]) -> Double {
        sets.filter(\.isDone).reduce(0) { $0 + Double($1.reps) * $1.weight }
    }

    /// Temps écoulé d'un chronomètre qui peut être mis en pause.
    static func elapsed(before: TimeInterval, runningSince: Date?, now: Date = .now) -> TimeInterval {
        before + (runningSince.map { max(0, now.timeIntervalSince($0)) } ?? 0)
    }

    /// « 1 h 05 », « 42 min », « 45 s ».
    static func duration(_ seconds: TimeInterval) -> String {
        let total = Int(seconds.rounded())
        if total < 60 { return "\(total) s" }
        let minutes = total / 60
        if minutes < 60 { return "\(minutes) min" }
        return String(format: "%d h %02d", minutes / 60, minutes % 60)
    }

    /// Chronomètre « 12:05 » ou « 1:02:05 ».
    static func clock(_ seconds: TimeInterval) -> String {
        let total = max(0, Int(seconds))
        let h = total / 3600, m = (total % 3600) / 60, s = total % 60
        return h > 0 ? String(format: "%d:%02d:%02d", h, m, s) : String(format: "%02d:%02d", m, s)
    }

    /// Valeur d'une performance, lisible : « 62,5 kg », « 45 s », « 15 rép. ».
    static func describe(_ value: Double, mode: ExerciseMode) -> String {
        switch mode {
        case .weight: "\(GroceryPlanner.number(value)) kg"
        case .time: duration(value)
        case .bodyweight: "\(Int(value)) rép."
        }
    }
}
