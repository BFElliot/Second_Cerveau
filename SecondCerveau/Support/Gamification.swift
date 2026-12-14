import Foundation

// Moteur de gamification : logique pure, sans base de données (testée dans GamificationTests).
// Conception : Memoire/Gamification.md

// MARK: - Sources d'XP

enum XPSource: String, CaseIterable, Identifiable, Codable {
    case rule, ruleDay, ruleStreak, habit, tracker, schedule, task, water, focus, workout, steps, care

    var id: String { rawValue }

    var label: String {
        switch self {
        case .rule: "Règles cochées"
        case .ruleDay: "Journées respectées"
        case .ruleStreak: "Paliers de série"
        case .habit: "Habitudes"
        case .tracker: "Suivis"
        case .schedule: "Programme"
        case .task: "Tâches"
        case .water: "Objectif d'eau"
        case .focus: "Focus"
        case .workout: "Séances de sport"
        case .steps: "Objectif de pas"
        case .care: "Routines de soins"
        }
    }

    var icon: String {
        switch self {
        case .rule: "checkmark.seal"
        case .ruleDay: "seal.fill"
        case .ruleStreak: "flame.fill"
        case .habit: "leaf"
        case .tracker: "pills"
        case .schedule: "clock"
        case .task: "checklist"
        case .water: "drop.fill"
        case .focus: "timer"
        case .workout: "dumbbell"
        case .steps: "figure.walk"
        case .care: "sparkles"
        }
    }
}

/// Barème d'XP.
enum XPRules {
    static let rule = 10
    static let ruleDay = 30
    static let habit = 8
    static let tracker = 4
    static let schedule = 4
    static let water = 10
    static let focusPerMinute = 1
    static let workout = 30
    static let stepGoal = 10
    static let careRoutine = 10
    static let streakMilestones: [(days: Int, xp: Int)] = [(7, 100), (30, 300), (100, 1000), (365, 3000)]

    static func task(_ priority: TaskPriority) -> Int {
        switch priority {
        case .none: 5
        case .low: 8
        case .medium: 12
        case .high: 15
        }
    }

    static func routine(_ kind: RoutineKind) -> Int {
        switch kind {
        case .habit: habit
        case .tracker: tracker
        case .schedule: schedule
        }
    }

    /// Le barème lisible, pour l'écran Focus.
    static let table: [(label: String, xp: String)] = [
        ("Règle cochée", "+\(rule)"),
        ("Journée de règles respectée", "+\(ruleDay)"),
        ("Série de 7 / 30 / 100 / 365 jours", "+100 / 300 / 1 000 / 3 000"),
        ("Habitude cochée", "+\(habit)"),
        ("Suivi ou bloc du programme coché", "+\(tracker)"),
        ("Tâche faite (selon la priorité)", "+5 à +15"),
        ("Objectif d'eau atteint", "+\(water)"),
        ("Minute de Focus terminée", "+\(focusPerMinute)"),
        ("Séance de sport terminée", "+\(workout)"),
        ("Objectif de pas atteint", "+\(stepGoal)"),
        ("Routine de soins complète", "+\(careRoutine)"),
    ]
}

// MARK: - Niveaux et titres

enum LevelSystem {
    /// XP cumulée nécessaire pour atteindre le niveau `level` (niveau 1 = 0 XP).
    static func threshold(for level: Int) -> Int { 50 * level * (level - 1) }

    static func level(for xp: Int) -> Int {
        var level = 1
        while threshold(for: level + 1) <= xp { level += 1 }
        return level
    }

    /// Avancement dans le niveau en cours.
    static func progress(for xp: Int) -> (current: Int, needed: Int, ratio: Double) {
        let level = level(for: xp)
        let base = threshold(for: level)
        let needed = threshold(for: level + 1) - base
        let current = xp - base
        return (current, needed, Double(current) / Double(needed))
    }

    static let titles: [(level: Int, title: String)] = [
        (1, "Neurone curieux"),
        (2, "Synapse en éveil"),
        (4, "Esprit organisé"),
        (6, "Apprenti stratège"),
        (8, "Gardien des habitudes"),
        (10, "Architecte du quotidien"),
        (13, "Maître du focus"),
        (16, "Sage serein"),
        (20, "Cerveau lumineux"),
        (25, "Esprit légendaire"),
        (30, "Cerveau cosmique"),
    ]

    static func title(for level: Int) -> String {
        titles.last { $0.level <= level }?.title ?? titles[0].title
    }

    static func nextTitle(after level: Int) -> (level: Int, title: String)? {
        titles.first { $0.level > level }
    }
}

/// Forme de l'avatar cerveau selon le niveau.
enum AvatarStage: Int, CaseIterable, Comparable {
    case seed, awake, bright, sage, cosmic

    init(level: Int) {
        switch level {
        case ..<4: self = .seed
        case 4..<8: self = .awake
        case 8..<13: self = .bright
        case 13..<20: self = .sage
        default: self = .cosmic
        }
    }

    var label: String {
        switch self {
        case .seed: "Graine"
        case .awake: "Éveillé"
        case .bright: "Lumineux"
        case .sage: "Sage"
        case .cosmic: "Cosmique"
        }
    }

    var firstLevel: Int {
        switch self {
        case .seed: 1
        case .awake: 4
        case .bright: 8
        case .sage: 13
        case .cosmic: 20
        }
    }

    static func < (a: AvatarStage, b: AvatarStage) -> Bool { a.rawValue < b.rawValue }
}

// MARK: - État (vitalité) et humeur

enum Mood: String, CaseIterable {
    case radiant, good, tired, exhausted

    init(vitality: Int) {
        switch vitality {
        case 80...: self = .radiant
        case 60..<80: self = .good
        case 40..<60: self = .tired
        default: self = .exhausted
        }
    }

    var label: String {
        switch self {
        case .radiant: "Rayonnant"
        case .good: "En forme"
        case .tired: "Fatigué"
        case .exhausted: "Épuisé"
        }
    }

    var message: String {
        switch self {
        case .radiant: "Ton cerveau brille. Continue comme ça !"
        case .good: "Bonne dynamique. Une session Focus le ferait rayonner."
        case .tired: "Il manque un peu d'élan. Coche une règle ou lance un Focus."
        case .exhausted: "Ton cerveau est dans le brouillard. Reprends en douceur avec une petite victoire."
        }
    }
}

struct VitalityInput: Equatable {
    var yesterday: RuleDayResult
    var today: RuleDayResult
    /// `nil` quand aucune habitude n'est prévue aujourd'hui.
    var habitsRatioToday: Double?
    var focusMinutesToday: Int
    var ruleStreak: Int
    /// Jours de règles manqués parmi les 3 derniers jours (hors aujourd'hui).
    var missedRuleDaysLast3: Int
}

enum Vitality {
    static let base = 60.0

    static func compute(_ input: VitalityInput) -> Int {
        var v = base
        if !input.yesterday.isNeutral { v += input.yesterday.isRespected ? 15 : -10 }
        if !input.today.isNeutral { v += input.today.ratio * 15 }
        if let habits = input.habitsRatioToday { v += habits * 15 }
        v += min(Double(input.focusMinutesToday) / 50, 1) * 15
        v += Double(min(input.ruleStreak, 10))
        v -= Double(input.missedRuleDaysLast3) * 8
        return Int(min(max(v, 0), 100).rounded())
    }
}

// MARK: - Calcul de l'XP

/// Données du jeu, extraites de la base (voir `GameInput.build`).
struct GameInput {
    var rules: [RuleSnapshot] = []
    var routineChecks: [(day: Date, kind: RoutineKind)] = []
    var habitsDueToday = 0
    var habitsDoneToday = 0
    var tasksDone: [(day: Date, priority: TaskPriority)] = []
    var waterGoalDays: [Date] = []
    var focusSessions: [(day: Date, minutes: Int)] = []
    /// Jours des séances de sport terminées (une entrée par séance).
    var workoutsDone: [Date] = []
    var stepGoalDays: [Date] = []
    /// Une entrée par routine de soins entièrement faite, par jour.
    var careRoutinesDone: [Date] = []
}

struct XPEvent: Equatable {
    var day: Date
    var source: XPSource
    var amount: Int
}

/// Résumé du jeu à un instant donné.
struct GameSummary: Equatable {
    var totalXP = 0
    var todayXP = 0
    var todayBySource: [XPSource: Int] = [:]
    /// XP des 7 derniers jours, du plus ancien à aujourd'hui.
    var last7Days: [Int] = Array(repeating: 0, count: 7)
    var vitality = Int(Vitality.base)
    var ruleStreak = 0
    var focusMinutesToday = 0
    var focusSessionsToday = 0

    var level: Int { LevelSystem.level(for: totalXP) }
    var title: String { LevelSystem.title(for: level) }
    var stage: AvatarStage { AvatarStage(level: level) }
    var mood: Mood { Mood(vitality: vitality) }
    var progress: (current: Int, needed: Int, ratio: Double) { LevelSystem.progress(for: totalXP) }

    static let empty = GameSummary()
}

enum XPCalculator {
    static func events(_ input: GameInput, today: Date = .now) -> [XPEvent] {
        var events: [XPEvent] = []
        let tracker = RuleTracker(rules: input.rules)
        let end = today.startOfDay

        // Règles cochées (seulement les jours où la règle s'applique, jusqu'à aujourd'hui).
        for rule in input.rules {
            for day in rule.doneDays where day <= end && rule.applies(on: day) {
                events.append(XPEvent(day: day, source: .rule, amount: XPRules.rule))
            }
        }

        // Journées respectées et paliers de série.
        if let first = tracker.firstDay {
            var day = first
            var run = 0
            while day <= end {
                let result = tracker.result(on: day)
                if result.isRespected {
                    events.append(XPEvent(day: day, source: .ruleDay, amount: XPRules.ruleDay))
                    run += 1
                    if let milestone = XPRules.streakMilestones.first(where: { $0.days == run }) {
                        events.append(XPEvent(day: day, source: .ruleStreak, amount: milestone.xp))
                    }
                } else if !result.isNeutral && day < end {
                    run = 0
                }
                day = day.adding(days: 1)
            }
        }

        for check in input.routineChecks where check.day <= end {
            let source: XPSource = switch check.kind {
            case .habit: .habit
            case .tracker: .tracker
            case .schedule: .schedule
            }
            events.append(XPEvent(day: check.day.startOfDay, source: source, amount: XPRules.routine(check.kind)))
        }
        for task in input.tasksDone {
            events.append(XPEvent(day: task.day.startOfDay, source: .task, amount: XPRules.task(task.priority)))
        }
        for day in input.waterGoalDays {
            events.append(XPEvent(day: day.startOfDay, source: .water, amount: XPRules.water))
        }
        for session in input.focusSessions where session.minutes > 0 {
            events.append(XPEvent(day: session.day.startOfDay, source: .focus, amount: session.minutes * XPRules.focusPerMinute))
        }
        for day in input.workoutsDone where day.startOfDay <= end {
            events.append(XPEvent(day: day.startOfDay, source: .workout, amount: XPRules.workout))
        }
        for day in input.stepGoalDays where day.startOfDay <= end {
            events.append(XPEvent(day: day.startOfDay, source: .steps, amount: XPRules.stepGoal))
        }
        for day in input.careRoutinesDone where day.startOfDay <= end {
            events.append(XPEvent(day: day.startOfDay, source: .care, amount: XPRules.careRoutine))
        }
        return events
    }

    static func summary(_ input: GameInput, today: Date = .now) -> GameSummary {
        let all = events(input, today: today)
        let day0 = today.startOfDay
        var summary = GameSummary()
        summary.totalXP = all.reduce(0) { $0 + $1.amount }
        let todays = all.filter { $0.day.isSameDay(as: day0) }
        summary.todayXP = todays.reduce(0) { $0 + $1.amount }
        summary.todayBySource = Dictionary(grouping: todays, by: \.source).mapValues { $0.reduce(0) { $0 + $1.amount } }
        summary.last7Days = (0..<7).reversed().map { back in
            let d = day0.adding(days: -back)
            return all.filter { $0.day.isSameDay(as: d) }.reduce(0) { $0 + $1.amount }
        }

        let tracker = RuleTracker(rules: input.rules)
        let streak = tracker.currentStreak(today: today)
        let focusToday = input.focusSessions.filter { $0.day.isSameDay(as: day0) }
        summary.ruleStreak = streak
        summary.focusMinutesToday = focusToday.reduce(0) { $0 + $1.minutes }
        summary.focusSessionsToday = focusToday.count
        let missed = (1...3).filter { back in
            let r = tracker.result(on: day0.adding(days: -back))
            return !r.isNeutral && !r.isRespected
        }.count
        summary.vitality = Vitality.compute(VitalityInput(
            yesterday: tracker.result(on: day0.adding(days: -1)),
            today: tracker.result(on: day0),
            habitsRatioToday: input.habitsDueToday == 0 ? nil : Double(input.habitsDoneToday) / Double(input.habitsDueToday),
            focusMinutesToday: summary.focusMinutesToday,
            ruleStreak: streak,
            missedRuleDaysLast3: missed))
        return summary
    }
}
