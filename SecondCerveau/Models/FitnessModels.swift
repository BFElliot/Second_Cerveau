import Foundation
import SwiftData

// Sport : modèles de séance, séances planifiées ou libres, performances, jours de repos, pas.

/// Modèle de séance type (« Haut du corps », « Cardio »…).
@Model
final class WorkoutTemplate {
    var name: String = ""
    var notes: String = ""
    var colorRaw: String = EventColor.progress.rawValue
    var createdAt: Date = Date()
    @Relationship(deleteRule: .cascade, inverse: \TemplateExercise.template)
    var exercises: [TemplateExercise]? = []
    @Relationship(deleteRule: .nullify, inverse: \WorkoutSession.template)
    var sessions: [WorkoutSession]? = []

    init(name: String, color: EventColor = .progress) {
        self.name = name
        self.colorRaw = color.rawValue
        self.createdAt = .now
    }

    var color: EventColor {
        get { EventColor(rawValue: colorRaw) ?? .progress }
        set { colorRaw = newValue.rawValue }
    }

    var sortedExercises: [TemplateExercise] { (exercises ?? []).sorted { $0.order < $1.order } }

    /// Durée indicative : séries × (effort + repos).
    var estimatedMinutes: Int {
        let seconds = sortedExercises.reduce(0) { total, e in
            let effort = e.mode == .time ? e.seconds : e.reps * 3
            // + 1 min 30 d'installation par exercice.
            return total + 90 + e.sets * (effort + e.restSeconds)
        }
        return max(5, Int((Double(seconds) / 60).rounded()))
    }
}

/// Exercice d'un modèle : séries, répétitions, charge ou durée.
@Model
final class TemplateExercise {
    var name: String = ""
    var order: Int = 0
    var modeRaw: String = ExerciseMode.weight.rawValue
    var sets: Int = 3
    var reps: Int = 10
    var weight: Double = 0
    var seconds: Int = 0
    var restSeconds: Int = 90
    var template: WorkoutTemplate?

    init(name: String, mode: ExerciseMode, sets: Int, reps: Int = 0, weight: Double = 0,
         seconds: Int = 0, restSeconds: Int = 90, order: Int = 0) {
        self.name = name
        self.modeRaw = mode.rawValue
        self.sets = sets
        self.reps = reps
        self.weight = weight
        self.seconds = seconds
        self.restSeconds = restSeconds
        self.order = order
    }

    var mode: ExerciseMode {
        get { ExerciseMode(rawValue: modeRaw) ?? .weight }
        set { modeRaw = newValue.rawValue }
    }

    /// « 4 × 8 · 60 kg », « 3 × 45 s », « 3 × 12 ».
    var summary: String { ExerciseFormat.target(mode: mode, sets: sets, reps: reps, weight: weight, seconds: seconds) }
}

/// Séance planifiée (depuis un modèle) ou libre.
@Model
final class WorkoutSession {
    var title: String = ""
    /// Jour prévu (ou jour où la séance libre a été faite).
    var day: Date = Date()
    var statusRaw: String = SessionStatus.planned.rawValue
    /// Ajoutée ponctuellement, hors planning.
    var isFree: Bool = false
    var colorRaw: String = EventColor.progress.rawValue
    var notes: String = ""
    var startedAt: Date?
    /// Chronomètre : temps cumulé avant la dernière pause, et départ du segment en cours.
    var elapsedBefore: Double = 0
    var runningSince: Date?
    var durationSeconds: Double = 0
    var completedAt: Date?
    var createdAt: Date = Date()
    var template: WorkoutTemplate?
    @Relationship(deleteRule: .cascade, inverse: \SessionExercise.session)
    var exercises: [SessionExercise]? = []

    init(title: String, day: Date, template: WorkoutTemplate? = nil, isFree: Bool = false) {
        self.title = title
        self.day = day.startOfDay
        self.template = template
        self.isFree = isFree
        self.colorRaw = template?.colorRaw ?? EventColor.neutral.rawValue
        self.createdAt = .now
    }

    var status: SessionStatus {
        get { SessionStatus(rawValue: statusRaw) ?? .planned }
        set { statusRaw = newValue.rawValue }
    }

    var color: EventColor { EventColor(rawValue: colorRaw) ?? .neutral }

    func state(today: Date = .now) -> WorkoutState { FitnessTracker.state(status: status, day: day, today: today) }

    var sortedExercises: [SessionExercise] { (exercises ?? []).sorted { $0.order < $1.order } }

    var isRunning: Bool { runningSince != nil }

    func elapsed(at now: Date = .now) -> TimeInterval {
        FitnessTracker.elapsed(before: elapsedBefore, runningSince: runningSince, now: now)
    }

    var doneSets: [SessionSet] { sortedExercises.flatMap(\.sortedSets).filter(\.isDone) }

    var volume: Double { sortedExercises.reduce(0) { $0 + FitnessTracker.volume($1.performances) } }

    /// Nombre d'exercices affiché avant que la séance soit commencée.
    var exerciseCount: Int {
        let own = exercises?.count ?? 0
        return own > 0 ? own : (template?.exercises?.count ?? 0)
    }

    /// Copie les exercices du modèle, avec les objectifs en valeurs de départ.
    func materializeExercises(in context: ModelContext) {
        guard (exercises ?? []).isEmpty, let template else { return }
        for source in template.sortedExercises {
            let exercise = SessionExercise(name: source.name, mode: source.mode, restSeconds: source.restSeconds,
                                           order: source.order)
            exercise.session = self
            context.insert(exercise)
            for index in 0..<max(1, source.sets) {
                let set = SessionSet(order: index, reps: source.reps, weight: source.weight, seconds: source.seconds)
                set.exercise = exercise
                context.insert(set)
            }
        }
    }

    func start(at now: Date = .now) {
        if startedAt == nil { startedAt = now }
        if runningSince == nil { runningSince = now }
        if status == .planned { status = .inProgress }
    }

    func pause(at now: Date = .now) {
        guard let since = runningSince else { return }
        elapsedBefore += max(0, now.timeIntervalSince(since))
        runningSince = nil
    }

    func finish(at now: Date = .now) {
        pause(at: now)
        durationSeconds = elapsedBefore
        completedAt = now
        status = .done
    }
}

/// Exercice d'une séance, avec ses séries réalisées.
@Model
final class SessionExercise {
    var name: String = ""
    var order: Int = 0
    var modeRaw: String = ExerciseMode.weight.rawValue
    var restSeconds: Int = 90
    var session: WorkoutSession?
    @Relationship(deleteRule: .cascade, inverse: \SessionSet.exercise)
    var sets: [SessionSet]? = []

    init(name: String, mode: ExerciseMode, restSeconds: Int = 90, order: Int = 0) {
        self.name = name
        self.modeRaw = mode.rawValue
        self.restSeconds = restSeconds
        self.order = order
    }

    var mode: ExerciseMode {
        get { ExerciseMode(rawValue: modeRaw) ?? .weight }
        set { modeRaw = newValue.rawValue }
    }

    var sortedSets: [SessionSet] { (sets ?? []).sorted { $0.order < $1.order } }

    var performances: [SetPerformance] { sortedSets.map(\.performance) }

    var best: Double? { FitnessTracker.best(performances, mode: mode) }
}

/// Une série : objectif (valeurs de départ) et réalisé.
@Model
final class SessionSet {
    var order: Int = 0
    var targetReps: Int = 0
    var targetWeight: Double = 0
    var targetSeconds: Int = 0
    var reps: Int = 0
    var weight: Double = 0
    var seconds: Int = 0
    var isDone: Bool = false
    var exercise: SessionExercise?

    init(order: Int, reps: Int = 0, weight: Double = 0, seconds: Int = 0) {
        self.order = order
        self.targetReps = reps
        self.targetWeight = weight
        self.targetSeconds = seconds
        self.reps = reps
        self.weight = weight
        self.seconds = seconds
    }

    var performance: SetPerformance { SetPerformance(reps: reps, weight: weight, seconds: seconds, isDone: isDone) }
}

/// Réglages de l'onglet Sport (un seul enregistrement).
@Model
final class FitnessSettings {
    /// Jours de repos habituels (bit 0 = dimanche).
    var restWeekdaysMask: Int = 1
    var weeklyGoal: Int = 3
    var stepGoal: Int = 10_000
    var createdAt: Date = Date()

    init() { createdAt = .now }
}

/// Exception au planning de repos pour un jour précis.
@Model
final class RestDayException {
    var day: Date = Date()
    var isRest: Bool = true

    init(day: Date, isRest: Bool) {
        self.day = day.startOfDay
        self.isRest = isRest
    }
}

/// Nombre de pas d'un jour (saisi à la main).
@Model
final class StepLog {
    var day: Date = Date()
    var steps: Int = 0

    init(day: Date, steps: Int) {
        self.day = day.startOfDay
        self.steps = steps
    }
}

enum ExerciseFormat {
    static func target(mode: ExerciseMode, sets: Int, reps: Int, weight: Double, seconds: Int) -> String {
        switch mode {
        case .weight:
            weight > 0 ? "\(sets) × \(reps) · \(GroceryPlanner.number(weight)) kg" : "\(sets) × \(reps)"
        case .time: "\(sets) × \(FitnessTracker.duration(Double(seconds)))"
        case .bodyweight: "\(sets) × \(reps)"
        }
    }

    /// « 8 × 60 kg », « 45 s », « 12 rép. ».
    static func set(mode: ExerciseMode, reps: Int, weight: Double, seconds: Int) -> String {
        switch mode {
        case .weight: weight > 0 ? "\(reps) × \(GroceryPlanner.number(weight)) kg" : "\(reps) rép."
        case .time: FitnessTracker.duration(Double(seconds))
        case .bodyweight: "\(reps) rép."
        }
    }

    /// « 1 234 » avec espace fine insécable.
    static func steps(_ value: Int) -> String {
        value.formatted(.number.locale(AppLocale.current))
    }

    /// « 1 série », « 3 séries ».
    static func plural(_ count: Int, _ word: String) -> String { "\(count) \(word)\(count > 1 ? "s" : "")" }

    static func tonnage(_ kg: Double) -> String {
        kg >= 1000 ? "\(GroceryPlanner.number(kg / 1000, digits: 1)) t" : "\(GroceryPlanner.number(kg, digits: 0)) kg"
    }
}
