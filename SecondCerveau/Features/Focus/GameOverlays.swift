import SwiftData
import SwiftUI

// MARK: - Moniteur

/// Vue invisible, posée à la racine : recalcule le jeu dès que les données changent
/// (et chaque minute, pour le passage à minuit), et enregistre les sessions Pomodoro terminées.
struct GamificationMonitor: View {
    @Environment(GameCenter.self) private var game
    @Environment(PomodoroController.self) private var pomodoro
    @Environment(\.modelContext) private var context
    @Environment(\.scenePhase) private var scenePhase
    @Query private var rules: [DailyRule]
    @Query private var ruleLogs: [RuleLog]
    @Query private var routines: [RoutineItem]
    @Query private var routineLogs: [RoutineLog]
    @Query private var tasks: [TaskItem]
    @Query private var dayLogs: [DayLog]
    @Query private var sessions: [FocusSession]
    @Query private var workouts: [WorkoutSession]
    @Query private var stepLogs: [StepLog]
    @Query(sort: \FitnessSettings.createdAt) private var fitnessSettings: [FitnessSettings]
    @Query private var careRoutines: [CareRoutine]
    @Query private var careTypes: [CareDayType]
    @Query private var careOverrides: [CareDayOverride]
    @Query private var careLogs: [CareStepLog]

    var body: some View {
        TimelineView(.everyMinute) { timeline in
            let summary = currentSummary(at: timeline.date)
            Color.clear
                .onChange(of: summary, initial: true) { _, new in game.update(new) }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .task(id: pomodoro.state.endDate) { await waitForPomodoroEnd() }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { recordCompletion() }
        }
    }

    private func currentSummary(at date: Date) -> GameSummary {
        // Les journaux sont lus via les relations ; leur nombre force le recalcul quand on coche.
        _ = ruleLogs.count + routineLogs.count + careLogs.count
        let input = GameInput.build(rules: rules, routines: routines, tasks: tasks,
                                    dayLogs: dayLogs, sessions: sessions,
                                    workouts: workouts, stepLogs: stepLogs,
                                    stepGoal: fitnessSettings.first?.stepGoal ?? 10_000,
                                    careRoutines: careRoutines, careTypes: careTypes, careOverrides: careOverrides,
                                    today: date)
        return XPCalculator.summary(input, today: date)
    }

    private func waitForPomodoroEnd() async {
        guard let end = pomodoro.state.endDate else { return }
        let delay = end.timeIntervalSinceNow
        if delay > 0 { try? await Task.sleep(for: .seconds(delay + 0.2)) }
        guard !Task.isCancelled else { return }
        recordCompletion()
    }

    private func recordCompletion() {
        guard let done = pomodoro.completeIfNeeded() else { return }
        if done.phase == .focus {
            context.insert(FocusSession(start: done.start, end: done.end, minutes: done.minutes, label: done.label))
        }
    }
}

// MARK: - Gain d'XP

/// Pastille « +12 XP » qui apparaît quelques secondes en bas de l'écran.
struct XPToastView: View {
    @Environment(\.theme) private var theme
    @Environment(GameCenter.self) private var game

    var body: some View {
        if let toast = game.toast {
            HStack(spacing: 10) {
                BrainAvatar(stage: game.summary.stage, mood: game.summary.mood, size: 28, animated: false)
                Text("+\(toast.amount) XP")
                    .font(.system(size: 15, weight: .bold))
                    .monospacedDigit()
                    .contentTransition(.numericText())
                ProgressBar(progress: toast.ratio, color: theme.palette.special.color, height: 5)
                    .frame(width: 64)
                Text("Niv. \(toast.level)")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(theme.palette.textSecondary.color)
            }
            .padding(.leading, 8)
            .padding(.trailing, 14)
            .padding(.vertical, 6)
            .background(Capsule().fill(theme.palette.card.opacity(1).color))
            .overlay(Capsule().strokeBorder(theme.palette.special.opacity(0.4).color))
            .shadow(color: .black.opacity(0.15), radius: 12, y: 4)
            .transition(.move(edge: .bottom).combined(with: .opacity))
            .task(id: toast.id) {
                try? await Task.sleep(for: .seconds(2.2))
                guard !Task.isCancelled else { return }
                withAnimation(.easeOut(duration: 0.25)) { game.toast = nil }
            }
            .accessibilityElement(children: .combine)
            .accessibilityLabel("Plus \(toast.amount) XP, niveau \(toast.level)")
        }
    }
}

// MARK: - Passage de niveau

struct LevelUpOverlay: View {
    @Environment(\.theme) private var theme
    @Environment(GameCenter.self) private var game

    var body: some View {
        if let event = game.levelUp {
            ZStack {
                Color.black.opacity(0.4)
                    .ignoresSafeArea()
                    .onTapGesture(perform: close)
                Card(padding: 28) {
                    VStack(spacing: 14) {
                        BrainAvatar(stage: AvatarStage(level: event.level), mood: .radiant, size: 150)
                        SecondaryText("NIVEAU SUPÉRIEUR", size: 11)
                        Text("Niveau \(event.level)")
                            .font(.system(size: 34, weight: .bold))
                        VStack(alignment: .leading, spacing: 10) {
                            if let title = event.newTitle {
                                reward(icon: "rosette", text: "Nouveau titre : \(title)")
                            }
                            if let stage = event.newStage {
                                reward(icon: "sparkles", text: "Ton cerveau évolue : \(stage.label)")
                            }
                            ForEach(event.unlockedThemes) { item in
                                HStack(spacing: 10) {
                                    ThemeSwatch(theme: item, height: 28).frame(width: 42)
                                    Text("Thème débloqué : \(item.name)").font(.system(size: 14, weight: .medium))
                                }
                            }
                        }
                        Button("Continuer", action: close)
                            .buttonStyle(PrimaryButtonStyle())
                            .keyboardShortcut(.defaultAction)
                            .padding(.top, 6)
                    }
                    .frame(maxWidth: .infinity)
                }
                .frame(maxWidth: 360)
                .padding(24)
            }
            .transition(.opacity.combined(with: .scale(scale: 0.92)))
        }
    }

    private func reward(icon: String, text: String) -> some View {
        HStack(spacing: 10) {
            Image(systemName: icon)
                .foregroundStyle(theme.palette.special.color)
                .frame(width: 20)
            Text(text).font(.system(size: 14, weight: .medium))
        }
    }

    private func close() {
        withAnimation(.snappy) { game.levelUp = nil }
    }
}

// MARK: - Barre du haut

/// Le cerveau entouré de l'anneau de progression du niveau : ouvre l'onglet Focus.
struct BrainBadge: View {
    @Environment(\.theme) private var theme
    @Environment(GameCenter.self) private var game
    var action: () -> Void

    var body: some View {
        let s = game.summary
        Button(action: action) {
            ProgressRing(progress: s.progress.ratio, size: 40, lineWidth: 2.5,
                         tint: theme.palette.special.color, track: theme.palette.cardBorder.color) {
                BrainAvatar(stage: s.stage, mood: s.mood, size: 28, animated: false)
            }
            .background(Circle().fill(theme.palette.card.color))
            .overlay(alignment: .bottomTrailing) {
                Text("\(s.level)")
                    .font(.system(size: 9, weight: .bold))
                    .monospacedDigit()
                    .foregroundStyle(theme.palette.onAccent.color)
                    .padding(.horizontal, 4)
                    .frame(minWidth: 16, minHeight: 16)
                    .background(Capsule().fill(theme.palette.accent.color))
                    .offset(x: 4, y: 3)
            }
        }
        .buttonStyle(.plain)
        .help("Niveau \(s.level) · \(s.title) · \(s.progress.current)/\(s.progress.needed) XP")
        .accessibilityLabel("Focus, niveau \(s.level), \(s.title)")
    }
}

/// Mini-minuteur affiché quand un Pomodoro tourne ou est en pause.
struct MiniTimer: View {
    @Environment(\.theme) private var theme
    @Environment(PomodoroController.self) private var pomodoro
    var action: () -> Void

    var body: some View {
        let state = pomodoro.state
        if !state.isIdle {
            Button(action: action) {
                TimelineView(.periodic(from: .now, by: 1)) { context in
                    HStack(spacing: 5) {
                        Image(systemName: state.isPaused ? "pause.fill" : (state.phase == .focus ? "timer" : "cup.and.saucer"))
                            .font(.system(size: 10, weight: .semibold))
                        Text(PomodoroFormat.clock(state.remaining(at: context.date, settings: pomodoro.settings)))
                            .font(.system(size: 12, weight: .semibold))
                            .monospacedDigit()
                    }
                    .foregroundStyle(theme.palette.onAccent.color)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(Capsule().fill(state.phase == .focus ? theme.palette.special.color : theme.palette.success.color))
                }
            }
            .buttonStyle(.plain)
            .help("\(state.phase.label) en cours")
            .transition(.scale.combined(with: .opacity))
        }
    }
}

// MARK: - Accueil

/// « Niv. 7 · Gardien des habitudes · +45 XP aujourd'hui », sur la carte du jour.
struct LevelChip: View {
    @Environment(\.theme) private var theme
    @Environment(\.openTab) private var openTab
    @Environment(GameCenter.self) private var game

    var body: some View {
        let s = game.summary
        Button { openTab(.focus) } label: {
            HStack(spacing: 6) {
                BrainAvatar(stage: s.stage, mood: s.mood, size: 20, animated: false)
                Text("Niv. \(s.level) · \(s.title)")
                    .font(.system(size: 12, weight: .semibold))
                    .lineLimit(1)
                if s.todayXP > 0 {
                    Text("+\(s.todayXP) XP")
                        .font(.system(size: 12, weight: .medium))
                        .monospacedDigit()
                        .foregroundStyle(theme.palette.special.color)
                }
            }
            .padding(.leading, 4)
            .padding(.trailing, 10)
            .padding(.vertical, 3)
            .background(Capsule().fill(theme.palette.special.opacity(0.12).color))
        }
        .buttonStyle(.plain)
        .help("Voir ta progression dans l'onglet Focus")
    }
}
