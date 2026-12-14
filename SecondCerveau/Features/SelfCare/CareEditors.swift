import SwiftData
import SwiftUI

// MARK: - Routine

struct CareRoutineEditor: View {
    @Environment(\.theme) private var theme
    @Environment(\.modelContext) private var context
    var routine: CareRoutine?
    var products: [CareProduct]
    var dayTypes: [CareDayType]
    var order: Int

    struct StepDraft: Identifiable {
        var id = UUID()
        var step: CareStep?
        var title = ""
        var detail = ""
        var minutes = 0
        var productID: PersistentIdentifier?
        var types: Set<UUID> = []
    }

    @State private var name = ""
    @State private var kind = CareRoutineKind.morning
    @State private var mask = WeekdayMask.everyDay
    @State private var drafts: [StepDraft] = []
    @State private var loaded = false

    var body: some View {
        SheetScaffold(title: routine == nil ? "Nouvelle routine" : "Modifier la routine",
                      canSave: !name.trimmingCharacters(in: .whitespaces).isEmpty,
                      onSave: save,
                      onDelete: routine.map { r in { context.delete(r) } }) {
            FieldLabel("Nom")
            TextField("Ex. : Routine du soir", text: $name).textFieldStyle(ThemedFieldStyle())
            FieldLabel("Moment")
            HStack(spacing: 6) {
                ForEach(CareRoutineKind.allCases) { k in
                    Chip(label: k.label, isSelected: kind == k) {
                        if name.isEmpty || CareRoutineKind.allCases.contains(where: { name == defaultName($0) }) { name = defaultName(k) }
                        kind = k
                    }
                }
            }
            FieldLabel("Jours")
            WeekdayPicker(mask: $mask)

            FieldLabel("Étapes, dans l'ordre")
            VStack(spacing: 10) {
                ForEach($drafts) { $draft in
                    StepDraftEditor(draft: $draft,
                                    number: (drafts.firstIndex { $0.id == draft.id } ?? 0) + 1,
                                    products: products, dayTypes: dayTypes,
                                    onMove: { move(draft.id, by: $0) },
                                    onDelete: { drafts.removeAll { $0.id == draft.id } })
                }
            }
            Button("Ajouter une étape", systemImage: "plus") { drafts.append(StepDraft()) }
                .buttonStyle(SoftButtonStyle())
            SecondaryText("Sans type de jour coché, l'étape revient tous les jours. Coche « Exfoliation » pour une étape réservée aux soirs d'exfoliation.", size: 11)
        }
        .onAppear(perform: load)
    }

    private func defaultName(_ k: CareRoutineKind) -> String {
        switch k {
        case .morning: "Routine du matin"
        case .evening: "Routine du soir"
        case .hair: "Cheveux"
        case .other: "Routine"
        }
    }

    private func move(_ id: UUID, by offset: Int) {
        guard let i = drafts.firstIndex(where: { $0.id == id }) else { return }
        let j = i + offset
        guard drafts.indices.contains(j) else { return }
        withAnimation(.snappy) { drafts.swapAt(i, j) }
    }

    private func load() {
        guard !loaded else { return }
        loaded = true
        guard let routine else {
            name = defaultName(.morning)
            drafts = [StepDraft()]
            return
        }
        name = routine.name
        kind = routine.kind
        mask = routine.weekdaysMask
        drafts = routine.sortedSteps.map {
            StepDraft(step: $0, title: $0.title, detail: $0.detail, minutes: $0.minutes,
                      productID: $0.product?.persistentModelID, types: $0.dayTypeIDs)
        }
    }

    private func save() {
        let target = routine ?? CareRoutine(name: "", kind: kind, order: order)
        target.name = name.trimmingCharacters(in: .whitespaces)
        target.kind = kind
        target.weekdaysMask = mask
        if routine == nil { context.insert(target) }

        let kept = drafts.filter { !$0.title.trimmingCharacters(in: .whitespaces).isEmpty }
        let keptSteps = Set(kept.compactMap { $0.step?.persistentModelID })
        for old in target.steps ?? [] where !keptSteps.contains(old.persistentModelID) {
            context.delete(old)
        }
        for (i, draft) in kept.enumerated() {
            let step = draft.step ?? {
                let s = CareStep(title: "")
                context.insert(s)
                return s
            }()
            step.title = draft.title.trimmingCharacters(in: .whitespaces)
            step.detail = draft.detail
            step.minutes = draft.minutes
            step.order = i
            step.dayTypeIDs = draft.types
            step.product = products.first { $0.persistentModelID == draft.productID }
            step.routine = target
        }
    }
}

private struct StepDraftEditor: View {
    @Environment(\.theme) private var theme
    @Binding var draft: CareRoutineEditor.StepDraft
    var number: Int
    var products: [CareProduct]
    var dayTypes: [CareDayType]
    var onMove: (Int) -> Void
    var onDelete: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Text("\(number)")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(theme.palette.onAccent.color)
                    .frame(width: 22, height: 22)
                    .background(Circle().fill(theme.palette.accent.color))
                TextField("Étape (ex. : nettoyant doux)", text: $draft.title).textFieldStyle(ThemedFieldStyle())
                iconButton("arrow.up") { onMove(-1) }
                iconButton("arrow.down") { onMove(1) }
                iconButton("trash", tint: theme.palette.danger.color, action: onDelete)
            }
            TextField("Détail (facultatif)", text: $draft.detail).textFieldStyle(ThemedFieldStyle())
            HStack(spacing: 10) {
                Stepper(value: $draft.minutes, in: 0...60) {
                    Text(draft.minutes == 0 ? "Sans durée" : "\(draft.minutes) min").font(.system(size: 13))
                }
                .fixedSize()
                Spacer()
                productMenu
            }
            if !dayTypes.isEmpty {
                FlowLayout(spacing: 6) {
                    Chip(label: "Tous les jours", isSelected: draft.types.isEmpty) { draft.types = [] }
                    ForEach(dayTypes) { type in
                        Chip(label: type.name, dot: type.color.color(in: theme.palette).color,
                             isSelected: draft.types.contains(type.typeID)) {
                            if draft.types.contains(type.typeID) { draft.types.remove(type.typeID) } else { draft.types.insert(type.typeID) }
                        }
                    }
                }
            }
        }
        .padding(12)
        .background(RoundedRectangle(cornerRadius: theme.innerRadius, style: .continuous).fill(theme.palette.field.opacity(0.5).color))
    }

    private var productMenu: some View {
        let selected = products.first { $0.persistentModelID == draft.productID }
        return Menu {
            Button("Aucun produit") { draft.productID = nil }
            ForEach(products.sorted { $0.name.frenchPrecedes($1.name) }) { product in
                Button(product.name) { draft.productID = product.persistentModelID }
            }
        } label: {
            HStack(spacing: 4) {
                Image(systemName: "drop").font(.system(size: 10))
                Text(selected?.name ?? "Produit").font(.system(size: 12)).lineLimit(1)
                Image(systemName: "chevron.down").font(.system(size: 8))
            }
            .foregroundStyle(selected == nil ? theme.palette.textSecondary.color : theme.palette.textPrimary.color)
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(Capsule().fill(theme.palette.card.opacity(1).color))
        }
        .menuStyle(.button)
        .buttonStyle(.plain)
        .menuIndicator(.hidden)
        .fixedSize()
    }

    private func iconButton(_ icon: String, tint: Color? = nil, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon).font(.system(size: 11, weight: .semibold))
                .foregroundStyle(tint ?? theme.palette.textSecondary.color)
                .frame(width: 24, height: 24)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Produit

struct CareProductEditor: View {
    @Environment(\.modelContext) private var context
    var product: CareProduct?

    @State private var name = ""
    @State private var brand = ""
    @State private var category = CareProductCategory.face
    @State private var level = ProductLevel.full
    @State private var needsRestock = false
    @State private var hasOpened = false
    @State private var openedAt = Date.now
    @State private var notes = ""
    @State private var loaded = false

    var body: some View {
        SheetScaffold(title: product == nil ? "Nouveau produit" : "Modifier le produit",
                      canSave: !name.trimmingCharacters(in: .whitespaces).isEmpty,
                      onSave: save,
                      onDelete: product.map { p in { context.delete(p) } }) {
            FieldLabel("Produit")
            TextField("Ex. : sérum vitamine C", text: $name).textFieldStyle(ThemedFieldStyle())
            FieldLabel("Marque")
            TextField("Facultatif", text: $brand).textFieldStyle(ThemedFieldStyle())
            FieldLabel("Catégorie")
            FlowLayout(spacing: 6) {
                ForEach(CareProductCategory.allCases) { c in
                    Chip(label: c.label, isSelected: category == c) { category = c }
                }
            }
            FieldLabel("Ce qu'il reste")
            HStack(spacing: 6) {
                ForEach(ProductLevel.allCases) { l in
                    Chip(label: l.label, isSelected: level == l) { level = l }
                }
            }
            Toggle("À racheter", isOn: $needsRestock).font(.system(size: 13))
            SecondaryText("Le badge « À racheter » s'affiche aussi tout seul quand le produit est presque vide ou vide.", size: 11)
            Toggle("Date d'ouverture", isOn: $hasOpened).font(.system(size: 13))
            if hasOpened {
                DatePicker("Ouvert le", selection: $openedAt, displayedComponents: .date).font(.system(size: 13))
            }
            FieldLabel("Notes")
            TextField("Utilisation, avis… (facultatif)", text: $notes, axis: .vertical)
                .lineLimit(2...5)
                .textFieldStyle(ThemedFieldStyle())
        }
        .environment(\.locale, AppLocale.current)
        .onAppear(perform: load)
    }

    private func load() {
        guard !loaded else { return }
        loaded = true
        guard let product else { return }
        name = product.name
        brand = product.brand
        category = product.category
        level = product.level
        needsRestock = product.needsRestock
        hasOpened = product.openedAt != nil
        openedAt = product.openedAt ?? .now
        notes = product.notes
    }

    private func save() {
        let target = product ?? CareProduct(name: "")
        target.name = name.trimmingCharacters(in: .whitespaces)
        target.brand = brand.trimmingCharacters(in: .whitespaces)
        target.category = category
        target.level = level
        target.needsRestock = needsRestock
        target.openedAt = hasOpened ? openedAt.startOfDay : nil
        target.notes = notes
        if product == nil { context.insert(target) }
    }
}

// MARK: - Cycle de la semaine

/// Types de jour et leurs jours dans la semaine (modifiés en direct).
struct CareCycleEditor: View {
    @Environment(\.theme) private var theme
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    var dayTypes: [CareDayType]

    var body: some View {
        let conflicts = CarePlanner.conflictingWeekdays(dayTypes.map(\.snapshot))
        VStack(spacing: 0) {
            HStack {
                Text("Cycle de la semaine").font(.system(size: 16, weight: .semibold))
                Spacer()
                Button("Terminé") { dismiss() }.buttonStyle(PrimaryButtonStyle(fullWidth: false))
            }
            .padding(18)
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    SecondaryText("Chaque type de jour ajoute ses propres étapes à tes routines. Choisis ses jours dans la semaine ; un type sans jour se choisit à la demande depuis l'écran Soins.", size: 12)
                    weekPreview
                    if !conflicts.isEmpty {
                        Label("Plusieurs types tombent le même jour (\(conflicts.map { WeekdayMask.name($0) }.joined(separator: ", "))) : le premier de la liste l'emporte.",
                              systemImage: "exclamationmark.triangle")
                            .font(.system(size: 12))
                            .foregroundStyle(theme.palette.warning.color)
                    }
                    ForEach(dayTypes) { type in
                        DayTypeEditorRow(type: type) { delete(type) }
                    }
                    Button("Ajouter un type de jour", systemImage: "plus") {
                        context.insert(CareDayType(name: "Nouveau type", color: .info, order: (dayTypes.map(\.order).max() ?? -1) + 1))
                    }
                    .buttonStyle(SoftButtonStyle())
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 30)
            }
        }
        .background(AppBackground())
        .foregroundStyle(theme.palette.textPrimary.color)
        #if os(macOS)
        .frame(minWidth: 480, minHeight: 520)
        #endif
    }

    private var weekPreview: some View {
        HStack(spacing: 6) {
            ForEach(WeekdayMask.mondayFirst, id: \.weekday) { day in
                let type = dayTypes.sorted { $0.order < $1.order }.first { WeekdayMask.contains($0.weekdaysMask, weekday: day.weekday) }
                VStack(spacing: 4) {
                    Text(day.letter).font(.system(size: 11, weight: .semibold))
                    Text(type?.name ?? "—").font(.system(size: 9.5)).lineLimit(1).minimumScaleFactor(0.6)
                    Capsule().fill(type.map { $0.color.color(in: theme.palette).color } ?? .clear).frame(height: 3)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 8)
                .background(RoundedRectangle(cornerRadius: theme.innerRadius, style: .continuous).fill(theme.palette.field.color))
            }
        }
    }

    private func delete(_ type: CareDayType) {
        // Les étapes réservées à ce type redeviennent des étapes de tous les jours si plus aucun type ne les filtre.
        let steps = (try? context.fetch(FetchDescriptor<CareStep>())) ?? []
        for step in steps where step.dayTypeIDs.contains(type.typeID) {
            var ids = step.dayTypeIDs
            ids.remove(type.typeID)
            step.dayTypeIDs = ids
        }
        let overrides = (try? context.fetch(FetchDescriptor<CareDayOverride>())) ?? []
        for override in overrides where override.typeID == type.typeID { context.delete(override) }
        context.delete(type)
    }
}

private struct DayTypeEditorRow: View {
    @Environment(\.theme) private var theme
    @Bindable var type: CareDayType
    var onDelete: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Circle().fill(type.color.color(in: theme.palette).color).frame(width: 12, height: 12)
                TextField("Nom du type", text: $type.name).textFieldStyle(ThemedFieldStyle())
                Button(action: onDelete) {
                    Image(systemName: "trash").font(.system(size: 12)).foregroundStyle(theme.palette.danger.color)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Supprimer \(type.name)")
            }
            HStack(spacing: 8) {
                ForEach(EventColor.allCases) { color in
                    Button { type.color = color } label: {
                        Circle().fill(color.color(in: theme.palette).color)
                            .frame(width: 20, height: 20)
                            .overlay(Circle().strokeBorder(theme.palette.textPrimary.color, lineWidth: type.color == color ? 2 : 0))
                    }
                    .buttonStyle(.plain)
                }
            }
            WeekdayPicker(mask: $type.weekdaysMask, allowsEmpty: true)
            TextField("Rappel pour ce jour (ex. : pas d'acides)", text: $type.notes).textFieldStyle(ThemedFieldStyle())
        }
        .padding(12)
        .background(RoundedRectangle(cornerRadius: theme.innerRadius, style: .continuous).fill(theme.palette.card.color))
    }
}

// MARK: - Pas à pas

/// Une étape à la fois, avec minuteur pour les étapes qui ont une durée.
struct GuidedRoutineSheet: View {
    @Environment(\.theme) private var theme
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    var routine: CareRoutine
    var day: Date
    var steps: [CareStep]
    @State private var index = 0
    @State private var timerEnd: Date?
    @State private var started = false

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Image(systemName: routine.kind.icon).foregroundStyle(theme.palette.progress.color)
                Text(routine.name).font(.system(size: 16, weight: .semibold))
                Spacer()
                Button("Fermer") { dismiss() }.buttonStyle(SoftButtonStyle())
            }
            .padding(18)
            Spacer(minLength: 10)
            if index < steps.count {
                stepView(steps[index])
            } else {
                finished
            }
            Spacer(minLength: 20)
        }
        .padding(.bottom, 20)
        .background(AppBackground())
        .foregroundStyle(theme.palette.textPrimary.color)
        #if os(macOS)
        .frame(minWidth: 460, minHeight: 520)
        #endif
        .onAppear {
            guard !started else { return }
            started = true
            index = steps.firstIndex { !$0.isDone(on: day) } ?? steps.count
        }
    }

    private func stepView(_ step: CareStep) -> some View {
        VStack(spacing: 16) {
            SecondaryText("ÉTAPE \(index + 1) SUR \(steps.count)", size: 11)
            HStack(spacing: 5) {
                ForEach(steps.indices, id: \.self) { i in
                    Capsule()
                        .fill(i < index || steps[i].isDone(on: day) ? theme.palette.success.color
                              : (i == index ? theme.palette.progress.color : theme.palette.textSecondary.opacity(0.2).color))
                        .frame(width: i == index ? 22 : 8, height: 8)
                }
            }
            Text(step.title)
                .font(.system(size: 30, weight: .bold))
                .multilineTextAlignment(.center)
                .padding(.horizontal, 24)
            if !step.detail.isEmpty {
                SecondaryText(step.detail, size: 14).multilineTextAlignment(.center).padding(.horizontal, 30)
            }
            if let product = step.product {
                HStack(spacing: 6) {
                    Image(systemName: "drop")
                    Text(product.name).font(.system(size: 13, weight: .medium))
                    if product.showsRestockBadge { RestockBadge() }
                }
                .foregroundStyle(theme.palette.textSecondary.color)
            }
            if step.minutes > 0 { timer(step) }
            HStack(spacing: 12) {
                Button("Précédent") {
                    timerEnd = nil
                    withAnimation(.snappy) { index = max(0, index - 1) }
                }
                .buttonStyle(SoftButtonStyle())
                .disabled(index == 0)
                .opacity(index == 0 ? 0.4 : 1)
                Button {
                    if !step.isDone(on: day) { CareActions.toggle(step, on: day, in: context) }
                    timerEnd = nil
                    withAnimation(.snappy) { index += 1 }
                } label: {
                    Label(step.isDone(on: day) ? "Suivant" : "C'est fait", systemImage: "checkmark")
                        .frame(width: 160)
                }
                .buttonStyle(PrimaryButtonStyle(fullWidth: false))
                .keyboardShortcut(.defaultAction)
            }
            .padding(.top, 8)
        }
    }

    private func timer(_ step: CareStep) -> some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            if let end = timerEnd {
                let remaining = max(0, end.timeIntervalSince(context.date))
                VStack(spacing: 4) {
                    Text(remaining > 0 ? PomodoroFormat.clock(remaining) : "Terminé")
                        .font(.system(size: 34, weight: .bold))
                        .monospacedDigit()
                        .foregroundStyle(remaining > 0 ? theme.palette.textPrimary.color : theme.palette.success.color)
                    Button("Arrêter") { timerEnd = nil }.buttonStyle(SoftButtonStyle())
                }
            } else {
                Button("Lancer le minuteur · \(step.minutes) min", systemImage: "timer") {
                    timerEnd = Date.now.addingTimeInterval(TimeInterval(step.minutes * 60))
                }
                .buttonStyle(SoftButtonStyle())
            }
        }
    }

    private var finished: some View {
        VStack(spacing: 14) {
            Image(systemName: "sparkles").font(.system(size: 44)).foregroundStyle(theme.palette.warning.color)
            Text("Routine terminée").font(.system(size: 28, weight: .bold))
            SecondaryText("Toutes les étapes sont cochées pour \(day.isToday ? "aujourd'hui" : day.longDayTitle.lowercased()).", size: 13)
            Button("Fermer") { dismiss() }
                .buttonStyle(PrimaryButtonStyle(fullWidth: false))
                .keyboardShortcut(.defaultAction)
        }
    }
}
