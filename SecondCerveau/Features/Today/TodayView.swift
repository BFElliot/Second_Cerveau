import SwiftData
import SwiftUI

/// Onglet Aujourd'hui : le tableau de bord de la journée.
struct TodayView: View {
    @Environment(\.theme) private var theme
    @Environment(\.isCompactLayout) private var compact
    @Environment(\.modelContext) private var context
    @Query(sort: \TaskItem.createdAt) private var tasks: [TaskItem]
    @Query(sort: \RoutineItem.order) private var routines: [RoutineItem]
    @Query private var dayLogs: [DayLog]
    @Query(sort: \DailyRule.order) private var rules: [DailyRule]
    @State private var day = Date.now.startOfDay

    var body: some View {
        let stats = DayStats(day: day, tasks: tasks, routines: routines, rules: rules)
        PageScroll {
            HeroCard(day: day, stats: stats, log: dayLogs.first { $0.day.isSameDay(as: day) })

            DateNavigator(title: DateRange.week(day), titleSize: 14,
                          onPrevious: { withAnimation(.snappy) { day = day.adding(days: -7) } },
                          onNext: { withAnimation(.snappy) { day = day.adding(days: 7) } },
                          todayLabel: "Aujourd'hui",
                          onToday: { withAnimation(.snappy) { day = Date.now.startOfDay } })
            WeekStrip(selectedDay: $day,
                      progress: { DayStats(day: $0, tasks: tasks, routines: routines, rules: rules).overall },
                      caption: { d in dayLogs.first { $0.day.isSameDay(as: d) }?.label })

            if routines.isEmpty && tasks.isEmpty && rules.isEmpty {
                EmptyDayCard()
            }

            AdaptiveColumns {
                WorkSummaryCard(day: day, tasks: stats.dayTasks)
                RulesTodayCard(day: day, rules: rules)
                UpcomingCard()
            }

            AdaptiveColumns {
                RoutineCard(kind: .schedule, title: day.isToday ? "Programme du jour" : "Programme · \(day.weekdayName)",
                            day: day, items: routines.filter { $0.kind == .schedule })
                VStack(spacing: 16) {
                    RoutineCard(kind: .tracker, title: "Suivis", day: day,
                                items: routines.filter { $0.kind == .tracker })
                    DayLogCard(day: day, log: dayLogs.first { $0.day.isSameDay(as: day) })
                }
                VStack(spacing: 16) {
                    RemindersCard()
                    RoutineCard(kind: .habit, title: "Habitudes", day: day,
                                items: routines.filter { $0.kind == .habit })
                }
            }
            FooterHint()
        }
    }
}

// MARK: - Calculs

/// Progression d'une journée, par catégorie.
struct DayStats {
    struct Part {
        var done: Int
        var total: Int
        var ratio: Double { total == 0 ? 0 : Double(done) / Double(total) }
    }

    var dayTasks: [TaskItem]
    var work: Part
    var schedule: Part
    var trackers: Part
    var habits: Part
    var rules: Part

    init(day: Date, tasks: [TaskItem], routines: [RoutineItem], rules: [DailyRule] = []) {
        dayTasks = tasks.filter { $0.day?.isSameDay(as: day) == true }
        work = Part(done: dayTasks.filter(\.isDone).count, total: dayTasks.count)
        func part(_ kind: RoutineKind) -> Part {
            let items = routines.filter { $0.kind == kind && $0.applies(on: day) }
            return Part(done: items.filter { $0.isDone(on: day) }.count, total: items.count)
        }
        schedule = part(.schedule)
        trackers = part(.tracker)
        habits = part(.habit)
        let result = RuleTracker(rules: rules.map(\.snapshot)).result(on: day)
        self.rules = Part(done: result.done, total: result.total)
    }

    var parts: [Part] { [work, schedule, trackers, habits, rules] }
    var done: Int { parts.map(\.done).reduce(0, +) }
    var total: Int { parts.map(\.total).reduce(0, +) }
    /// `nil` quand rien n'est prévu ce jour-là.
    var overall: Double? { total == 0 ? nil : Double(done) / Double(total) }
}

// MARK: - Héros

private struct HeroCard: View {
    @Environment(\.theme) private var theme
    @Environment(\.isCompactLayout) private var compact
    @Environment(\.modelContext) private var context
    var day: Date
    var stats: DayStats
    var log: DayLog?
    @State private var editingLabel = false
    @State private var labelDraft = ""
    @FocusState private var labelFocused: Bool

    var body: some View {
        let p = theme.palette
        let legend: [(String, Color, DayStats.Part)] = [
            ("Programme", p.success.color, stats.schedule),
            ("Habitudes", p.highlight.color, stats.habits),
            ("Travail", p.progress.color, stats.work),
            ("Suivis", p.warning.color, stats.trackers),
            ("Règles", p.special.color, stats.rules),
        ]
        Card(padding: compact ? 20 : 28) {
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .center, spacing: 28) {
                    title
                    Spacer(minLength: 10)
                    PebbleStack(segments: legend.map { PebbleSegment(name: $0.0, color: $0.1, progress: $0.2.ratio) }, width: 130)
                    summary(legend).frame(width: 260)
                }
                VStack(alignment: .leading, spacing: 18) {
                    HStack(alignment: .center) {
                        title
                        Spacer()
                        PebbleStack(segments: legend.map { PebbleSegment(name: $0.0, color: $0.1, progress: $0.2.ratio) }, width: 84)
                    }
                    summary(legend)
                }
            }
        }
    }

    private var title: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(day.weekdayName)
                .font(.system(size: compact ? 30 : 38, weight: .bold))
            HStack(spacing: 4) {
                SecondaryText(day.dayMonthShort, size: 13)
                SecondaryText("·", size: 13)
                if editingLabel {
                    TextField("Type de journée", text: $labelDraft)
                        .textFieldStyle(.plain)
                        .font(.system(size: 13))
                        .focused($labelFocused)
                        .onSubmit(commitLabel)
                        .frame(maxWidth: 180)
                } else {
                    Button {
                        labelDraft = log?.label ?? ""
                        editingLabel = true
                        labelFocused = true
                    } label: {
                        SecondaryText(log?.label.isEmpty == false ? log!.label : "Nommer la journée", size: 13)
                            .underline(log?.label.isEmpty != false, pattern: .dot)
                    }
                    .buttonStyle(.plain)
                }
            }
            LevelChip().padding(.top, 4)
        }
        .onChange(of: labelFocused) { _, focused in if !focused && editingLabel { commitLabel() } }
    }

    private func summary(_ legend: [(String, Color, DayStats.Part)]) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(stats.overall.map { "\(Int(($0 * 100).rounded())) %" } ?? "—")
                .font(.system(size: compact ? 40 : 48, weight: .bold))
                .monospacedDigit()
                .contentTransition(.numericText())
            SecondaryText(stats.total == 0 ? "Rien de prévu" : "\(stats.done) sur \(stats.total) faits · \(stats.total - stats.done) restants", size: 12)
            VStack(spacing: 5) {
                ForEach(legend, id: \.0) { name, color, part in
                    HStack(spacing: 8) {
                        Circle().fill(color).frame(width: 7, height: 7)
                        Text(name).font(.system(size: 12))
                        Spacer()
                        SecondaryText("\(part.done)/\(part.total)", size: 11).monospacedDigit()
                    }
                }
            }
            .padding(.top, 4)
        }
    }

    private func commitLabel() {
        editingLabel = false
        let text = labelDraft.trimmingCharacters(in: .whitespaces)
        if let log {
            log.label = text
        } else if !text.isEmpty {
            let new = DayLog(day: day)
            new.label = text
            context.insert(new)
        }
    }
}

// MARK: - Travail et à venir

private struct WorkSummaryCard: View {
    @Environment(\.openTab) private var openTab
    var day: Date
    var tasks: [TaskItem]

    var body: some View {
        let done = tasks.filter(\.isDone).count
        Card {
            VStack(alignment: .leading, spacing: 10) {
                CardHeader(title: "Travail") {
                    Text(tasks.isEmpty ? "—" : "\(Int(Double(done) / Double(tasks.count) * 100)) %")
                        .font(.system(size: 17, weight: .semibold))
                        .monospacedDigit()
                }
                ProgressBar(progress: tasks.isEmpty ? 0 : Double(done) / Double(tasks.count))
                SecondaryText("\(done) sur \(tasks.count) faites", size: 11)
                if tasks.isEmpty { EmptyHint(text: "Aucune tâche ce jour-là.") }
                ForEach(tasks.sorted { !$0.isDone && $1.isDone }.prefix(5)) { TaskRow(task: $0) }
                Button("Ouvrir →") { openTab(.work) }
                    .buttonStyle(.plain)
                    .font(.system(size: 12))
                    .opacity(0.6)
            }
        }
    }
}

private struct UpcomingCard: View {
    @Environment(\.theme) private var theme
    @Environment(\.openTab) private var openTab
    @Query(sort: \CalendarEvent.start) private var events: [CalendarEvent]

    var body: some View {
        let today = Date.now.startOfDay
        let limit = today.adding(days: 7)
        let upcoming = events.filter { $0.end.startOfDay >= today && $0.start.startOfDay <= limit }.prefix(6)
        Card {
            VStack(alignment: .leading, spacing: 10) {
                CardHeader(title: "À venir") {
                    Button("Calendrier") { openTab(.calendar) }.buttonStyle(SoftButtonStyle())
                }
                if upcoming.isEmpty { EmptyHint(text: "Rien dans les 7 prochains jours.") }
                ForEach(Array(upcoming)) { event in
                    HStack(spacing: 10) {
                        RoundedRectangle(cornerRadius: 2).fill(event.color.color(in: theme.palette).color).frame(width: 3, height: 26)
                        VStack(alignment: .leading, spacing: 1) {
                            Text(event.title).font(.system(size: 13)).lineLimit(1)
                            SecondaryText(event.start.isToday ? "Aujourd'hui" : "\(event.start.weekdayName) \(event.start.dayMonthShort)", size: 11)
                        }
                    }
                }
            }
        }
    }
}

// MARK: - Règles du jour

/// Règles du jour à cocher, avec le suivi des jours respectés.
private struct RulesTodayCard: View {
    @Environment(\.theme) private var theme
    @Environment(\.openTab) private var openTab
    var day: Date
    var rules: [DailyRule]

    var body: some View {
        let tracker = RuleTracker(rules: rules.map(\.snapshot))
        let result = tracker.result(on: day)
        let streak = tracker.currentStreak()
        let total = tracker.respectedDays()
        Card {
            VStack(alignment: .leading, spacing: 10) {
                CardHeader(title: "Règles du jour", count: result.total == 0 ? nil : "\(result.done)/\(result.total)")
                HStack(spacing: 10) {
                    HStack(spacing: 6) {
                        Image(systemName: "flame.fill")
                            .foregroundStyle(streak > 0 ? theme.palette.progress.color : theme.palette.textSecondary.opacity(0.4).color)
                        Text("\(streak)").font(.system(size: 26, weight: .bold)).monospacedDigit()
                        VStack(alignment: .leading, spacing: 0) {
                            Text(streak > 1 ? "jours" : "jour").font(.system(size: 12, weight: .medium))
                            SecondaryText("d'affilée", size: 10)
                        }
                    }
                    Spacer()
                    VStack(alignment: .trailing, spacing: 0) {
                        Text("\(total)").font(.system(size: 18, weight: .semibold)).monospacedDigit()
                        SecondaryText(total > 1 ? "jours respectés" : "jour respecté", size: 10)
                    }
                }
                .padding(10)
                .background(RoundedRectangle(cornerRadius: theme.innerRadius, style: .continuous).fill(theme.palette.field.color))

                if rules.isEmpty {
                    EmptyHint(text: "Définis tes règles journalières (objectifs à respecter chaque jour).")
                    Button("Définir mes règles") { openTab(.rules) }.buttonStyle(SoftButtonStyle())
                } else if result.total == 0 {
                    EmptyHint(text: "Aucune règle ce jour-là.")
                } else {
                    if result.isRespected {
                        Label("Journée respectée", systemImage: "checkmark.seal.fill")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(theme.palette.success.color)
                    }
                    RuleChecklist(day: day, rules: rules.filter { $0.applies(on: day) }, showMenu: false)
                    Button("Ouvrir →") { openTab(.rules) }
                        .buttonStyle(.plain)
                        .font(.system(size: 12))
                        .opacity(0.6)
                }
            }
        }
    }
}

// MARK: - Programme, suivis, habitudes

private struct RoutineCard: View {
    @Environment(\.theme) private var theme
    @Environment(\.modelContext) private var context
    var kind: RoutineKind
    var title: String
    var day: Date
    var items: [RoutineItem]
    @State private var creating = false
    @State private var editing: RoutineItem?

    var body: some View {
        let active = items.filter { $0.applies(on: day) }
            .sorted { ($0.minuteOfDay ?? $0.order, $0.order) < ($1.minuteOfDay ?? $1.order, $1.order) }
        Card {
            VStack(alignment: .leading, spacing: 8) {
                CardHeader(title: title, count: "\(active.filter { $0.isDone(on: day) }.count)/\(active.count)",
                           onAdd: { creating = true })
                if active.isEmpty {
                    EmptyHint(text: emptyText)
                }
                ForEach(active) { item in
                    row(item)
                }
            }
        }
        .sheet(isPresented: $creating) {
            ThemeHost { RoutineItemEditor(kind: kind, item: nil) }
        }
        .sheet(item: $editing) { item in
            ThemeHost { RoutineItemEditor(kind: kind, item: item) }
        }
    }

    private var emptyText: String {
        switch kind {
        case .schedule: "Ajoute les blocs de ta journée type (réveil, sport, travail…)."
        case .tracker: "Ajoute ce que tu veux suivre chaque jour (compléments, lecture…)."
        case .habit: "Ajoute une habitude : sa série sur 7 jours s'affichera ici."
        }
    }

    private func row(_ item: RoutineItem) -> some View {
        let done = item.isDone(on: day)
        return HStack(alignment: kind == .habit ? .top : .center, spacing: 10) {
            CheckButton(state: done ? .done : .todo) { toggle(item) }
            if kind == .schedule, let minute = item.minuteOfDay {
                SecondaryText(ThemeScheduler.clock(minute), size: 12)
                    .monospacedDigit()
                    .frame(width: 42, alignment: .leading)
            }
            VStack(alignment: .leading, spacing: 3) {
                Text(item.title)
                    .font(.system(size: 13))
                    .foregroundStyle(done && kind != .habit ? theme.palette.textSecondary.color : theme.palette.textPrimary.color)
                    .lineLimit(2)
                if !item.subtitle.isEmpty { SecondaryText(item.subtitle, size: 11) }
                if kind == .habit {
                    StreakDots(values: (0..<7).reversed().map { item.isDone(on: day.adding(days: -$0)) })
                }
            }
            Spacer(minLength: 4)
            RowMenu {
                Button("Modifier", systemImage: "pencil") { editing = item }
                Button("Archiver", systemImage: "archivebox") { item.isArchived = true }
                Divider()
                Button("Supprimer", systemImage: "trash", role: .destructive) { context.delete(item) }
            }
        }
        .padding(.vertical, 2)
    }

    private func toggle(_ item: RoutineItem) {
        if let log = (item.logs ?? []).first(where: { $0.day.isSameDay(as: day) }) {
            context.delete(log)
        } else {
            context.insert(RoutineLog(day: day, item: item))
        }
    }
}

/// Eau, humeur, énergie.
private struct DayLogCard: View {
    @Environment(\.theme) private var theme
    @Environment(\.modelContext) private var context
    var day: Date
    var log: DayLog?

    var body: some View {
        Card {
            VStack(alignment: .leading, spacing: 14) {
                VStack(alignment: .leading, spacing: 8) {
                    CardHeader(title: "Eau", count: "\(log?.water ?? 0) sur \(log?.waterGoal ?? 8) verres")
                    HStack(spacing: 4) {
                        ForEach(0..<(log?.waterGoal ?? 8), id: \.self) { i in
                            let filled = i < (log?.water ?? 0)
                            Button {
                                let target = ensureLog()
                                withAnimation(.snappy) { target.water = (target.water == i + 1) ? i : i + 1 }
                            } label: {
                                Image(systemName: filled ? "drop.fill" : "drop")
                                    .font(.system(size: 15))
                                    .foregroundStyle(filled ? theme.palette.info.color : theme.palette.textSecondary.opacity(0.5).color)
                                    .frame(width: 22, height: 24)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                VStack(alignment: .leading, spacing: 8) {
                    CardHeader(title: "Humeur", count: log?.mood.map { DayLog.moods[$0] })
                    FlowLayout(spacing: 5) {
                        ForEach(DayLog.moods.indices, id: \.self) { i in
                            Chip(label: DayLog.moods[i], isSelected: log?.mood == i) {
                                let target = ensureLog()
                                target.mood = target.mood == i ? nil : i
                            }
                        }
                    }
                }
                VStack(alignment: .leading, spacing: 8) {
                    CardHeader(title: "Énergie", count: log?.energy.map { "\($0) sur 5" })
                    HStack(spacing: 6) {
                        ForEach(1...5, id: \.self) { level in
                            let selected = log?.energy == level
                            Button {
                                let target = ensureLog()
                                target.energy = target.energy == level ? nil : level
                            } label: {
                                Text("\(level)")
                                    .font(.system(size: 12, weight: .semibold))
                                    .frame(maxWidth: .infinity, minHeight: 30)
                                    .foregroundStyle(selected ? theme.palette.onAccent.color : theme.palette.textSecondary.color)
                                    .background(RoundedRectangle(cornerRadius: theme.innerRadius, style: .continuous)
                                        .fill(selected ? theme.palette.accent.color : theme.palette.field.color))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
        }
    }

    private func ensureLog() -> DayLog {
        if let log { return log }
        let new = DayLog(day: day)
        context.insert(new)
        return new
    }
}

/// Rappels : restent affichés chaque jour jusqu'à ce qu'ils soient cochés.
private struct RemindersCard: View {
    @Environment(\.theme) private var theme
    @Environment(\.modelContext) private var context
    @Query(filter: #Predicate<ReminderItem> { !$0.isDone }, sort: \ReminderItem.createdAt)
    private var reminders: [ReminderItem]
    @State private var draft = ""
    @State private var adding = false
    @FocusState private var focused: Bool

    var body: some View {
        Card {
            VStack(alignment: .leading, spacing: 8) {
                CardHeader(title: "Rappels", count: "\(reminders.count) en cours", onAdd: {
                    adding = true
                    focused = true
                })
                if adding {
                    TextField("Ne pas oublier de…", text: $draft)
                        .textFieldStyle(ThemedFieldStyle())
                        .focused($focused)
                        .onSubmit(add)
                }
                if reminders.isEmpty && !adding {
                    EmptyHint(text: "Rien à retenir. Un rappel reste affiché chaque jour jusqu'à ce que tu le coches.")
                }
                ForEach(reminders) { reminder in
                    HStack(spacing: 10) {
                        CheckButton(state: .todo) {
                            reminder.isDone = true
                            reminder.doneAt = .now
                        }
                        Text(reminder.title).font(.system(size: 13))
                        Spacer()
                        RowMenu {
                            Button("Supprimer", systemImage: "trash", role: .destructive) { context.delete(reminder) }
                        }
                    }
                }
            }
        }
    }

    private func add() {
        let text = draft.trimmingCharacters(in: .whitespaces)
        if !text.isEmpty { context.insert(ReminderItem(title: text)) }
        draft = ""
        adding = false
    }
}

private struct EmptyDayCard: View {
    @Environment(\.modelContext) private var context

    var body: some View {
        Card {
            HStack(spacing: 14) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Bienvenue").font(.system(size: 17, weight: .semibold))
                    SecondaryText("Commence par ajouter ton programme, tes suivis et tes habitudes avec les boutons +, ou charge un exemple pour découvrir l'app.", size: 12)
                }
                Spacer()
                Button("Charger un exemple") { DemoData.seed(context) }
                    .buttonStyle(PrimaryButtonStyle(fullWidth: false))
            }
        }
    }
}

// MARK: - Fiche d'un élément de routine

struct RoutineItemEditor: View {
    @Environment(\.modelContext) private var context
    var kind: RoutineKind
    var item: RoutineItem?

    @State private var title = ""
    @State private var subtitle = ""
    @State private var time = Date.now.startOfDay.at(minute: 8 * 60)
    @State private var mask = WeekdayMask.everyDay
    @State private var loaded = false

    var body: some View {
        SheetScaffold(title: item == nil ? "Ajouter · \(kind.label)" : "Modifier · \(kind.label)",
                      canSave: !title.trimmingCharacters(in: .whitespaces).isEmpty,
                      onSave: save,
                      onDelete: item.map { i in { context.delete(i) } }) {
            FieldLabel("Titre")
            TextField(placeholder, text: $title).textFieldStyle(ThemedFieldStyle())
            FieldLabel("Détail")
            TextField("Facultatif", text: $subtitle).textFieldStyle(ThemedFieldStyle())
            if kind == .schedule {
                DatePicker("Heure", selection: $time, displayedComponents: .hourAndMinute)
                    .font(.system(size: 13))
                    .environment(\.locale, AppLocale.current)
            }
            FieldLabel("Jours")
            WeekdayPicker(mask: $mask)
        }
        .onAppear {
            guard !loaded else { return }
            loaded = true
            guard let item else { return }
            title = item.title
            subtitle = item.subtitle
            mask = item.weekdaysMask
            if let minute = item.minuteOfDay { time = Date.now.startOfDay.at(minute: minute) }
        }
    }

    private var placeholder: String {
        switch kind {
        case .schedule: "Ex. Sport"
        case .tracker: "Ex. Vitamine D"
        case .habit: "Ex. Au lit à 22:00"
        }
    }

    private func save() {
        let target = item ?? RoutineItem(kind: kind, title: "")
        target.title = title.trimmingCharacters(in: .whitespaces)
        target.subtitle = subtitle
        target.weekdaysMask = mask
        target.minuteOfDay = kind == .schedule ? time.minuteOfDay : nil
        if item == nil {
            target.order = Int(Date.now.timeIntervalSince1970)
            context.insert(target)
        }
    }
}
