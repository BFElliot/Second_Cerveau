import SwiftData
import SwiftUI

/// Onglet Focus : l'avatar, le Pomodoro et la progression (XP, titres, thèmes bonus).
struct FocusView: View {
    @Query(sort: \FocusSession.start, order: .reverse) private var sessions: [FocusSession]

    var body: some View {
        let today = sessions.filter { $0.day.isToday }
        PageScroll {
            AdaptiveColumns {
                AvatarCard()
                PomodoroCard(todaySessions: today)
            }
            AdaptiveColumns {
                XPTodayCard()
                TitlesCard()
                BonusThemesCard()
            }
            AdaptiveColumns {
                EvolutionCard()
                XPRulesCard()
            }
            FooterHint(text: "L'XP vient de ce que tu coches dans l'app : elle ne se perd jamais, même après un jour difficile. Seul l'état de ton cerveau en dépend.")
        }
    }
}

// MARK: - Avatar

private struct AvatarCard: View {
    @Environment(\.theme) private var theme
    @Environment(\.isCompactLayout) private var compact
    @Environment(GameCenter.self) private var game

    var body: some View {
        let s = game.summary
        let progress = s.progress
        Card(padding: compact ? 20 : 24) {
            VStack(alignment: .leading, spacing: 16) {
                HStack(alignment: .center, spacing: compact ? 14 : 20) {
                    BrainAvatar(stage: s.stage, mood: s.mood, size: compact ? 112 : 150)
                    VStack(alignment: .leading, spacing: 6) {
                        SecondaryText("Niveau \(s.level) · \(s.stage.label)", size: 12)
                        Text(s.title)
                            .font(.system(size: compact ? 22 : 26, weight: .bold))
                            .fixedSize(horizontal: false, vertical: true)
                        ProgressBar(progress: progress.ratio, color: theme.palette.special.color, height: 8)
                            .padding(.top, 4)
                        SecondaryText("\(progress.current) / \(progress.needed) XP · niveau \(s.level + 1) dans \(progress.needed - progress.current) XP", size: 11)
                    }
                }
                HStack(spacing: 8) {
                    Image(systemName: moodIcon(s.mood))
                        .foregroundStyle(moodColor(s.mood))
                    Text(s.mood.label).font(.system(size: 13, weight: .semibold))
                    ProgressBar(progress: Double(s.vitality) / 100, color: moodColor(s.mood), height: 5)
                        .frame(maxWidth: 120)
                    Text("\(s.vitality) %").font(.system(size: 12)).monospacedDigit()
                        .foregroundStyle(theme.palette.textSecondary.color)
                }
                SecondaryText(s.mood.message, size: 12)
                HStack(spacing: 8) {
                    StatTile(title: "XP aujourd'hui", value: "+\(s.todayXP)")
                    StatTile(title: "XP au total", value: s.totalXP.formatted())
                    StatTile(title: "Série de règles", value: "\(s.ruleStreak) j")
                }
            }
        }
    }

    private func moodIcon(_ mood: Mood) -> String {
        switch mood {
        case .radiant: "sun.max.fill"
        case .good: "face.smiling"
        case .tired: "cloud.sun"
        case .exhausted: "cloud.rain"
        }
    }

    private func moodColor(_ mood: Mood) -> Color {
        switch mood {
        case .radiant: theme.palette.warning.color
        case .good: theme.palette.success.color
        case .tired: theme.palette.progress.color
        case .exhausted: theme.palette.danger.color
        }
    }
}

// MARK: - Pomodoro

private struct PomodoroCard: View {
    @Environment(\.theme) private var theme
    @Environment(\.isCompactLayout) private var compact
    @Environment(PomodoroController.self) private var pomodoro
    var todaySessions: [FocusSession]

    var body: some View {
        @Bindable var timer = pomodoro
        let state = pomodoro.state
        let settings = pomodoro.settings
        Card(padding: compact ? 20 : 24) {
            VStack(spacing: 16) {
                CardHeader(title: "Pomodoro") { settingsMenu }
                SegmentedPills(options: PomodoroPhase.allCases.map { ($0, $0.label) },
                               selection: Binding(get: { pomodoro.state.phase }, set: { pomodoro.select($0) }))
                    .disabled(!state.isIdle)
                    .opacity(state.isIdle ? 1 : 0.6)

                TimelineView(.periodic(from: .now, by: state.isRunning ? 1 : 60)) { context in
                    let remaining = state.remaining(at: context.date, settings: settings)
                    ProgressRing(progress: state.progress(at: context.date, settings: settings),
                                 size: compact ? 180 : 200, lineWidth: 10, tint: phaseColor(state.phase)) {
                        VStack(spacing: 4) {
                            Text(PomodoroFormat.clock(remaining))
                                .font(.system(size: compact ? 40 : 46, weight: .bold))
                                .monospacedDigit()
                                .contentTransition(.numericText(countsDown: true))
                            SecondaryText(state.isPaused ? "En pause" : state.phase.label, size: 12)
                        }
                    }
                }
                .padding(.vertical, 4)

                TextField("Sur quoi je me concentre ?", text: $timer.state.label)
                    .textFieldStyle(ThemedFieldStyle())
                    .multilineTextAlignment(.center)

                HStack(spacing: 14) {
                    CircleIconButton(systemName: "arrow.counterclockwise", size: 38) { pomodoro.reset() }
                        .disabled(state.isIdle)
                        .opacity(state.isIdle ? 0.4 : 1)
                        .accessibilityLabel("Réinitialiser")
                    Button {
                        withAnimation(.snappy) { state.isRunning ? pomodoro.pause() : pomodoro.start() }
                    } label: {
                        Label(state.isRunning ? "Pause" : (state.isPaused ? "Reprendre" : "Démarrer"),
                              systemImage: state.isRunning ? "pause.fill" : "play.fill")
                            .frame(width: 150)
                    }
                    .buttonStyle(PrimaryButtonStyle(fullWidth: false))
                    CircleIconButton(systemName: "forward.end", size: 38) { pomodoro.skip() }
                        .accessibilityLabel("Passer à la phase suivante")
                }

                HStack(spacing: 6) {
                    ForEach(0..<settings.sessionsBeforeLongBreak, id: \.self) { i in
                        Circle()
                            .fill(i < state.completedFocusInCycle ? theme.palette.special.color : theme.palette.textSecondary.opacity(0.2).color)
                            .frame(width: 8, height: 8)
                    }
                    SecondaryText("avant la pause longue", size: 11)
                }

                let minutes = todaySessions.reduce(0) { $0 + $1.minutes }
                SecondaryText(todaySessions.isEmpty
                              ? "Chaque minute de Focus terminée rapporte 1 XP."
                              : "Aujourd'hui : \(todaySessions.count) session\(todaySessions.count > 1 ? "s" : "") · \(minutes) min de Focus",
                              size: 12)
            }
            .frame(maxWidth: .infinity)
        }
    }

    private func phaseColor(_ phase: PomodoroPhase) -> Color {
        switch phase {
        case .focus: theme.palette.special.color
        case .shortBreak: theme.palette.success.color
        case .longBreak: theme.palette.info.color
        }
    }

    private var settingsMenu: some View {
        @Bindable var timer = pomodoro
        return Menu {
            Picker("Focus", selection: $timer.settings.focusMinutes) {
                ForEach([15, 20, 25, 30, 45, 50, 60], id: \.self) { Text("\($0) min").tag($0) }
            }
            Picker("Pause courte", selection: $timer.settings.shortBreakMinutes) {
                ForEach([3, 5, 10], id: \.self) { Text("\($0) min").tag($0) }
            }
            Picker("Pause longue", selection: $timer.settings.longBreakMinutes) {
                ForEach([10, 15, 20, 30], id: \.self) { Text("\($0) min").tag($0) }
            }
            Picker("Pause longue après", selection: $timer.settings.sessionsBeforeLongBreak) {
                ForEach([2, 3, 4, 5, 6], id: \.self) { Text("\($0) sessions").tag($0) }
            }
        } label: {
            HStack(spacing: 4) {
                Text("\(pomodoro.settings.focusMinutes) / \(pomodoro.settings.shortBreakMinutes) / \(pomodoro.settings.longBreakMinutes)")
                    .font(.system(size: 12)).monospacedDigit()
                Image(systemName: "slider.horizontal.3").font(.system(size: 11))
            }
            .foregroundStyle(theme.palette.textSecondary.color)
        }
        .menuStyle(.button)
        .buttonStyle(.plain)
        .menuIndicator(.hidden)
        .fixedSize()
        .disabled(!pomodoro.state.isIdle)
        .help("Durées du Pomodoro (modifiables quand le minuteur est arrêté)")
    }
}

enum PomodoroFormat {
    static func clock(_ seconds: TimeInterval) -> String {
        let total = Int(seconds.rounded(.up))
        return String(format: "%02d:%02d", total / 60, total % 60)
    }
}

// MARK: - XP du jour

private struct XPTodayCard: View {
    @Environment(\.theme) private var theme
    @Environment(GameCenter.self) private var game

    var body: some View {
        let s = game.summary
        Card {
            VStack(alignment: .leading, spacing: 14) {
                CardHeader(title: "XP du jour", count: "+\(s.todayXP) XP")
                if s.todayBySource.isEmpty {
                    EmptyHint(text: "Coche une règle, une habitude ou termine un Focus pour gagner tes premiers XP du jour.")
                } else {
                    VStack(spacing: 8) {
                        ForEach(XPSource.allCases.filter { s.todayBySource[$0] != nil }) { source in
                            HStack(spacing: 10) {
                                Image(systemName: source.icon)
                                    .font(.system(size: 12))
                                    .frame(width: 18)
                                    .foregroundStyle(theme.palette.special.color)
                                Text(source.label).font(.system(size: 13))
                                Spacer()
                                Text("+\(s.todayBySource[source] ?? 0)")
                                    .font(.system(size: 13, weight: .semibold))
                                    .monospacedDigit()
                            }
                        }
                    }
                }
                WeekXPBars(values: s.last7Days)
            }
        }
    }
}

/// Petites barres des 7 derniers jours.
private struct WeekXPBars: View {
    @Environment(\.theme) private var theme
    var values: [Int]

    var body: some View {
        let peak = max(values.max() ?? 0, 1)
        let today = Date.now.startOfDay
        VStack(alignment: .leading, spacing: 6) {
            SecondaryText("7 derniers jours · \(values.reduce(0, +)) XP", size: 11)
            HStack(alignment: .bottom, spacing: 6) {
                ForEach(values.indices, id: \.self) { i in
                    let day = today.adding(days: i - (values.count - 1))
                    VStack(spacing: 4) {
                        RoundedRectangle(cornerRadius: 3, style: .continuous)
                            .fill(i == values.count - 1 ? theme.palette.special.color : theme.palette.special.opacity(0.35).color)
                            .frame(height: max(3, 54 * CGFloat(values[i]) / CGFloat(peak)))
                        Text(String(day.weekdayShort.prefix(1)))
                            .font(.system(size: 10))
                            .foregroundStyle(theme.palette.textSecondary.color)
                    }
                    .frame(maxWidth: .infinity)
                    .help("\(day.dayMonthShort) : \(values[i]) XP")
                }
            }
            .frame(height: 72, alignment: .bottom)
        }
    }
}

// MARK: - Titres

private struct TitlesCard: View {
    @Environment(\.theme) private var theme
    @Environment(GameCenter.self) private var game

    var body: some View {
        let level = game.summary.level
        let current = LevelSystem.titles.last { $0.level <= level }?.level
        Card {
            VStack(alignment: .leading, spacing: 12) {
                CardHeader(title: "Titres", count: "\(LevelSystem.titles.filter { $0.level <= level }.count)/\(LevelSystem.titles.count)")
                VStack(spacing: 7) {
                    ForEach(LevelSystem.titles, id: \.level) { item in
                        let unlocked = item.level <= level
                        HStack(spacing: 10) {
                            Image(systemName: unlocked ? (item.level == current ? "rosette" : "checkmark.seal.fill") : "lock.fill")
                                .font(.system(size: 11))
                                .frame(width: 16)
                                .foregroundStyle(unlocked ? theme.palette.special.color : theme.palette.textSecondary.opacity(0.6).color)
                            Text(item.title)
                                .font(.system(size: 13, weight: item.level == current ? .semibold : .regular))
                                .foregroundStyle(unlocked ? theme.palette.textPrimary.color : theme.palette.textSecondary.color)
                            Spacer()
                            Text("niv. \(item.level)")
                                .font(.system(size: 11))
                                .monospacedDigit()
                                .foregroundStyle(theme.palette.textSecondary.color)
                        }
                    }
                }
            }
        }
    }
}

// MARK: - Thèmes bonus

private struct BonusThemesCard: View {
    @Environment(\.theme) private var theme
    @Environment(GameCenter.self) private var game
    @AppStorage(ThemePrefs.mode) private var modeRaw = ThemeMode.fixed.rawValue
    @AppStorage(ThemePrefs.fixed) private var fixedID = AppTheme.cremeID.uuidString

    var body: some View {
        let level = game.summary.level
        Card {
            VStack(alignment: .leading, spacing: 12) {
                CardHeader(title: "Thèmes bonus", count: "\(AppTheme.bonus.filter { !$0.isLocked(at: level) }.count)/\(AppTheme.bonus.count)")
                SecondaryText("Débloqués en montant de niveau, en plus des thèmes de base.", size: 12)
                VStack(spacing: 8) {
                    ForEach(AppTheme.bonus) { item in
                        let locked = item.isLocked(at: level)
                        let applied = !locked && theme.id == item.id
                        HStack(spacing: 12) {
                            ThemeSwatch(theme: item, height: 40)
                                .frame(width: 60)
                                .overlay {
                                    if locked {
                                        RoundedRectangle(cornerRadius: 10, style: .continuous).fill(.black.opacity(0.35))
                                        Image(systemName: "lock.fill").font(.system(size: 12)).foregroundStyle(.white)
                                    }
                                }
                            VStack(alignment: .leading, spacing: 2) {
                                Text(item.name).font(.system(size: 14, weight: .medium))
                                SecondaryText(locked ? "Niveau \(item.requiredLevel ?? 0)" : (item.isDark ? "Sombre" : "Clair"), size: 11)
                            }
                            Spacer()
                            if applied {
                                Image(systemName: "checkmark.circle.fill").foregroundStyle(theme.palette.success.color)
                            } else if !locked {
                                Button("Appliquer") {
                                    fixedID = item.id.uuidString
                                    modeRaw = ThemeMode.fixed.rawValue
                                }
                                .buttonStyle(SoftButtonStyle())
                            }
                        }
                        .opacity(locked ? 0.75 : 1)
                    }
                }
            }
        }
    }
}

// MARK: - Évolution du cerveau

private struct EvolutionCard: View {
    @Environment(\.theme) private var theme
    @Environment(GameCenter.self) private var game

    var body: some View {
        let s = game.summary
        Card {
            VStack(alignment: .leading, spacing: 14) {
                CardHeader(title: "Évolution du cerveau")
                HStack(alignment: .top, spacing: 4) {
                    ForEach(AvatarStage.allCases, id: \.self) { stage in
                        let reached = stage <= s.stage
                        VStack(spacing: 6) {
                            BrainAvatar(stage: stage, mood: reached ? .good : .tired, size: 52, animated: false)
                                .opacity(reached ? 1 : 0.35)
                                .grayscale(reached ? 0 : 0.8)
                            Text(stage.label)
                                .font(.system(size: 11, weight: stage == s.stage ? .semibold : .regular))
                            SecondaryText("niv. \(stage.firstLevel)", size: 10)
                        }
                        .frame(maxWidth: .infinity)
                    }
                }
                SecondaryText("Son expression suit ta régularité : rayonnant quand tu tiens tes règles, fatigué ou épuisé quand elles sont manquées plusieurs jours.", size: 12)
            }
        }
    }
}

// MARK: - Barème

private struct XPRulesCard: View {
    @Environment(\.theme) private var theme

    var body: some View {
        Card {
            VStack(alignment: .leading, spacing: 12) {
                CardHeader(title: "Comment gagner de l'XP")
                VStack(spacing: 7) {
                    ForEach(XPRules.table, id: \.label) { row in
                        HStack {
                            Text(row.label).font(.system(size: 13))
                            Spacer(minLength: 8)
                            Text(row.xp)
                                .font(.system(size: 12, weight: .semibold))
                                .monospacedDigit()
                                .foregroundStyle(theme.palette.special.color)
                        }
                    }
                }
                SecondaryText("Niveau suivant : 100 XP de plus à chaque fois (niv. 2 = 100 XP, niv. 5 = 1 000, niv. 10 = 4 500).", size: 11)
            }
        }
    }
}
