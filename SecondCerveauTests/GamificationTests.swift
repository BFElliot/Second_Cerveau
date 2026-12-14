import Foundation
import Testing
@testable import SecondCerveau

@Suite("Gamification : XP, niveaux, vitalité")
struct GamificationTests {
    /// Lundi 14 décembre 2026.
    let today = Calendar.app.date(from: DateComponents(year: 2026, month: 12, day: 14, hour: 15))!
    func day(_ offset: Int) -> Date { today.startOfDay.adding(days: offset) }

    @Test func seuilsDeNiveau() {
        #expect(LevelSystem.threshold(for: 1) == 0)
        #expect(LevelSystem.threshold(for: 2) == 100)
        #expect(LevelSystem.threshold(for: 5) == 1000)
        #expect(LevelSystem.level(for: 0) == 1)
        #expect(LevelSystem.level(for: 99) == 1)
        #expect(LevelSystem.level(for: 100) == 2)
        #expect(LevelSystem.level(for: 4500) == 10)
    }

    @Test func progressionDansLeNiveau() {
        let p = LevelSystem.progress(for: 150) // niveau 2 : 100 → 300
        #expect(p.current == 50)
        #expect(p.needed == 200)
    }

    @Test func titresEtStades() {
        #expect(LevelSystem.title(for: 1) == "Neurone curieux")
        #expect(LevelSystem.title(for: 3) == "Synapse en éveil")
        #expect(LevelSystem.title(for: 40) == "Cerveau cosmique")
        #expect(LevelSystem.nextTitle(after: 8)?.level == 10)
        #expect(AvatarStage(level: 1) == .seed)
        #expect(AvatarStage(level: 8) == .bright)
        #expect(AvatarStage(level: 25) == .cosmic)
    }

    @Test func xpDesTachesEtRoutines() {
        var input = GameInput()
        input.tasksDone = [(day(0), .high), (day(0), .none)]
        input.routineChecks = [(day(0), .habit), (day(-1), .tracker)]
        input.waterGoalDays = [day(0)]
        input.focusSessions = [(day(0), 25)]
        let s = XPCalculator.summary(input, today: today)
        #expect(s.totalXP == 15 + 5 + 8 + 4 + 10 + 25)
        #expect(s.todayXP == 15 + 5 + 8 + 10 + 25)
        #expect(s.todayBySource[.focus] == 25)
        #expect(s.last7Days.last == s.todayXP)
        #expect(s.last7Days[5] == 4)
    }

    @Test func xpDuSportEtDesSoins() {
        var input = GameInput()
        input.workoutsDone = [day(-2), day(0)]
        input.stepGoalDays = [day(-1), day(0), day(3)]   // un jour futur ne compte pas
        input.careRoutinesDone = [day(0), day(0)]
        let s = XPCalculator.summary(input, today: today)
        #expect(s.totalXP == 2 * XPRules.workout + 2 * XPRules.stepGoal + 2 * XPRules.careRoutine)
        #expect(s.todayBySource[.workout] == XPRules.workout)
        #expect(s.todayBySource[.steps] == XPRules.stepGoal)
        #expect(s.todayBySource[.care] == 2 * XPRules.careRoutine)
    }

    @Test func xpDesReglesAvecBonusDeJournee() {
        // Deux règles depuis 2 jours : hier tout coché (2×10 + 30), aujourd'hui une seule (10).
        let a = RuleSnapshot(startDay: day(-1), doneDays: [day(-1), day(0)])
        let b = RuleSnapshot(startDay: day(-1), doneDays: [day(-1)])
        let s = XPCalculator.summary(GameInput(rules: [a, b]), today: today)
        #expect(s.totalXP == 20 + 30 + 10)
        #expect(s.todayXP == 10)
    }

    @Test func palierDeSerieDeSeptJours() {
        let rule = RuleSnapshot(startDay: day(-6), doneDays: Set((0...6).map { day(-$0) }))
        let events = XPCalculator.events(GameInput(rules: [rule]), today: today)
        let milestones = events.filter { $0.source == .ruleStreak }
        #expect(milestones.count == 1)
        #expect(milestones.first?.amount == 100)
        #expect(milestones.first?.day == day(0))
    }

    @Test func vitaliteBornesEtHumeur() {
        let none = RuleDayResult(done: 0, total: 0)
        let neutral = VitalityInput(yesterday: none, today: none, habitsRatioToday: nil,
                                    focusMinutesToday: 0, ruleStreak: 0, missedRuleDaysLast3: 0)
        #expect(Vitality.compute(neutral) == 60)
        #expect(Mood(vitality: 60) == .good)

        let great = VitalityInput(yesterday: RuleDayResult(done: 2, total: 2), today: RuleDayResult(done: 2, total: 2),
                                  habitsRatioToday: 1, focusMinutesToday: 120, ruleStreak: 30, missedRuleDaysLast3: 0)
        #expect(Vitality.compute(great) == 100)
        #expect(Mood(vitality: 100) == .radiant)

        let bad = VitalityInput(yesterday: RuleDayResult(done: 0, total: 2), today: RuleDayResult(done: 0, total: 2),
                                habitsRatioToday: 0, focusMinutesToday: 0, ruleStreak: 0, missedRuleDaysLast3: 3)
        #expect(Vitality.compute(bad) == 26)
        #expect(Mood(vitality: 26) == .exhausted)
    }

    @Test func themesBonusVerrouillesSelonLeNiveau() {
        let themes = AppTheme.builtIns + AppTheme.bonus
        #expect(ThemeLibrary.find(AppTheme.orID, in: themes, level: 9).id == AppTheme.cremeID)
        #expect(ThemeLibrary.find(AppTheme.orID, in: themes, level: 10).id == AppTheme.orID)
        let night = ThemeLibrary.resolve(mode: .system, themes: themes, slots: [], fixedID: nil,
                                         lightID: nil, darkID: AppTheme.cosmosID, fallbackID: nil,
                                         systemScheme: .dark, date: today, level: 3)
        #expect(night.id == AppTheme.nuitID)
        #expect(AppTheme.cosmos.duplicated(named: "Copie").requiredLevel == nil)
    }

    @Test func lXPNeBaissePasQuandOnSeRelache() {
        // Un jour manqué fait baisser la vitalité, pas l'XP déjà gagnée.
        let rule = RuleSnapshot(startDay: day(-3), doneDays: [day(-3), day(-2)])
        let s = XPCalculator.summary(GameInput(rules: [rule]), today: today)
        #expect(s.totalXP == 2 * (10 + 30))
        #expect(s.vitality < 60)
    }
}

@Suite("Pomodoro")
struct PomodoroTests {
    let t0 = Date(timeIntervalSince1970: 1_800_000_000)
    let settings = PomodoroSettings()

    @Test func demarrerPuisTerminer() {
        var state = PomodoroState()
        state.start(at: t0, settings: settings)
        #expect(state.isRunning)
        #expect(state.remaining(at: t0.addingTimeInterval(60), settings: settings) == 24 * 60)
        #expect(state.completeIfNeeded(at: t0.addingTimeInterval(60), settings: settings) == nil)
        let done = state.completeIfNeeded(at: t0.addingTimeInterval(25 * 60), settings: settings)
        #expect(done?.phase == .focus)
        #expect(done?.minutes == 25)
        #expect(state.phase == .shortBreak)
        #expect(state.isIdle)
    }

    @Test func pauseEtReprise() {
        var state = PomodoroState()
        state.start(at: t0, settings: settings)
        state.pause(at: t0.addingTimeInterval(10 * 60))
        #expect(state.isPaused)
        #expect(state.remaining(at: t0.addingTimeInterval(99 * 60), settings: settings) == 15 * 60)
        state.start(at: t0.addingTimeInterval(20 * 60), settings: settings)
        #expect(state.endDate == t0.addingTimeInterval(35 * 60))
    }

    @Test func pauseLongueApresQuatreSessions() {
        var state = PomodoroState()
        var now = t0
        for i in 1...4 {
            state.start(at: now, settings: settings)
            now = now.addingTimeInterval(25 * 60)
            _ = state.completeIfNeeded(at: now, settings: settings)
            if i < 4 {
                #expect(state.phase == .shortBreak)
                state.skip(settings: settings)
            }
        }
        #expect(state.phase == .longBreak)
        state.skip(settings: settings)
        #expect(state.phase == .focus)
        #expect(state.completedFocusInCycle == 0)
    }

    @Test func passerUnFocusNeLeComptePas() {
        var state = PomodoroState()
        state.start(at: t0, settings: settings)
        state.skip(settings: settings)
        #expect(state.phase == .shortBreak)
        #expect(state.completedFocusInCycle == 0)
    }
}
