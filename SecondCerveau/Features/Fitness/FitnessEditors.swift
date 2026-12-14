import SwiftData
import SwiftUI

// MARK: - Modèle de séance

private struct ExerciseDraft: Identifiable {
    var id = UUID()
    var name = ""
    var mode = ExerciseMode.weight
    var sets = 3
    var reps = 10
    var weight = 0.0
    var seconds = 60
    var rest = 90

    init() {}

    init(_ e: TemplateExercise) {
        name = e.name
        mode = e.mode
        sets = e.sets
        reps = e.reps
        weight = e.weight
        seconds = e.seconds
        rest = e.restSeconds
    }
}

/// Création ou modification d'un modèle : nom, exercices, séries, répétitions, charge ou durée.
struct WorkoutTemplateEditor: View {
    @Environment(\.modelContext) private var context
    var template: WorkoutTemplate?
    @State private var name = ""
    @State private var notes = ""
    @State private var color = EventColor.progress
    @State private var drafts: [ExerciseDraft] = []
    @State private var loaded = false

    var body: some View {
        SheetScaffold(title: template == nil ? "Nouveau modèle" : "Modifier le modèle",
                      canSave: !name.trimmingCharacters(in: .whitespaces).isEmpty,
                      onSave: save,
                      onDelete: template.map { t in { context.delete(t) } }) {
            FieldLabel("Nom de la séance")
            TextField("Ex. : Haut du corps", text: $name).textFieldStyle(ThemedFieldStyle())
            FieldLabel("Couleur")
            ColorDotsPicker(color: $color)
            FieldLabel("Exercices")
            ForEach($drafts) { $draft in
                ExerciseDraftRow(draft: $draft,
                                 isFirst: draft.id == drafts.first?.id,
                                 isLast: draft.id == drafts.last?.id,
                                 onMove: { move(draft.id, by: $0) },
                                 onDelete: { drafts.removeAll { $0.id == draft.id } })
            }
            Button {
                withAnimation(.snappy) { drafts.append(ExerciseDraft()) }
            } label: {
                Label("Ajouter un exercice", systemImage: "plus")
            }
            .buttonStyle(SoftButtonStyle())
            FieldLabel("Notes")
            TextField("Échauffement, consignes…", text: $notes, axis: .vertical)
                .lineLimit(2...4)
                .textFieldStyle(ThemedFieldStyle())
        }
        .onAppear(perform: load)
    }

    private func load() {
        guard !loaded else { return }
        loaded = true
        if let template {
            name = template.name
            notes = template.notes
            color = template.color
            drafts = template.sortedExercises.map(ExerciseDraft.init)
        } else {
            drafts = [ExerciseDraft()]
        }
    }

    private func move(_ id: UUID, by offset: Int) {
        guard let index = drafts.firstIndex(where: { $0.id == id }) else { return }
        let target = index + offset
        guard drafts.indices.contains(target) else { return }
        withAnimation(.snappy) { drafts.swapAt(index, target) }
    }

    private func save() {
        let target = template ?? WorkoutTemplate(name: "")
        if template == nil { context.insert(target) }
        target.name = name.trimmingCharacters(in: .whitespaces)
        target.notes = notes
        target.color = color
        for old in target.exercises ?? [] { context.delete(old) }
        target.exercises = []
        let kept = drafts.filter { !$0.name.trimmingCharacters(in: .whitespaces).isEmpty }
        for (index, d) in kept.enumerated() {
            let exercise = TemplateExercise(name: d.name.trimmingCharacters(in: .whitespaces), mode: d.mode,
                                            sets: max(1, d.sets), reps: d.mode == .time ? 0 : d.reps,
                                            weight: d.mode == .weight ? d.weight : 0,
                                            seconds: d.mode == .time ? d.seconds : 0,
                                            restSeconds: d.rest, order: index)
            exercise.template = target
            context.insert(exercise)
        }
    }
}

private struct ExerciseDraftRow: View {
    @Environment(\.theme) private var theme
    @Binding var draft: ExerciseDraft
    var isFirst: Bool
    var isLast: Bool
    var onMove: (Int) -> Void
    var onDelete: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                TextField("Nom de l'exercice", text: $draft.name).textFieldStyle(ThemedFieldStyle())
                ExerciseModePicker(mode: $draft.mode)
                RowMenu {
                    Button("Monter", systemImage: "arrow.up") { onMove(-1) }.disabled(isFirst)
                    Button("Descendre", systemImage: "arrow.down") { onMove(1) }.disabled(isLast)
                    Button("Supprimer", systemImage: "trash", role: .destructive, action: onDelete)
                }
            }
            FlowLayout(spacing: 10) {
                HStack(spacing: 4) {
                    SecondaryText("Séries", size: 11)
                    IntField(value: $draft.sets, width: 44)
                }
                switch draft.mode {
                case .weight:
                    HStack(spacing: 4) {
                        SecondaryText("Rép.", size: 11)
                        IntField(value: $draft.reps, width: 44)
                    }
                    HStack(spacing: 4) {
                        SecondaryText("Charge", size: 11)
                        QuantityField(placeholder: "kg", value: $draft.weight, width: 60)
                        SecondaryText("kg", size: 11)
                    }
                case .time:
                    HStack(spacing: 4) {
                        SecondaryText("Durée", size: 11)
                        DurationField(seconds: $draft.seconds)
                    }
                case .bodyweight:
                    HStack(spacing: 4) {
                        SecondaryText("Rép.", size: 11)
                        IntField(value: $draft.reps, width: 44)
                    }
                }
                RestPicker(seconds: $draft.rest)
            }
        }
        .padding(12)
        .background(RoundedRectangle(cornerRadius: theme.innerRadius, style: .continuous).fill(theme.palette.card.color))
    }
}

// MARK: - Planifier

/// Planifie un modèle sur des jours précis, sur une ou plusieurs semaines.
struct PlanWorkoutSheet: View {
    @Environment(\.modelContext) private var context
    var templates: [WorkoutTemplate]
    var existing: [WorkoutSession]
    var restMask: Int
    var startWeek: Date
    @State var template: WorkoutTemplate?
    @State private var mask = 0
    @State private var weeks = 1

    var body: some View {
        let days = plannedDays
        SheetScaffold(title: "Planifier une séance", saveLabel: days.isEmpty ? "Planifier" : "Planifier \(days.count)",
                      canSave: template != nil && !days.isEmpty, onSave: { save(days) }) {
            FieldLabel("Modèle")
            if templates.isEmpty {
                EmptyHint(text: "Crée d'abord un modèle dans l'onglet « Modèles ».")
            } else {
                FlowLayout(spacing: 6) {
                    ForEach(templates) { t in
                        Chip(label: t.name, dot: nil, isSelected: template?.id == t.id) { template = t }
                    }
                }
            }
            FieldLabel("Jours")
            WeekdayPicker(mask: $mask, allowsEmpty: true)
            if mask & restMask != 0 {
                SecondaryText("Attention : certains jours choisis sont des jours de repos.", size: 11)
            }
            FieldLabel("Répéter")
            Stepper(value: $weeks, in: 1...12) {
                Text(weeks == 1 ? "Semaine du \(startWeek.dayMonthShort) seulement" : "\(weeks) semaines à partir du \(startWeek.dayMonthShort)")
                    .font(.system(size: 13))
            }
            SecondaryText(summary(days), size: 11)
        }
    }

    /// Jours à venir choisis, sans doublon avec une séance du même modèle.
    private var plannedDays: [Date] {
        guard let template else { return [] }
        let today = Date.now.startOfDay
        return (0..<(weeks * 7)).map { startWeek.startOfWeek.adding(days: $0) }.filter { day in
            day >= today && WeekdayMask.contains(mask, weekday: day.weekday)
                && !existing.contains { $0.day.isSameDay(as: day) && $0.template?.id == template.id }
        }
    }

    private func summary(_ days: [Date]) -> String {
        if days.isEmpty { return "Choisis un modèle et au moins un jour à venir." }
        let list = days.prefix(4).map(\.shortDayTitle).joined(separator: ", ")
        return days.count > 4 ? "\(list)… (\(days.count) séances)" : list
    }

    private func save(_ days: [Date]) {
        guard let template else { return }
        for day in days {
            context.insert(WorkoutSession(title: template.name, day: day, template: template))
        }
    }
}

// MARK: - Réglages

struct FitnessSettingsSheet: View {
    var settings: FitnessSettings
    @State private var restMask = 1
    @State private var weeklyGoal = 3
    @State private var stepGoal = 10_000
    @State private var loaded = false

    var body: some View {
        SheetScaffold(title: "Réglages du sport", onSave: save) {
            FieldLabel("Jours de repos")
            WeekdayPicker(mask: $restMask, allowsEmpty: true)
            SecondaryText("Ils apparaissent dans le planning. Tu peux aussi marquer un jour de repos ponctuel depuis le planning.", size: 11)
            FieldLabel("Objectif de séances")
            Stepper(value: $weeklyGoal, in: 1...7) {
                Text("\(weeklyGoal) séance\(weeklyGoal > 1 ? "s" : "") par semaine").font(.system(size: 13))
            }
            FieldLabel("Objectif de pas")
            Stepper(value: $stepGoal, in: 1000...30_000, step: 500) {
                Text("\(ExerciseFormat.steps(stepGoal)) pas par jour").font(.system(size: 13))
            }
        }
        .onAppear {
            guard !loaded else { return }
            loaded = true
            restMask = settings.restWeekdaysMask
            weeklyGoal = settings.weeklyGoal
            stepGoal = settings.stepGoal
        }
    }

    private func save() {
        settings.restWeekdaysMask = restMask
        settings.weeklyGoal = weeklyGoal
        settings.stepGoal = stepGoal
    }
}

// MARK: - Pas

/// Saisie du nombre de pas d'un jour.
struct StepsEntrySheet: View {
    @Environment(\.modelContext) private var context
    @Environment(\.theme) private var theme
    var logs: [StepLog]
    var goal: Int
    @State private var day = Date.now.startOfDay
    @State private var steps = 0
    @State private var loaded = false

    var body: some View {
        SheetScaffold(title: "Mes pas", onSave: save) {
            FieldLabel("Jour")
            DatePicker("Jour", selection: $day, in: ...Date.now, displayedComponents: .date)
                .labelsHidden()
                .environment(\.locale, AppLocale.current)
                .onChange(of: day) { _, newDay in steps = log(on: newDay)?.steps ?? 0 }
            FieldLabel("Nombre de pas")
            HStack(spacing: 8) {
                IntField(value: $steps, width: 110)
                SecondaryText("pas · objectif \(ExerciseFormat.steps(goal))", size: 12)
            }
            HStack(spacing: 6) {
                ForEach([500, 1000, 2000, 5000], id: \.self) { add in
                    Button("+\(ExerciseFormat.steps(add))") { steps += add }.buttonStyle(SoftButtonStyle())
                }
            }
            ProgressBar(progress: Double(steps) / Double(max(goal, 1)), color: theme.palette.success.color, height: 6)
            SecondaryText("Recopie le total de ton téléphone ou de ta montre. Une synchronisation automatique avec Santé pourra venir plus tard.", size: 11)
        }
        .onAppear {
            guard !loaded else { return }
            loaded = true
            steps = log(on: day)?.steps ?? 0
        }
    }

    private func log(on date: Date) -> StepLog? { logs.first { $0.day.isSameDay(as: date) } }

    private func save() {
        if let existing = log(on: day) {
            existing.steps = max(0, steps)
        } else {
            context.insert(StepLog(day: day, steps: max(0, steps)))
        }
    }
}
