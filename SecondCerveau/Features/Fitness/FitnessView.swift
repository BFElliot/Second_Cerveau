import SwiftData
import SwiftUI

/// Onglet Sport : planning avec jours de repos, modèles de séance, historique et suivi (statistiques, pas).
struct FitnessView: View {
    enum Section: String, CaseIterable, Hashable {
        case planning, templates, history, stats

        var label: String {
            switch self {
            case .planning: "Planning"
            case .templates: "Modèles"
            case .history: "Historique"
            case .stats: "Suivi"
            }
        }
    }

    @Environment(\.modelContext) private var context
    @Environment(\.isCompactLayout) private var compact
    @Query(sort: \WorkoutSession.day) private var sessions: [WorkoutSession]
    @Query(sort: \WorkoutTemplate.name) private var templates: [WorkoutTemplate]
    @Query(sort: \FitnessSettings.createdAt) private var settingsRecords: [FitnessSettings]
    @Query private var restExceptions: [RestDayException]
    @Query(sort: \StepLog.day) private var stepLogs: [StepLog]
    @State private var section = Section.planning
    @State private var week = Date.now.startOfWeek
    @State private var openSession: WorkoutSession?
    @State private var editingSettings = false
    @State private var enteringSteps = false
    @State private var planning: PlanRequest?

    private var settings: FitnessSettings? { settingsRecords.first }
    private var restMask: Int { settings?.restWeekdaysMask ?? 1 }
    private var weeklyGoal: Int { settings?.weeklyGoal ?? 3 }
    private var stepGoal: Int { settings?.stepGoal ?? 10_000 }

    /// Séances faites, de la plus récente à la plus ancienne.
    private var doneSessions: [WorkoutSession] {
        sessions.filter { $0.status == .done }.sorted { ($0.day, $0.completedAt ?? $0.day) > ($1.day, $1.completedAt ?? $1.day) }
    }

    private func isRest(_ day: Date) -> Bool {
        FitnessTracker.isRestDay(day, restMask: restMask, exceptions: restExceptions.map { ($0.day, $0.isRest) })
    }

    var body: some View {
        PageScroll {
            header
            switch section {
            case .planning:
                FitnessHero(sessions: sessions, weeklyGoal: weeklyGoal, stepGoal: stepGoal,
                            todaySteps: stepLogs.first { $0.day.isToday }?.steps ?? 0,
                            isRestToday: isRest(.now),
                            onOpen: { openSession = $0 }, onSteps: { enteringSteps = true })
                PlanningSection(week: week, sessions: sessions.filter { $0.day >= week && $0.day < week.adding(days: 7) },
                                templates: templates, isRest: isRest,
                                onOpen: { openSession = $0 },
                                onPlan: { planning = PlanRequest(template: $0) },
                                onCreate: create,
                                onToggleRest: toggleRest)
            case .templates:
                TemplatesSection(templates: templates, sessions: sessions,
                                 onStart: { template in create(template: template, day: .now, free: true) },
                                 onPlan: { planning = PlanRequest(template: $0) })
            case .history:
                HistorySection(sessions: sessions, templates: templates,
                               onOpen: { openSession = $0 },
                               onCreate: { template in create(template: template, day: .now, free: true) })
            case .stats:
                FitnessStatsSection(sessions: sessions, stepLogs: stepLogs, weeklyGoal: weeklyGoal, stepGoal: stepGoal,
                                    onSteps: { enteringSteps = true })
            }
        }
        .sheet(item: $openSession) { session in
            ThemeHost { WorkoutSessionSheet(session: session, history: doneSessions) }
        }
        .sheet(item: $planning) { request in
            ThemeHost {
                PlanWorkoutSheet(templates: templates, existing: sessions, restMask: restMask,
                                 startWeek: week, template: request.template ?? templates.first)
            }
        }
        .sheet(isPresented: $editingSettings) {
            if let settings { ThemeHost { FitnessSettingsSheet(settings: settings) } }
        }
        .sheet(isPresented: $enteringSteps) {
            ThemeHost { StepsEntrySheet(logs: stepLogs, goal: stepGoal) }
        }
        .onAppear {
            if settingsRecords.isEmpty { context.insert(FitnessSettings()) }
            applyLaunchArguments()
        }
    }

    @ViewBuilder
    private var header: some View {
        let pills = SegmentedPills(options: Section.allCases.map { ($0, $0.label) }, selection: $section)
        let navigator = DateNavigator(title: DateRange.week(week), titleSize: compact ? 16 : 20,
                                      onPrevious: { withAnimation(.snappy) { week = week.adding(days: -7) } },
                                      onNext: { withAnimation(.snappy) { week = week.adding(days: 7) } },
                                      todayLabel: week.isSameDay(as: Date.now.startOfWeek) ? nil : "Cette semaine",
                                      onToday: { withAnimation(.snappy) { week = Date.now.startOfWeek } })
        let gear = Button("Réglages", systemImage: "gearshape") { editingSettings = true }
            .buttonStyle(SoftButtonStyle())
        if compact {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    ScrollView(.horizontal) { pills }.scrollIndicators(.hidden)
                    gear.labelStyle(.iconOnly)
                }
                if section == .planning { navigator }
            }
        } else {
            HStack(spacing: 16) {
                pills
                if section == .planning { navigator }
                Spacer(minLength: 0)
                gear
            }
        }
    }

    // MARK: Actions

    private func create(template: WorkoutTemplate?, day: Date, free: Bool) {
        let session = WorkoutSession(title: template?.name ?? "Séance libre", day: day, template: template, isFree: free)
        context.insert(session)
        session.materializeExercises(in: context)
        openSession = session
    }

    private func toggleRest(_ day: Date) {
        let next = !isRest(day)
        restExceptions.filter { $0.day.isSameDay(as: day) }.forEach(context.delete)
        if next != WeekdayMask.contains(restMask, weekday: day.weekday) {
            context.insert(RestDayException(day: day, isRest: next))
        }
    }

    /// Arguments de test : `-section planning|templates|history|stats`, `-sheet session|template|plan|steps`.
    private func applyLaunchArguments() {
        if let raw = LaunchArgs.value(after: "-section"), let s = Section(rawValue: raw) { section = s }
        switch LaunchArgs.value(after: "-sheet") {
        case "session":
            openSession = sessions.first { $0.day.isToday } ?? sessions.last
        case "running":
            if let session = sessions.first(where: { $0.day.isToday }) {
                session.materializeExercises(in: context)
                session.start(at: .now.addingTimeInterval(-1_460))
                for set in session.sortedExercises.first?.sortedSets.prefix(2) ?? [] { set.isDone = true }
                openSession = session
            }
        case "plan": planning = PlanRequest(template: templates.first)
        case "steps": enteringSteps = true
        default: break
        }
    }
}

struct PlanRequest: Identifiable {
    var id = UUID()
    var template: WorkoutTemplate?
}

// MARK: - En-tête : semaine, pas, prochaine séance

private struct FitnessHero: View {
    @Environment(\.theme) private var theme
    @Environment(\.isCompactLayout) private var compact
    var sessions: [WorkoutSession]
    var weeklyGoal: Int
    var stepGoal: Int
    var todaySteps: Int
    var isRestToday: Bool
    var onOpen: (WorkoutSession) -> Void
    var onSteps: () -> Void

    var body: some View {
        let doneDays = sessions.filter { $0.status == .done }.map(\.day)
        let thisWeek = FitnessTracker.weeklyCounts(doneDays: doneDays, weeks: 1).first ?? 0
        let streak = FitnessTracker.weekStreak(doneDays: doneDays, goal: weeklyGoal)
        Card(padding: compact ? 18 : 22) {
            AdaptiveColumns(spacing: compact ? 16 : 24) {
                goalBlock(done: thisWeek, streak: streak)
                    .frame(maxWidth: .infinity, alignment: .leading)
                stepsBlock
                    .frame(maxWidth: .infinity, alignment: .leading)
                nextBlock
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    private func goalBlock(done: Int, streak: Int) -> some View {
        HStack(spacing: 14) {
            ProgressRing(progress: Double(done) / Double(max(weeklyGoal, 1)), size: 64, lineWidth: 6,
                         tint: theme.palette.progress.color) {
                Text("\(done)/\(weeklyGoal)").font(.system(size: 16, weight: .bold)).monospacedDigit()
            }
            VStack(alignment: .leading, spacing: 3) {
                SecondaryText("Cette semaine", size: 12)
                Text(done >= weeklyGoal ? "Objectif atteint" : "\(weeklyGoal - done) séance\(weeklyGoal - done > 1 ? "s" : "") à faire")
                    .font(.system(size: 17, weight: .semibold))
                SecondaryText(streak > 0 ? "Série : \(streak) semaine\(streak > 1 ? "s" : "") d'affilée" : "Objectif : \(weeklyGoal) par semaine", size: 11)
            }
        }
    }

    private var stepsBlock: some View {
        HStack(spacing: 14) {
            ProgressRing(progress: Double(todaySteps) / Double(max(stepGoal, 1)), size: 64, lineWidth: 6,
                         tint: theme.palette.success.color) {
                Image(systemName: "figure.walk").font(.system(size: 20, weight: .semibold))
            }
            VStack(alignment: .leading, spacing: 3) {
                SecondaryText("Pas aujourd'hui", size: 12)
                Text(ExerciseFormat.steps(todaySteps)).font(.system(size: 17, weight: .semibold)).monospacedDigit()
                HStack(spacing: 6) {
                    SecondaryText("sur \(ExerciseFormat.steps(stepGoal))", size: 11)
                    Button("Saisir", action: onSteps).buttonStyle(SoftButtonStyle())
                }
            }
        }
    }

    @ViewBuilder
    private var nextBlock: some View {
        let today = Date.now.startOfDay
        let upcoming = sessions.filter { $0.day >= today && $0.status != .done }
            .sorted { $0.day < $1.day }
        let next = upcoming.first { $0.status == .inProgress } ?? upcoming.first
        HStack(spacing: 14) {
            Image(systemName: next == nil && isRestToday ? "bed.double" : "dumbbell")
                .font(.system(size: 22))
                .foregroundStyle(theme.palette.accent.color)
                .frame(width: 64, height: 64)
                .background(Circle().fill(theme.palette.field.color))
            VStack(alignment: .leading, spacing: 3) {
                if let next {
                    SecondaryText(next.day.isToday ? "Aujourd'hui" : next.day.longDayTitle, size: 12)
                    Text(next.title).font(.system(size: 17, weight: .semibold)).lineLimit(1)
                    Button(next.status == .inProgress ? "Reprendre" : (next.day.isToday ? "Commencer" : "Voir"),
                           systemImage: "play.fill") { onOpen(next) }
                        .buttonStyle(SoftButtonStyle())
                } else {
                    SecondaryText("Prochaine séance", size: 12)
                    Text(isRestToday ? "Jour de repos" : "Rien de prévu").font(.system(size: 17, weight: .semibold))
                    SecondaryText("Planifie une séance depuis un modèle.", size: 11)
                }
            }
        }
    }
}

// MARK: - Planning

private struct PlanningSection: View {
    @Environment(\.isCompactLayout) private var compact
    var week: Date
    var sessions: [WorkoutSession]
    var templates: [WorkoutTemplate]
    var isRest: (Date) -> Bool
    var onOpen: (WorkoutSession) -> Void
    var onPlan: (WorkoutTemplate?) -> Void
    var onCreate: (WorkoutTemplate?, Date, Bool) -> Void
    var onToggleRest: (Date) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 10) {
                SecondaryText("Planifie tes modèles sur les jours voulus. Touche une séance pour la commencer et saisir tes performances. Une séance prévue qui n'est pas validée passe en « non effectuée » le lendemain.", size: 12)
                Spacer(minLength: 8)
                Button("Planifier", systemImage: "calendar.badge.plus") { onPlan(nil) }
                    .buttonStyle(SoftButtonStyle())
                    .fixedSize()
            }
            LazyVGrid(columns: compact ? [GridItem(.flexible())] : [GridItem(.adaptive(minimum: 250), spacing: 16, alignment: .top)],
                      alignment: .leading, spacing: 16) {
                ForEach(week.weekDays, id: \.self) { day in
                    DayWorkoutCard(day: day, sessions: sessions.filter { $0.day.isSameDay(as: day) },
                                   isRest: isRest(day), templates: templates, onOpen: onOpen,
                                   onCreate: { template, free in onCreate(template, day, free) },
                                   onToggleRest: { onToggleRest(day) })
                }
            }
        }
    }
}

private struct DayWorkoutCard: View {
    @Environment(\.theme) private var theme
    @Environment(\.modelContext) private var context
    var day: Date
    var sessions: [WorkoutSession]
    var isRest: Bool
    var templates: [WorkoutTemplate]
    var onOpen: (WorkoutSession) -> Void
    var onCreate: (WorkoutTemplate?, Bool) -> Void
    var onToggleRest: () -> Void

    var body: some View {
        Card(padding: 14) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 8) {
                    Text(day.shortDayTitle)
                        .font(.system(size: 15, weight: day.isToday ? .bold : .semibold))
                    if day.isToday {
                        Text("Aujourd'hui")
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundStyle(theme.palette.onAccent.color)
                            .padding(.horizontal, 7).padding(.vertical, 3)
                            .background(Capsule().fill(theme.palette.accent.color))
                    }
                    Spacer(minLength: 4)
                    if isRest {
                        Label("Repos", systemImage: "bed.double.fill")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(theme.palette.special.color)
                    }
                    addMenu
                }
                ForEach(sessions.sorted { $0.createdAt < $1.createdAt }) { session in
                    SessionRow(session: session) { onOpen(session) }
                }
                if sessions.isEmpty {
                    if isRest {
                        HStack(spacing: 8) {
                            Image(systemName: "moon.zzz").foregroundStyle(theme.palette.special.color)
                            SecondaryText("Jour de repos : récupération.", size: 12)
                        }
                        .padding(.vertical, 6)
                    } else {
                        EmptyHint(text: "Rien de prévu.")
                    }
                }
            }
        }
        .background {
            if isRest && sessions.isEmpty {
                RoundedRectangle(cornerRadius: theme.cornerRadius, style: .continuous)
                    .fill(theme.palette.special.color.opacity(0.06))
            }
        }
    }

    private var addMenu: some View {
        Menu {
            if !templates.isEmpty {
                Section("Planifier un modèle") {
                    ForEach(templates) { template in
                        Button(template.name) { plan(template) }
                    }
                }
            }
            Button("Séance libre (vierge)", systemImage: "square.and.pencil") { onCreate(nil, true) }
            Divider()
            Button(isRest ? "Ce n'est plus un jour de repos" : "Marquer comme jour de repos",
                   systemImage: isRest ? "figure.run" : "bed.double", action: onToggleRest)
        } label: {
            Image(systemName: "plus")
                .font(.system(size: 11, weight: .bold))
                .foregroundStyle(theme.palette.onAccent.color)
                .frame(width: 24, height: 24)
                .background(Circle().fill(theme.palette.accent.color))
        }
        .menuStyle(.button)
        .buttonStyle(.plain)
        .menuIndicator(.hidden)
        .fixedSize()
        .accessibilityLabel("Ajouter au \(day.shortDayTitle)")
    }

    /// Une séance planifiée attend le jour J ; un jour passé, elle est ajoutée comme séance libre à saisir.
    private func plan(_ template: WorkoutTemplate) {
        if day < Date.now.startOfDay {
            onCreate(template, true)
        } else {
            context.insert(WorkoutSession(title: template.name, day: day, template: template))
        }
    }
}

/// Ligne d'une séance : couleur, nom, détail, état.
struct SessionRow: View {
    @Environment(\.theme) private var theme
    var session: WorkoutSession
    var showsDay = false
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                RoundedRectangle(cornerRadius: 2)
                    .fill(session.color.color(in: theme.palette).color)
                    .frame(width: 4, height: 34)
                VStack(alignment: .leading, spacing: 2) {
                    Text(session.title)
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(theme.palette.textPrimary.color)
                        .strikethrough(session.state() == .missed, color: theme.palette.textSecondary.color)
                        .lineLimit(1)
                    SecondaryText(detail, size: 11).lineLimit(1)
                }
                Spacer(minLength: 6)
                WorkoutStateChip(state: session.state())
            }
            .padding(8)
            .background(RoundedRectangle(cornerRadius: theme.innerRadius, style: .continuous).fill(theme.palette.field.color))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private var detail: String {
        var parts: [String] = []
        if showsDay { parts.append(session.day.shortDayTitle) }
        switch session.status {
        case .done:
            parts.append(FitnessTracker.duration(session.durationSeconds))
            parts.append(ExerciseFormat.plural(session.doneSets.count, "série"))
            if session.volume > 0 { parts.append(ExerciseFormat.tonnage(session.volume)) }
        case .inProgress:
            parts.append(FitnessTracker.duration(session.elapsed()))
            parts.append(ExerciseFormat.plural(session.doneSets.count, "série"))
        case .planned:
            parts.append(ExerciseFormat.plural(session.exerciseCount, "exercice"))
            if let minutes = session.template?.estimatedMinutes { parts.append("≈ \(minutes) min") }
        }
        if session.isFree { parts.append("libre") }
        return parts.joined(separator: " · ")
    }
}

// MARK: - Modèles

private struct TemplatesSection: View {
    @Environment(\.isCompactLayout) private var compact
    var templates: [WorkoutTemplate]
    var sessions: [WorkoutSession]
    var onStart: (WorkoutTemplate) -> Void
    var onPlan: (WorkoutTemplate) -> Void
    @State private var creating = false
    @State private var editing: WorkoutTemplate?

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 10) {
                SecondaryText("Tes séances types : exercices, séries, répétitions, charge ou durée. Planifie-les ou lance-les tout de suite.", size: 12)
                Spacer(minLength: 8)
                Button("Nouveau modèle", systemImage: "plus") { creating = true }
                    .buttonStyle(SoftButtonStyle())
                    .fixedSize()
            }
            if templates.isEmpty {
                Card { EmptyHint(text: "Aucun modèle. Crée ta première séance type (ex. : Haut du corps, Cardio).") }
            }
            LazyVGrid(columns: compact ? [GridItem(.flexible())] : [GridItem(.adaptive(minimum: 320), spacing: 16, alignment: .top)],
                      alignment: .leading, spacing: 16) {
                ForEach(templates) { template in
                    TemplateCard(template: template,
                                 doneCount: sessions.filter { $0.template?.id == template.id && $0.status == .done }.count,
                                 onStart: { onStart(template) }, onPlan: { onPlan(template) },
                                 onEdit: { editing = template })
                }
            }
        }
        .sheet(isPresented: $creating) { ThemeHost { WorkoutTemplateEditor(template: nil) } }
        .sheet(item: $editing) { template in ThemeHost { WorkoutTemplateEditor(template: template) } }
        .onAppear {
            if LaunchArgs.value(after: "-sheet") == "template" { editing = templates.first }
        }
    }
}

private struct TemplateCard: View {
    @Environment(\.theme) private var theme
    @Environment(\.modelContext) private var context
    var template: WorkoutTemplate
    var doneCount: Int
    var onStart: () -> Void
    var onPlan: () -> Void
    var onEdit: () -> Void

    var body: some View {
        Card(padding: 16) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 8) {
                    Circle().fill(template.color.color(in: theme.palette).color).frame(width: 10, height: 10)
                    Text(template.name).font(.system(size: 17, weight: .semibold))
                    Spacer(minLength: 4)
                    RowMenu {
                        Button("Modifier", systemImage: "pencil", action: onEdit)
                        Button("Dupliquer", systemImage: "doc.on.doc", action: duplicate)
                        Button("Supprimer", systemImage: "trash", role: .destructive) { context.delete(template) }
                    }
                }
                SecondaryText(meta, size: 11)
                VStack(alignment: .leading, spacing: 6) {
                    ForEach(template.sortedExercises) { exercise in
                        HStack {
                            Text(exercise.name).font(.system(size: 13))
                            Spacer(minLength: 6)
                            SecondaryText(exercise.summary, size: 12).monospacedDigit()
                        }
                    }
                }
                if !template.notes.isEmpty { SecondaryText(template.notes, size: 11) }
                HStack(spacing: 8) {
                    Button("Démarrer", systemImage: "play.fill", action: onStart)
                        .buttonStyle(PrimaryButtonStyle(fullWidth: false))
                    Button("Planifier", systemImage: "calendar.badge.plus", action: onPlan)
                        .buttonStyle(SoftButtonStyle())
                }
            }
        }
    }

    private var meta: String {
        let count = template.exercises?.count ?? 0
        var parts = ["\(count) exercice\(count > 1 ? "s" : "")", "≈ \(template.estimatedMinutes) min"]
        parts.append(doneCount == 0 ? "jamais faite" : "faite \(doneCount) fois")
        return parts.joined(separator: " · ")
    }

    private func duplicate() {
        let copy = WorkoutTemplate(name: "\(template.name) (copie)", color: template.color)
        copy.notes = template.notes
        context.insert(copy)
        for e in template.sortedExercises {
            let c = TemplateExercise(name: e.name, mode: e.mode, sets: e.sets, reps: e.reps, weight: e.weight,
                                     seconds: e.seconds, restSeconds: e.restSeconds, order: e.order)
            c.template = copy
            context.insert(c)
        }
    }
}

// MARK: - Historique

private struct HistorySection: View {
    enum Filter: String, CaseIterable, Hashable {
        case all, done, missed, free
        var label: String {
            switch self {
            case .all: "Toutes"
            case .done: "Faites"
            case .missed: "Non effectuées"
            case .free: "Libres"
            }
        }
    }

    @Environment(\.isCompactLayout) private var compact
    var sessions: [WorkoutSession]
    var templates: [WorkoutTemplate]
    var onOpen: (WorkoutSession) -> Void
    var onCreate: (WorkoutTemplate?) -> Void
    @State private var filter = Filter.all

    /// Séances passées : faites, en cours ou non effectuées.
    private var past: [WorkoutSession] {
        sessions.filter { $0.state() != .planned }
            .filter { session in
                switch filter {
                case .all: true
                case .done: session.status == .done
                case .missed: session.state() == .missed
                case .free: session.isFree
                }
            }
            .sorted { $0.day > $1.day }
    }

    var body: some View {
        let groups = Dictionary(grouping: past) { $0.day.startOfMonth }
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 10) {
                ScrollView(.horizontal) {
                    SegmentedPills(options: Filter.allCases.map { ($0, $0.label) }, selection: $filter)
                }
                .scrollIndicators(.hidden)
                Spacer(minLength: 8)
                Menu {
                    Button("Partir de zéro", systemImage: "square.and.pencil") { onCreate(nil) }
                    if !templates.isEmpty {
                        Section("Depuis un modèle") {
                            ForEach(templates) { template in Button(template.name) { onCreate(template) } }
                        }
                    }
                } label: {
                    Label(compact ? "Séance libre" : "Ajouter une séance libre", systemImage: "plus")
                }
                .menuStyle(.button)
                .buttonStyle(SoftButtonStyle())
                .fixedSize()
            }
            if past.isEmpty {
                Card { EmptyHint(text: "Aucune séance passée pour l'instant.") }
            }
            ForEach(groups.keys.sorted(by: >), id: \.self) { month in
                let items = groups[month] ?? []
                Card(padding: 16) {
                    VStack(alignment: .leading, spacing: 10) {
                        CardHeader(title: month.monthYearTitle, count: monthSummary(items))
                        ForEach(items) { session in
                            HistoryRow(session: session) { onOpen(session) }
                        }
                    }
                }
            }
        }
    }

    private func monthSummary(_ items: [WorkoutSession]) -> String {
        let done = items.filter { $0.status == .done }
        let missed = items.filter { $0.state() == .missed }.count
        let minutes = done.reduce(0) { $0 + $1.durationSeconds }
        var parts = ["\(done.count) faite\(done.count > 1 ? "s" : "")"]
        if missed > 0 { parts.append("\(missed) manquée\(missed > 1 ? "s" : "")") }
        if minutes > 0 { parts.append(FitnessTracker.duration(minutes)) }
        return parts.joined(separator: " · ")
    }
}

private struct HistoryRow: View {
    @Environment(\.theme) private var theme
    var session: WorkoutSession
    var action: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            VStack(spacing: 0) {
                Text("\(session.day.dayNumber)").font(.system(size: 17, weight: .semibold)).monospacedDigit()
                SecondaryText(session.day.weekdayShort, size: 10)
            }
            .frame(width: 36)
            SessionRow(session: session, action: action)
        }
    }
}
