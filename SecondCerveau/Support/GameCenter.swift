import Foundation
import Observation

/// Gain d'XP à afficher brièvement en haut de l'écran.
struct XPToast: Equatable, Identifiable {
    var id = UUID()
    var amount: Int
    var ratio: Double
    var level: Int
}

/// Passage de niveau à célébrer.
struct LevelUpEvent: Equatable, Identifiable {
    var id = UUID()
    var level: Int
    var newTitle: String?
    var newStage: AvatarStage?
    var unlockedThemes: [AppTheme]
}

/// État du jeu partagé par toute l'app : niveau, XP, humeur de l'avatar, notifications de gain.
/// Il est recalculé à partir des données par `GamificationMonitor`.
@Observable
final class GameCenter {
    private(set) var summary: GameSummary = .empty
    /// Niveau courant, conservé entre deux lancements pour appliquer tout de suite un thème bonus.
    private(set) var level: Int
    private(set) var isReady = false
    var toast: XPToast?
    var levelUp: LevelUpEvent?

    @ObservationIgnored private let defaults: UserDefaults?
    @ObservationIgnored private var celebratedLevel: Int

    private enum Keys {
        static let level = "gamification.level"
        static let celebrated = "gamification.celebratedLevel"
    }

    /// `persist: false` (données de démo en mémoire) : rien n'est écrit dans les réglages.
    init(persist: Bool = true) {
        defaults = persist ? .standard : nil
        level = max(1, defaults?.integer(forKey: Keys.level) ?? 1)
        celebratedLevel = defaults?.integer(forKey: Keys.celebrated) ?? 0
    }

    func update(_ new: GameSummary) {
        let old = summary
        summary = new
        level = new.level
        defaults?.set(new.level, forKey: Keys.level)

        guard isReady else {
            // Premier calcul : on ne fête pas le niveau déjà acquis.
            isReady = true
            celebratedLevel = max(celebratedLevel, new.level)
            defaults?.set(celebratedLevel, forKey: Keys.celebrated)
            return
        }

        let gain = new.totalXP - old.totalXP
        if gain > 0 {
            let pending = (toast?.amount ?? 0)
            toast = XPToast(amount: pending + gain, ratio: new.progress.ratio, level: new.level)
        }

        if new.level > celebratedLevel {
            let from = celebratedLevel
            celebratedLevel = new.level
            defaults?.set(celebratedLevel, forKey: Keys.celebrated)
            levelUp = LevelUpEvent(
                level: new.level,
                newTitle: LevelSystem.titles.last { $0.level > from && $0.level <= new.level }?.title,
                newStage: AvatarStage(level: new.level) != AvatarStage(level: max(from, 1)) ? AvatarStage(level: new.level) : nil,
                unlockedThemes: AppTheme.bonus.filter { ($0.requiredLevel ?? 0) > from && ($0.requiredLevel ?? 0) <= new.level })
        }
    }
}

// MARK: - Aperçu (argument de lancement `-levelup`)

extension GameCenter {
    /// Rejoue la célébration du niveau actuel, pour vérifier son affichage.
    func previewLevelUp() {
        let level = summary.level
        let from = level - 1
        toast = XPToast(amount: 30, ratio: summary.progress.ratio, level: level)
        levelUp = LevelUpEvent(
            level: level,
            newTitle: LevelSystem.titles.last { $0.level > from && $0.level <= level }?.title,
            newStage: AvatarStage(level: level) != AvatarStage(level: max(from, 1)) ? AvatarStage(level: level) : nil,
            unlockedThemes: AppTheme.bonus.filter { $0.requiredLevel == level })
    }
}

// MARK: - Extraction des données

extension GameInput {
    /// Rassemble, depuis la base, tout ce qui rapporte de l'XP.
    static func build(rules: [DailyRule], routines: [RoutineItem], tasks: [TaskItem],
                      dayLogs: [DayLog], sessions: [FocusSession],
                      workouts: [WorkoutSession] = [], stepLogs: [StepLog] = [], stepGoal: Int = 10_000,
                      careRoutines: [CareRoutine] = [], careTypes: [CareDayType] = [], careOverrides: [CareDayOverride] = [],
                      today: Date = .now) -> GameInput {
        var input = GameInput()
        input.rules = rules.map(\.snapshot)
        for item in routines {
            let kind = item.kind
            for log in item.logs ?? [] { input.routineChecks.append((log.day, kind)) }
        }
        let habitsToday = routines.filter { $0.kind == .habit && $0.applies(on: today) }
        input.habitsDueToday = habitsToday.count
        input.habitsDoneToday = habitsToday.filter { $0.isDone(on: today) }.count
        input.tasksDone = tasks.filter(\.isDone).map { ($0.completedAt ?? $0.day ?? $0.createdAt, $0.priority) }
        input.waterGoalDays = dayLogs.filter { $0.waterGoal > 0 && $0.water >= $0.waterGoal }.map(\.day)
        input.focusSessions = sessions.map { ($0.day, $0.minutes) }
        input.workoutsDone = workouts.filter { $0.status == .done }.map(\.day)
        input.stepGoalDays = stepLogs.filter { stepGoal > 0 && $0.steps >= stepGoal }.map(\.day)
        let types = careTypes.map(\.snapshot)
        let choices = careOverrides.map(\.choice)
        input.careRoutinesDone = careRoutines.flatMap { routine in
            let snapshot = CareRoutineSnapshot(weekdaysMask: routine.weekdaysMask, steps: routine.sortedSteps.map { step in
                (step.dayTypeIDs, (step.logs ?? []).map(\.day))
            })
            return CarePlanner.completedDays(snapshot, types: types, choices: choices)
        }
        return input
    }
}
