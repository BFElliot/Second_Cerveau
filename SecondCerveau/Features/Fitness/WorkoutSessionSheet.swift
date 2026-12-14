import SwiftData
import SwiftUI

/// Page d'une séance : chronomètre, saisie des séries, minuteur de repos, « Terminer la séance ».
struct WorkoutSessionSheet: View {
    @Environment(\.theme) private var theme
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @Environment(\.isCompactLayout) private var compact
    @Bindable var session: WorkoutSession
    /// Séances faites, pour rappeler la dernière performance de chaque exercice.
    var history: [WorkoutSession]
    @State private var restEnd: Date?
    @State private var confirmFinish = false
    @State private var confirmDelete = false

    var body: some View {
        let state = session.state()
        VStack(spacing: 0) {
            topBar
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    if state == .missed { missedBanner }
                    SessionClockCard(session: session, restEnd: $restEnd)
                    ForEach(session.sortedExercises) { exercise in
                        ExerciseLogCard(exercise: exercise, last: lastPerformance(of: exercise.name),
                                        onSetDone: { setDone(rest: exercise.restSeconds) },
                                        onDelete: { delete(exercise) })
                    }
                    AddExerciseRow { name, mode in addExercise(name, mode) }
                    notesField
                }
                .padding(.horizontal, compact ? 14 : 20)
                .padding(.bottom, 24)
            }
            bottomBar(state: state)
        }
        .background(AppBackground())
        .foregroundStyle(theme.palette.textPrimary.color)
        #if os(macOS)
        .frame(minWidth: 560, minHeight: 640)
        #endif
        #if os(iOS)
        .presentationDetents([.large])
        .presentationSizing(.page)
        #endif
        .onAppear { session.materializeExercises(in: context) }
        .confirmationDialog("Aucune série n'est cochée", isPresented: $confirmFinish, titleVisibility: .visible) {
            Button("Tout valider et terminer") {
                session.sortedExercises.flatMap(\.sortedSets).forEach { $0.isDone = true }
                finish()
            }
            Button("Terminer quand même") { finish() }
            Button("Annuler", role: .cancel) {}
        } message: {
            Text("Les valeurs saisies ne comptent dans le suivi que pour les séries cochées.")
        }
        .confirmationDialog("Supprimer cette séance ?", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("Supprimer", role: .destructive) {
                context.delete(session)
                dismiss()
            }
        }
    }

    // MARK: Barres

    private var topBar: some View {
        HStack(spacing: 10) {
            Button("Fermer") { dismiss() }.buttonStyle(SoftButtonStyle())
            Spacer(minLength: 4)
            VStack(spacing: 2) {
                TextField("Nom de la séance", text: $session.title)
                    .font(.system(size: 16, weight: .semibold))
                    .multilineTextAlignment(.center)
                    .textFieldStyle(.plain)
                HStack(spacing: 6) {
                    DatePicker("Date", selection: dayBinding, displayedComponents: .date)
                        .labelsHidden()
                        .datePickerStyle(.compact)
                        .environment(\.locale, AppLocale.current)
                        .fixedSize()
                    WorkoutStateChip(state: session.state())
                    if session.isFree { SecondaryText("Libre", size: 11) }
                }
            }
            Spacer(minLength: 4)
            RowMenu {
                if session.status == .done {
                    Button("Rouvrir la séance", systemImage: "arrow.uturn.backward") {
                        session.status = session.startedAt == nil ? .planned : .inProgress
                        session.completedAt = nil
                    }
                }
                Button("Supprimer la séance", systemImage: "trash", role: .destructive) { confirmDelete = true }
            }
        }
        .padding(compact ? 14 : 18)
    }

    @ViewBuilder
    private func bottomBar(state: WorkoutState) -> some View {
        VStack(spacing: 6) {
            if session.status == .done {
                SecondaryText("Séance enregistrée dans ton suivi. Les modifications sont gardées automatiquement.", size: 11)
                Button("Fermer") { dismiss() }.buttonStyle(PrimaryButtonStyle())
            } else {
                Button {
                    if session.doneSets.isEmpty && !(session.exercises ?? []).isEmpty {
                        confirmFinish = true
                    } else {
                        finish()
                    }
                } label: {
                    Label("Terminer la séance", systemImage: "flag.checkered")
                }
                .buttonStyle(PrimaryButtonStyle())
            }
        }
        .padding(.horizontal, compact ? 14 : 20)
        .padding(.vertical, 12)
        .background(theme.palette.card.opacity(1).color.opacity(0.6))
    }

    private var missedBanner: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "exclamationmark.circle").foregroundStyle(theme.palette.danger.color)
            SecondaryText("Cette séance était prévue le \(session.day.longDayTitle.lowercased()) et n'a pas été validée : elle compte comme non effectuée. Si tu l'as faite, saisis tes performances puis termine-la.", size: 12)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: theme.innerRadius, style: .continuous).fill(theme.palette.danger.color.opacity(0.1)))
    }

    private var notesField: some View {
        VStack(alignment: .leading, spacing: 6) {
            FieldLabel("Notes")
            TextField("Ressenti, réglages, douleurs…", text: $session.notes, axis: .vertical)
                .lineLimit(2...5)
                .textFieldStyle(ThemedFieldStyle())
        }
    }

    private var dayBinding: Binding<Date> {
        Binding(get: { session.day }, set: { session.day = $0.startOfDay })
    }

    // MARK: Actions

    private func setDone(rest: Int) {
        if session.status != .done && session.day.isToday && !session.isRunning && session.startedAt == nil {
            session.start()
        }
        if rest > 0 && session.isRunning { restEnd = .now.addingTimeInterval(Double(rest)) }
    }

    private func finish() {
        session.finish()
        restEnd = nil
        dismiss()
    }

    private func addExercise(_ name: String, _ mode: ExerciseMode) {
        let exercise = SessionExercise(name: name, mode: mode, order: (session.sortedExercises.last?.order ?? -1) + 1)
        exercise.session = session
        context.insert(exercise)
        let previous = lastSets(of: name)
        let count = max(previous.count, 3)
        for index in 0..<count {
            let source = index < previous.count ? previous[index] : previous.last
            let set = SessionSet(order: index, reps: source?.reps ?? (mode == .time ? 0 : 10),
                                 weight: source?.weight ?? 0, seconds: source?.seconds ?? (mode == .time ? 60 : 0))
            set.exercise = exercise
            context.insert(set)
        }
    }

    private func delete(_ exercise: SessionExercise) {
        withAnimation(.snappy) { context.delete(exercise) }
    }

    // MARK: Dernière performance

    private func previousExercise(named name: String) -> (SessionExercise, Date)? {
        let key = GroceryPlanner.normalizedName(name)
        for other in history where other.persistentModelID != session.persistentModelID {
            if let match = other.sortedExercises.first(where: { GroceryPlanner.normalizedName($0.name) == key && $0.best != nil }) {
                return (match, other.day)
            }
        }
        return nil
    }

    private func lastSets(of name: String) -> [SessionSet] {
        previousExercise(named: name)?.0.sortedSets.filter(\.isDone) ?? []
    }

    private func lastPerformance(of name: String) -> String? {
        guard let (exercise, day) = previousExercise(named: name) else { return nil }
        let sets = exercise.sortedSets.filter(\.isDone)
        let text = sets.map { ExerciseFormat.set(mode: exercise.mode, reps: $0.reps, weight: $0.weight, seconds: $0.seconds) }
        return "Dernière fois (\(day.dayMonthShort)) : " + text.joined(separator: ", ")
    }
}

// MARK: - Chronomètre

private struct SessionClockCard: View {
    @Environment(\.theme) private var theme
    @Environment(\.isCompactLayout) private var compact
    @Bindable var session: WorkoutSession
    @Binding var restEnd: Date?

    var body: some View {
        let sets = session.sortedExercises.flatMap(\.sortedSets)
        let done = sets.filter(\.isDone).count
        Card(padding: compact ? 16 : 20) {
            VStack(alignment: .leading, spacing: 14) {
                HStack(alignment: .center, spacing: 16) {
                    VStack(alignment: .leading, spacing: 4) {
                        SecondaryText(session.status == .done ? "Durée de la séance" : "Chronomètre", size: 12)
                        TimelineView(.periodic(from: .now, by: 1)) { context in
                            Text(FitnessTracker.clock(session.status == .done ? session.durationSeconds : session.elapsed(at: context.date)))
                                .font(.system(size: compact ? 40 : 52, weight: .semibold, design: .rounded))
                                .monospacedDigit()
                                .contentTransition(.numericText())
                        }
                    }
                    Spacer(minLength: 8)
                    ProgressRing(progress: sets.isEmpty ? 0 : Double(done) / Double(sets.count),
                                 size: compact ? 62 : 76, lineWidth: 6, tint: theme.palette.success.color) {
                        VStack(spacing: 0) {
                            Text("\(done)/\(sets.count)").font(.system(size: 15, weight: .bold)).monospacedDigit()
                            SecondaryText("séries", size: 9)
                        }
                    }
                }
                if session.status != .done { controls }
                if let restEnd { RestBanner(end: restEnd, onSkip: { self.restEnd = nil },
                                            onAdd: { self.restEnd = restEnd.addingTimeInterval(15) }) }
                if !session.isRunning && session.status != .inProgress { manualDuration }
            }
        }
    }

    @ViewBuilder
    private var controls: some View {
        HStack(spacing: 8) {
            if session.isRunning {
                Button("Pause", systemImage: "pause.fill") { session.pause() }
                    .buttonStyle(SoftButtonStyle())
            } else if session.startedAt != nil {
                Button("Reprendre", systemImage: "play.fill") { session.start() }
                    .buttonStyle(PrimaryButtonStyle(fullWidth: false))
            } else {
                Button("Démarrer la séance", systemImage: "play.fill") { session.start() }
                    .buttonStyle(PrimaryButtonStyle(fullWidth: false))
            }
            if session.startedAt != nil, let start = session.startedAt {
                SecondaryText("Commencée à \(start.clock)", size: 11)
            }
        }
    }

    /// Saisie après coup (séance non chronométrée, oubliée ou à corriger).
    private var manualDuration: some View {
        HStack(spacing: 8) {
            SecondaryText("Durée saisie à la main", size: 11)
            Spacer()
            IntField(value: Binding(
                get: { Int((session.status == .done ? session.durationSeconds : session.elapsedBefore) / 60) },
                set: { minutes in
                    let seconds = Double(max(0, minutes) * 60)
                    session.elapsedBefore = seconds
                    if session.status == .done { session.durationSeconds = seconds }
                }), width: 60)
            SecondaryText("min", size: 11)
        }
    }
}

private struct RestBanner: View {
    @Environment(\.theme) private var theme
    var end: Date
    var onSkip: () -> Void
    var onAdd: () -> Void

    var body: some View {
        TimelineView(.periodic(from: .now, by: 0.5)) { context in
            let remaining = end.timeIntervalSince(context.date)
            HStack(spacing: 10) {
                Image(systemName: remaining > 0 ? "hourglass" : "bolt.fill")
                    .foregroundStyle(theme.palette.info.color)
                Text(remaining > 0 ? "Repos · \(FitnessTracker.clock(remaining.rounded(.up)))" : "Repos terminé, série suivante !")
                    .font(.system(size: 14, weight: .semibold))
                    .monospacedDigit()
                Spacer()
                if remaining > 0 { Button("+15 s", action: onAdd).buttonStyle(SoftButtonStyle()) }
                Button(remaining > 0 ? "Passer" : "OK", action: onSkip).buttonStyle(SoftButtonStyle())
            }
            .padding(10)
            .background(RoundedRectangle(cornerRadius: theme.innerRadius, style: .continuous).fill(theme.palette.info.color.opacity(0.12)))
            .sensoryFeedback(.success, trigger: remaining <= 0)
        }
    }
}

// MARK: - Exercice

private struct ExerciseLogCard: View {
    @Environment(\.theme) private var theme
    @Environment(\.modelContext) private var context
    @Bindable var exercise: SessionExercise
    var last: String?
    var onSetDone: () -> Void
    var onDelete: () -> Void

    var body: some View {
        Card(padding: 14) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    VStack(alignment: .leading, spacing: 2) {
                        TextField("Exercice", text: $exercise.name)
                            .font(.system(size: 15, weight: .semibold))
                            .textFieldStyle(.plain)
                        SecondaryText(subtitle, size: 11)
                    }
                    Spacer(minLength: 6)
                    RowMenu {
                        Button("Ajouter une série", systemImage: "plus") { addSet() }
                        Picker("Type", selection: $exercise.modeRaw) {
                            ForEach(ExerciseMode.allCases) { Text($0.label).tag($0.rawValue) }
                        }
                        Button("Supprimer l'exercice", systemImage: "trash", role: .destructive, action: onDelete)
                    }
                }
                if let last { SecondaryText(last, size: 11).lineLimit(2) }
                ForEach(Array(exercise.sortedSets.enumerated()), id: \.element.id) { index, set in
                    SetRow(set: set, index: index + 1, mode: exercise.mode, onDone: onSetDone,
                           onDelete: { withAnimation(.snappy) { context.delete(set) } })
                }
                Button { addSet() } label: {
                    Label("Série", systemImage: "plus").font(.system(size: 12, weight: .medium))
                }
                .buttonStyle(SoftButtonStyle())
            }
        }
    }

    private var subtitle: String {
        var parts = [exercise.mode.label]
        if exercise.restSeconds > 0 { parts.append("repos \(FitnessTracker.duration(Double(exercise.restSeconds)))") }
        if let best = exercise.best { parts.append("meilleure série \(FitnessTracker.describe(best, mode: exercise.mode))") }
        return parts.joined(separator: " · ")
    }

    private func addSet() {
        let previous = exercise.sortedSets.last
        let set = SessionSet(order: (previous?.order ?? -1) + 1, reps: previous?.reps ?? 10,
                             weight: previous?.weight ?? 0, seconds: previous?.seconds ?? 60)
        set.exercise = exercise
        context.insert(set)
    }
}

private struct SetRow: View {
    @Environment(\.theme) private var theme
    @Bindable var set: SessionSet
    var index: Int
    var mode: ExerciseMode
    var onDone: () -> Void
    var onDelete: () -> Void

    var body: some View {
        HStack(spacing: 8) {
            Text("\(index)")
                .font(.system(size: 12, weight: .semibold))
                .monospacedDigit()
                .frame(width: 22, height: 22)
                .background(Circle().fill(theme.palette.field.color))
            VStack(alignment: .leading, spacing: 0) {
                SecondaryText("objectif", size: 9)
                SecondaryText(ExerciseFormat.set(mode: mode, reps: set.targetReps, weight: set.targetWeight, seconds: set.targetSeconds), size: 11)
                    .lineLimit(1)
            }
            .frame(minWidth: 64, alignment: .leading)
            Spacer(minLength: 4)
            fields
            CheckButton(state: set.isDone ? .done : .todo, size: 26) {
                set.isDone.toggle()
                if set.isDone { onDone() }
            }
            .contextMenu {
                Button("Supprimer la série", systemImage: "trash", role: .destructive, action: onDelete)
            }
        }
        .opacity(set.isDone ? 1 : 0.92)
    }

    @ViewBuilder
    private var fields: some View {
        switch mode {
        case .weight:
            IntField(value: $set.reps, width: 48)
            SecondaryText("×", size: 12)
            QuantityField(placeholder: "kg", value: $set.weight, width: 64)
            SecondaryText("kg", size: 11)
        case .time:
            DurationField(seconds: $set.seconds)
        case .bodyweight:
            IntField(value: $set.reps, width: 56)
            SecondaryText("rép.", size: 11)
        }
    }
}

private struct AddExerciseRow: View {
    var onAdd: (String, ExerciseMode) -> Void
    @State private var name = ""
    @State private var mode = ExerciseMode.weight

    var body: some View {
        HStack(spacing: 8) {
            TextField("Ajouter un exercice", text: $name)
                .textFieldStyle(ThemedFieldStyle())
                .onSubmit(add)
            ExerciseModePicker(mode: $mode)
            RoundAddButton(size: 30, action: add)
                .disabled(trimmed.isEmpty)
                .opacity(trimmed.isEmpty ? 0.4 : 1)
        }
    }

    private var trimmed: String { name.trimmingCharacters(in: .whitespaces) }

    private func add() {
        guard !trimmed.isEmpty else { return }
        onAdd(trimmed, mode)
        name = ""
    }
}
