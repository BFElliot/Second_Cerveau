import SwiftData
import SwiftUI

/// Ligne de tâche : rond à cocher, pastille de priorité, titre, heure, menu « … ».
struct TaskRow: View {
    @Environment(\.theme) private var theme
    @Environment(\.modelContext) private var context
    @Bindable var task: TaskItem
    var showDay = false
    var trailingAction: (label: String, action: () -> Void)? = nil
    @State private var editing = false

    var body: some View {
        HStack(spacing: 10) {
            CheckButton(state: task.isDone ? .done : .todo) { task.toggle() }
            Circle().fill(task.priority.color(in: theme.palette)).frame(width: 6, height: 6)
            VStack(alignment: .leading, spacing: 1) {
                Text(task.title)
                    .font(.system(size: 14))
                    .strikethrough(task.isDone, color: theme.palette.textSecondary.color)
                    .foregroundStyle(task.isDone ? theme.palette.textSecondary.color : theme.palette.textPrimary.color)
                    .lineLimit(2)
                if let subtitle {
                    SecondaryText(subtitle, size: 11)
                }
            }
            Spacer(minLength: 6)
            if let minute = task.minuteOfDay {
                SecondaryText(ThemeScheduler.clock(minute), size: 11).monospacedDigit()
            }
            if let trailingAction {
                Button(trailingAction.label, action: trailingAction.action).buttonStyle(SoftButtonStyle())
            }
            RowMenu {
                Button("Modifier", systemImage: "pencil") { editing = true }
                Button("Aujourd'hui", systemImage: "sun.max") { move(to: .now) }
                Button("Demain", systemImage: "arrow.right") { move(to: .now.adding(days: 1)) }
                Button("Dupliquer", systemImage: "plus.square.on.square") { duplicate() }
                Divider()
                Button("Supprimer", systemImage: "trash", role: .destructive) { context.delete(task) }
            }
        }
        .padding(.vertical, 3)
        .contentShape(Rectangle())
        .sheet(isPresented: $editing) {
            ThemeHost { TaskEditor(task: task) }
        }
    }

    private var subtitle: String? {
        var parts: [String] = []
        if showDay, let day = task.day { parts.append(day.isToday ? "Aujourd'hui" : "\(day.weekdayShort) \(day.dayMonthShort)") }
        if !task.notes.isEmpty { parts.append(task.notes) }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }

    private func move(to day: Date) {
        withAnimation { task.day = day.startOfDay }
    }

    private func duplicate() {
        let copy = TaskItem(title: task.title, day: task.day, minuteOfDay: task.minuteOfDay, priority: task.priority)
        copy.notes = task.notes
        context.insert(copy)
    }
}

/// Fiche de création / modification d'une tâche.
struct TaskEditor: View {
    @Environment(\.modelContext) private var context
    var task: TaskItem?
    var defaultDay: Date = .now

    @State private var title = ""
    @State private var notes = ""
    @State private var hasDay = true
    @State private var day = Date.now
    @State private var hasTime = false
    @State private var time = Date.now.startOfDay.at(minute: 9 * 60)
    @State private var priority = TaskPriority.none
    @State private var loaded = false

    var body: some View {
        SheetScaffold(title: task == nil ? "Nouvelle tâche" : "Modifier la tâche",
                      canSave: !title.trimmingCharacters(in: .whitespaces).isEmpty,
                      onSave: save,
                      onDelete: task.map { t in { context.delete(t) } }) {
            FieldLabel("Titre")
            TextField("Que faut-il faire ?", text: $title).textFieldStyle(ThemedFieldStyle())
            FieldLabel("Notes")
            TextField("Détails (facultatif)", text: $notes, axis: .vertical)
                .lineLimit(2...5)
                .textFieldStyle(ThemedFieldStyle())
            FieldLabel("Priorité")
            PriorityPicker(priority: $priority)
            Toggle("Prévue un jour précis", isOn: $hasDay).font(.system(size: 13))
            if hasDay {
                DatePicker("Jour", selection: $day, displayedComponents: .date).font(.system(size: 13))
                Toggle("À une heure précise", isOn: $hasTime).font(.system(size: 13))
                if hasTime {
                    DatePicker("Heure", selection: $time, displayedComponents: .hourAndMinute).font(.system(size: 13))
                }
            }
        }
        .environment(\.locale, AppLocale.current)
        .onAppear(perform: load)
    }

    private func load() {
        guard !loaded else { return }
        loaded = true
        day = defaultDay
        guard let task else { return }
        title = task.title
        notes = task.notes
        hasDay = task.day != nil
        day = task.day ?? defaultDay
        if let minute = task.minuteOfDay {
            hasTime = true
            time = Date.now.startOfDay.at(minute: minute)
        }
        priority = task.priority
    }

    private func save() {
        let target = task ?? TaskItem(title: "", day: nil)
        target.title = title.trimmingCharacters(in: .whitespaces)
        target.notes = notes
        target.day = hasDay ? day.startOfDay : nil
        target.minuteOfDay = hasDay && hasTime ? time.minuteOfDay : nil
        target.priority = priority
        if task == nil { context.insert(target) }
    }
}

struct PriorityPicker: View {
    @Environment(\.theme) private var theme
    @Binding var priority: TaskPriority

    var body: some View {
        HStack(spacing: 6) {
            ForEach(TaskPriority.allCases.reversed()) { p in
                Chip(label: p.label, dot: p.color(in: theme.palette), isSelected: priority == p) { priority = p }
            }
        }
    }
}
