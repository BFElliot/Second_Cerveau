import SwiftData
import SwiftUI

/// Onglet Travail : agenda du jour ou de la semaine, tâches en retard, 7 prochains jours.
struct WorkView: View {
    enum Mode: Hashable { case day, week }

    @Environment(\.theme) private var theme
    @Environment(\.isCompactLayout) private var compact
    @Query(sort: \TaskItem.createdAt) private var tasks: [TaskItem]
    @State private var mode = Mode.day
    @State private var day = Date.now.startOfDay
    @State private var creating = false

    var body: some View {
        PageScroll {
            HStack(spacing: 12) {
                SegmentedPills(options: [(Mode.day, "Jour"), (Mode.week, "Semaine")], selection: $mode)
                DateNavigator(title: mode == .day ? (compact ? day.shortDayTitle : day.longDayTitle) : DateRange.week(day),
                              titleSize: compact ? 18 : 24,
                              onPrevious: { shift(-1) }, onNext: { shift(1) },
                              todayLabel: day.isSameDay(as: .now) || compact ? nil : "Aujourd'hui",
                              onToday: { day = Date.now.startOfDay })
                Spacer(minLength: 0)
                RoundAddButton(size: 32) { creating = true }
            }

            switch mode {
            case .day: dayLayout
            case .week: WeekBoard(tasks: tasks, day: $day, onOpenDay: { mode = .day })
            }
            FooterHint()
        }
        .sheet(isPresented: $creating) {
            ThemeHost { TaskEditor(defaultDay: day) }
        }
    }

    private func shift(_ step: Int) {
        withAnimation(.snappy) { day = day.adding(days: mode == .day ? step : step * 7) }
    }

    // MARK: Jour

    private var dayLayout: some View {
        AdaptiveColumns {
            AgendaCard(day: day, tasks: tasks.filter { $0.day?.isSameDay(as: day) == true })
                .frame(maxWidth: .infinity)
            VStack(spacing: 16) {
                CarriedOverCard(tasks: overdue)
                UpcomingTasksCard(tasks: upcoming)
                if !undated.isEmpty { UndatedCard(tasks: undated) }
            }
            .frame(maxWidth: compact ? .infinity : 380)
        }
    }

    private var overdue: [TaskItem] {
        let today = Date.now.startOfDay
        return tasks.filter { !$0.isDone && ($0.day.map { $0 < today } ?? false) }
            .sorted { ($0.day ?? .distantPast) < ($1.day ?? .distantPast) }
    }

    private var upcoming: [TaskItem] {
        let today = Date.now.startOfDay
        let limit = today.adding(days: 7)
        return tasks.filter { t in
            guard let d = t.day else { return false }
            return d > today && d <= limit
        }
        .sorted { ($0.day ?? .distantFuture, $0.minuteOfDay ?? 0) < ($1.day ?? .distantFuture, $1.minuteOfDay ?? 0) }
    }

    private var undated: [TaskItem] { tasks.filter { $0.day == nil && !$0.isDone } }
}

// MARK: - Agenda du jour

private struct AgendaCard: View {
    @Environment(\.theme) private var theme
    @Environment(\.modelContext) private var context
    var day: Date
    var tasks: [TaskItem]

    @State private var title = ""
    @State private var hasTime = false
    @State private var time = Date.now.startOfDay.at(minute: 9 * 60)
    @State private var priority = TaskPriority.medium
    @FocusState private var focused: Bool

    var body: some View {
        Card {
            VStack(alignment: .leading, spacing: 12) {
                CardHeader(title: day.isToday ? "Agenda du jour" : "Agenda",
                           count: "\(tasks.filter(\.isDone).count)/\(tasks.count) faites")

                HStack(spacing: 8) {
                    TextField("Ajouter une tâche", text: $title)
                        .textFieldStyle(ThemedFieldStyle())
                        .focused($focused)
                        .onSubmit(add)
                    if hasTime {
                        DatePicker("", selection: $time, displayedComponents: .hourAndMinute)
                            .labelsHidden()
                            .environment(\.locale, AppLocale.current)
                    }
                    Button {
                        withAnimation(.snappy) { hasTime.toggle() }
                    } label: {
                        Image(systemName: hasTime ? "clock.fill" : "clock")
                            .font(.system(size: 13))
                            .frame(width: 36, height: 36)
                            .background(RoundedRectangle(cornerRadius: theme.innerRadius, style: .continuous).fill(theme.palette.field.color))
                    }
                    .buttonStyle(.plain)
                    .help("Heure précise")
                }
                PriorityPicker(priority: $priority)
                Button("Ajouter la tâche", action: add)
                    .buttonStyle(PrimaryButtonStyle())
                    .disabled(title.trimmingCharacters(in: .whitespaces).isEmpty)

                let anytime = tasks.filter { $0.minuteOfDay == nil }.sorted(by: Self.order)
                let timed = tasks.filter { $0.minuteOfDay != nil }.sorted { ($0.minuteOfDay ?? 0) < ($1.minuteOfDay ?? 0) }

                if tasks.isEmpty {
                    EmptyHint(text: "Rien de prévu ce jour-là.")
                }
                if !timed.isEmpty {
                    SecondaryText("Planifiées", size: 11).padding(.top, 4)
                    ForEach(timed) { TaskRow(task: $0) }
                }
                if !anytime.isEmpty {
                    SecondaryText("N'importe quand", size: 11).padding(.top, 4)
                    ForEach(anytime) { TaskRow(task: $0) }
                }
            }
        }
    }

    /// Non faites d'abord, puis par priorité décroissante.
    static func order(_ a: TaskItem, _ b: TaskItem) -> Bool {
        if a.isDone != b.isDone { return !a.isDone }
        return a.priorityRaw > b.priorityRaw
    }

    private func add() {
        let text = title.trimmingCharacters(in: .whitespaces)
        guard !text.isEmpty else { return }
        withAnimation {
            context.insert(TaskItem(title: text, day: day, minuteOfDay: hasTime ? time.minuteOfDay : nil, priority: priority))
        }
        title = ""
        focused = true
    }
}

// MARK: - Colonne de droite

private struct CarriedOverCard: View {
    var tasks: [TaskItem]

    var body: some View {
        Card {
            VStack(alignment: .leading, spacing: 10) {
                CardHeader(title: "En retard", count: tasks.isEmpty ? nil : "\(tasks.count)") {
                    if !tasks.isEmpty {
                        Button("Tout mettre à aujourd'hui") {
                            withAnimation { tasks.forEach { $0.day = Date.now.startOfDay } }
                        }
                        .buttonStyle(SoftButtonStyle())
                    }
                }
                if tasks.isEmpty {
                    EmptyHint(text: "Aucune tâche en retard.")
                }
                ForEach(tasks) { task in
                    TaskRow(task: task, showDay: true,
                            trailingAction: ("Aujourd'hui", { withAnimation { task.day = Date.now.startOfDay } }))
                }
            }
        }
    }
}

private struct UpcomingTasksCard: View {
    var tasks: [TaskItem]

    var body: some View {
        Card {
            VStack(alignment: .leading, spacing: 10) {
                CardHeader(title: "7 prochains jours", count: "\(tasks.count)")
                if tasks.isEmpty {
                    EmptyHint(text: "Rien de prévu pour les 7 prochains jours.")
                }
                ForEach(tasks) { TaskRow(task: $0, showDay: true) }
            }
        }
    }
}

private struct UndatedCard: View {
    var tasks: [TaskItem]

    var body: some View {
        Card {
            VStack(alignment: .leading, spacing: 10) {
                CardHeader(title: "Sans date", count: "\(tasks.count)")
                ForEach(tasks) { TaskRow(task: $0) }
            }
        }
    }
}

// MARK: - Semaine

private struct WeekBoard: View {
    @Environment(\.theme) private var theme
    @Environment(\.isCompactLayout) private var compact
    @Environment(\.modelContext) private var context
    var tasks: [TaskItem]
    @Binding var day: Date
    var onOpenDay: () -> Void

    var body: some View {
        let days = day.weekDays
        if compact {
            VStack(spacing: 12) {
                ForEach(days, id: \.self) { column($0) }
            }
        } else {
            HStack(alignment: .top, spacing: 10) {
                ForEach(days, id: \.self) { column($0) }
            }
        }
    }

    private func column(_ date: Date) -> some View {
        let items = tasks.filter { $0.day?.isSameDay(as: date) == true }
            .sorted { ($0.minuteOfDay ?? 9999) < ($1.minuteOfDay ?? 9999) }
        return Card(padding: 12) {
            VStack(alignment: .leading, spacing: 8) {
                Button {
                    day = date
                    onOpenDay()
                } label: {
                    HStack {
                        Text(date.weekdayShort).font(.system(size: 13, weight: .semibold))
                        Spacer()
                        Text("\(date.dayNumber)")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(date.isToday ? theme.palette.onAccent.color : theme.palette.textSecondary.color)
                            .frame(width: 20, height: 20)
                            .background(Circle().fill(date.isToday ? theme.palette.accent.color : .clear))
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                if !items.isEmpty {
                    ProgressBar(progress: Double(items.filter(\.isDone).count) / Double(items.count), height: 3)
                }
                ForEach(items) { task in
                    HStack(alignment: .top, spacing: 6) {
                        CheckButton(state: task.isDone ? .done : .todo, size: 16) { task.toggle() }
                        Text(task.title)
                            .font(.system(size: 12))
                            .strikethrough(task.isDone)
                            .foregroundStyle(task.isDone ? theme.palette.textSecondary.color : theme.palette.textPrimary.color)
                            .lineLimit(3)
                    }
                }
                if items.isEmpty {
                    SecondaryText("—", size: 11)
                }
            }
        }
    }
}
