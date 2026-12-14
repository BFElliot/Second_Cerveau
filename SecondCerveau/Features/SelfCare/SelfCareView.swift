import SwiftData
import SwiftUI

/// Onglet Soins : routines étape par étape, type de jour, inventaire des produits.
struct SelfCareView: View {
    @Environment(\.isCompactLayout) private var compact
    @Query(sort: \CareRoutine.order) private var routines: [CareRoutine]
    @Query(sort: \CareDayType.order) private var dayTypes: [CareDayType]
    @Query private var overrides: [CareDayOverride]
    @Query(sort: \CareProduct.name) private var products: [CareProduct]
    @Query private var stepLogs: [CareStepLog]
    @State private var day = Date.now.startOfDay
    @State private var creatingRoutine = false
    @State private var editingCycle = false
    @State private var editingRoutine: CareRoutine?
    @State private var guidedRoutine: CareRoutine?

    private func typeID(on date: Date) -> UUID? {
        CarePlanner.dayTypeID(on: date, types: dayTypes.map(\.snapshot), choices: overrides.map(\.choice))
    }

    var body: some View {
        let _ = stepLogs.count // recalcul quand on coche une étape
        let currentType = typeID(on: day).flatMap { id in dayTypes.first { $0.typeID == id } }
        PageScroll {
            HStack {
                Text("Mes soins").font(.system(size: compact ? 22 : 26, weight: .medium))
                Spacer()
                Button("Nouvelle routine", systemImage: "plus") { creatingRoutine = true }
                    .buttonStyle(SoftButtonStyle())
            }

            CareDayHero(day: $day, dayType: currentType, dayTypes: dayTypes,
                        typeFor: { date in typeID(on: date).flatMap { id in dayTypes.first { $0.typeID == id } } },
                        override: overrides.first { $0.day.isSameDay(as: day) },
                        routines: routines,
                        onEditCycle: { editingCycle = true })

            AdaptiveColumns {
                VStack(spacing: 16) {
                    ForEach(routines) { routine in
                        RoutineCareCard(routine: routine, day: day, dayTypeID: currentType?.typeID,
                                        dayTypes: dayTypes, products: products)
                    }
                    if routines.isEmpty {
                        Card { EmptyHint(text: "Aucune routine. Crée ta routine du matin, du soir ou des cheveux, étape par étape.") }
                    }
                }
                .frame(maxWidth: .infinity)
                CareProductsCard(products: products)
                    .frame(maxWidth: compact ? .infinity : 400)
            }
            FooterHint(text: "Une étape peut être réservée à certains types de jour (exfoliation, rétinol…) : elle n'apparaît que ces jours-là. Un produit presque vide passe tout seul « à racheter ».")
        }
        .sheet(isPresented: $creatingRoutine) {
            ThemeHost { CareRoutineEditor(routine: nil, products: products, dayTypes: dayTypes, order: routines.count) }
        }
        .sheet(isPresented: $editingCycle) {
            ThemeHost { CareCycleEditor(dayTypes: dayTypes) }
        }
        .sheet(item: $editingRoutine) { routine in
            ThemeHost { CareRoutineEditor(routine: routine, products: products, dayTypes: dayTypes, order: routine.order) }
        }
        .sheet(item: $guidedRoutine) { routine in
            ThemeHost {
                GuidedRoutineSheet(routine: routine, day: day,
                                   steps: routine.steps(for: typeID(on: day)))
            }
        }
        .onAppear(perform: applyLaunchArguments)
    }

    /// Argument de test `-sheet routine|cycle|guided` : ouvre une fiche au lancement.
    private func applyLaunchArguments() {
        switch LaunchArgs.value(after: "-sheet") {
        case "routine": editingRoutine = routines.first { $0.kind == .evening } ?? routines.first
        case "cycle": editingCycle = true
        case "guided": guidedRoutine = routines.first
        default: break
        }
    }
}

// MARK: - Type du jour

private struct CareDayHero: View {
    @Environment(\.theme) private var theme
    @Environment(\.isCompactLayout) private var compact
    @Environment(\.modelContext) private var context
    @Binding var day: Date
    var dayType: CareDayType?
    var dayTypes: [CareDayType]
    var typeFor: (Date) -> CareDayType?
    var override: CareDayOverride?
    var routines: [CareRoutine]
    var onEditCycle: () -> Void

    var body: some View {
        let color = dayType.map { $0.color.color(in: theme.palette).color } ?? theme.palette.textSecondary.color
        let steps = routines.filter { $0.applies(on: day) }.flatMap { $0.steps(for: dayType?.typeID) }
        let done = steps.filter { $0.isDone(on: day) }.count
        Card(padding: compact ? 20 : 26) {
            VStack(alignment: .leading, spacing: 18) {
                HStack(alignment: .center, spacing: 16) {
                    VStack(alignment: .leading, spacing: 8) {
                        SecondaryText(day.isToday ? "Aujourd'hui · \(day.dayMonthShort)" : day.longDayTitle, size: 13)
                        HStack(spacing: 10) {
                            Circle().fill(color).frame(width: 14, height: 14)
                            Text(dayType?.name ?? "Jour classique")
                                .font(.system(size: compact ? 26 : 32, weight: .bold))
                        }
                        SecondaryText(subtitle, size: 12)
                    }
                    Spacer(minLength: 8)
                    ProgressRing(progress: steps.isEmpty ? 0 : Double(done) / Double(steps.count),
                                 size: compact ? 70 : 90, lineWidth: 6, tint: color) {
                        VStack(spacing: 0) {
                            Text("\(done)/\(steps.count)").font(.system(size: compact ? 15 : 18, weight: .bold)).monospacedDigit()
                            SecondaryText("étapes", size: 10)
                        }
                    }
                }
                HStack(spacing: 8) {
                    typeMenu
                    Button("Cycle de la semaine", systemImage: "arrow.triangle.2.circlepath", action: onEditCycle)
                        .buttonStyle(SoftButtonStyle())
                        .fixedSize()
                }
                weekStrip
            }
        }
    }

    private var subtitle: String {
        if let dayType {
            return dayType.notes.isEmpty ? "Les étapes propres à ce type de jour s'ajoutent à tes routines." : dayType.notes
        }
        return "Pas de soin particulier : seulement les étapes de base."
    }

    private var typeMenu: some View {
        Menu {
            Button { setChoice(nil, remove: true) } label: {
                Label("Selon le cycle", systemImage: override == nil ? "checkmark" : "arrow.triangle.2.circlepath")
            }
            Button { setChoice(nil, remove: false) } label: {
                Label("Jour classique", systemImage: override != nil && override?.typeID == nil ? "checkmark" : "circle")
            }
            Divider()
            ForEach(dayTypes) { type in
                Button { setChoice(type.typeID, remove: false) } label: {
                    if override?.typeID == type.typeID {
                        Label(type.name, systemImage: "checkmark")
                    } else {
                        Text(type.name)
                    }
                }
            }
        } label: {
            HStack(spacing: 4) {
                Text(day.isToday ? "Type d'aujourd'hui" : "Type de ce jour").font(.system(size: 12, weight: .medium))
                Image(systemName: "chevron.down").font(.system(size: 9, weight: .semibold))
            }
            .foregroundStyle(theme.palette.textPrimary.color)
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .background(Capsule().fill(theme.palette.field.color))
            .overlay(Capsule().strokeBorder(theme.palette.cardBorder.color))
        }
        .menuStyle(.button)
        .buttonStyle(.plain)
        .menuIndicator(.hidden)
        .fixedSize()
    }

    private func setChoice(_ id: UUID?, remove: Bool) {
        withAnimation(.snappy) {
            if remove {
                if let override { context.delete(override) }
            } else if let override {
                override.typeID = id
            } else {
                context.insert(CareDayOverride(day: day, typeID: id))
            }
        }
    }

    private var weekStrip: some View {
        HStack(spacing: 6) {
            if !compact {
                CircleIconButton(systemName: "chevron.left") { withAnimation(.snappy) { day = day.adding(days: -7) } }
            }
            ForEach(day.weekDays, id: \.self) { d in
                let type = typeFor(d)
                let selected = d.isSameDay(as: day)
                let tint = type.map { $0.color.color(in: theme.palette).color } ?? .clear
                Button { withAnimation(.snappy) { day = d } } label: {
                    VStack(spacing: 3) {
                        Text(d.weekdayShort).font(.system(size: 11))
                        Text("\(d.dayNumber)").font(.system(size: 15, weight: .semibold)).monospacedDigit()
                        Text(type?.name ?? "—")
                            .font(.system(size: 9.5, weight: .medium))
                            .lineLimit(1)
                            .minimumScaleFactor(0.6)
                        Capsule().fill(tint).frame(height: 3).padding(.horizontal, 8)
                    }
                    .foregroundStyle(selected ? theme.palette.onAccent.color : theme.palette.textPrimary.color)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
                    .background(RoundedRectangle(cornerRadius: theme.innerRadius, style: .continuous)
                        .fill(selected ? theme.palette.accent.color : theme.palette.field.color))
                    .overlay(alignment: .topTrailing) {
                        if d.isToday && !selected {
                            Circle().fill(theme.palette.progress.color).frame(width: 5, height: 5).padding(6)
                        }
                    }
                }
                .buttonStyle(.plain)
            }
            if !compact {
                CircleIconButton(systemName: "chevron.right") { withAnimation(.snappy) { day = day.adding(days: 7) } }
            }
        }
    }
}

// MARK: - Routine

private struct RoutineCareCard: View {
    @Environment(\.theme) private var theme
    @Environment(\.modelContext) private var context
    var routine: CareRoutine
    var day: Date
    var dayTypeID: UUID?
    var dayTypes: [CareDayType]
    var products: [CareProduct]
    @State private var editing = false
    @State private var guided = false

    var body: some View {
        let scheduled = routine.applies(on: day)
        let steps = routine.steps(for: dayTypeID)
        let hidden = routine.sortedSteps.count - steps.count
        let done = steps.filter { $0.isDone(on: day) }.count
        let complete = !steps.isEmpty && done == steps.count
        Card {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 8) {
                    Image(systemName: routine.kind.icon)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(theme.palette.progress.color)
                    Text(routine.name).font(.system(size: 17, weight: .semibold))
                    if complete {
                        Image(systemName: "checkmark.seal.fill").foregroundStyle(theme.palette.success.color)
                    }
                    Spacer()
                    if scheduled && !steps.isEmpty {
                        Text("\(done)/\(steps.count)").font(.system(size: 12)).monospacedDigit()
                            .foregroundStyle(theme.palette.textSecondary.color)
                    }
                    RowMenu {
                        Button("Modifier la routine", systemImage: "pencil") { editing = true }
                        if scheduled && !steps.isEmpty {
                            Button("Faire pas à pas", systemImage: "play.fill") { guided = true }
                        }
                        Divider()
                        Button("Supprimer", systemImage: "trash", role: .destructive) { context.delete(routine) }
                    }
                }
                if !scheduled {
                    SecondaryText("Pas prévue ce jour · \(routine.weekdaysLabel)", size: 12)
                } else {
                    if !steps.isEmpty {
                        ProgressBar(progress: Double(done) / Double(steps.count),
                                    color: complete ? theme.palette.success.color : theme.palette.progress.color)
                    }
                    ForEach(Array(steps.enumerated()), id: \.element.id) { index, step in
                        CareStepRow(index: index + 1, step: step, day: day, dayTypes: dayTypes)
                    }
                    if steps.isEmpty {
                        EmptyHint(text: "Aucune étape ce jour-là. Ajoute-en avec « Modifier la routine ».")
                    }
                    if hidden > 0 {
                        SecondaryText("\(hidden) étape\(hidden > 1 ? "s" : "") réservée\(hidden > 1 ? "s" : "") à d'autres types de jour", size: 11)
                    }
                    if !steps.isEmpty && !complete {
                        Button("Faire pas à pas", systemImage: "play.fill") { guided = true }
                            .buttonStyle(SoftButtonStyle())
                    }
                }
            }
        }
        .sheet(isPresented: $editing) {
            ThemeHost { CareRoutineEditor(routine: routine, products: products, dayTypes: dayTypes, order: routine.order) }
        }
        .sheet(isPresented: $guided) {
            ThemeHost { GuidedRoutineSheet(routine: routine, day: day, steps: steps) }
        }
    }
}

struct CareStepRow: View {
    @Environment(\.theme) private var theme
    @Environment(\.modelContext) private var context
    var index: Int
    var step: CareStep
    var day: Date
    var dayTypes: [CareDayType]

    var body: some View {
        let done = step.isDone(on: day)
        HStack(alignment: .top, spacing: 10) {
            CheckButton(state: done ? .done : .todo) { CareActions.toggle(step, on: day, in: context) }
            VStack(alignment: .leading, spacing: 4) {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text("\(index).").font(.system(size: 12, weight: .semibold)).monospacedDigit()
                        .foregroundStyle(theme.palette.textSecondary.color)
                    Text(step.title)
                        .font(.system(size: 14))
                        .strikethrough(done, color: theme.palette.textSecondary.color)
                        .foregroundStyle(done ? theme.palette.textSecondary.color : theme.palette.textPrimary.color)
                }
                if !step.detail.isEmpty {
                    SecondaryText(step.detail, size: 11)
                }
                let types = dayTypes.filter { step.dayTypeIDs.contains($0.typeID) }
                if step.product != nil || step.minutes > 0 || !types.isEmpty {
                    FlowLayout(spacing: 5) {
                        if let product = step.product {
                            StepTag(text: product.name, icon: "drop", color: theme.palette.textSecondary.color,
                                    alert: product.showsRestockBadge)
                        }
                        if step.minutes > 0 {
                            StepTag(text: "\(step.minutes) min", icon: "timer", color: theme.palette.textSecondary.color)
                        }
                        ForEach(types) { type in
                            StepTag(text: type.name, icon: nil, color: type.color.color(in: theme.palette).color)
                        }
                    }
                }
            }
            Spacer(minLength: 0)
        }
        .padding(.vertical, 2)
    }
}

private struct StepTag: View {
    @Environment(\.theme) private var theme
    var text: String
    var icon: String?
    var color: Color
    var alert = false

    var body: some View {
        HStack(spacing: 3) {
            if let icon { Image(systemName: icon).font(.system(size: 8)) }
            Text(text).font(.system(size: 10, weight: .medium)).lineLimit(1)
            if alert {
                Circle().fill(theme.palette.progress.color).frame(width: 5, height: 5)
                    .help("Produit à racheter")
            }
        }
        .foregroundStyle(color)
        .padding(.horizontal, 7)
        .padding(.vertical, 3)
        .background(Capsule().fill(color.opacity(0.12)))
    }
}

enum CareActions {
    static func toggle(_ step: CareStep, on day: Date, in context: ModelContext) {
        withAnimation(.snappy) {
            let logs = (step.logs ?? []).filter { $0.day.isSameDay(as: day) }
            if logs.isEmpty {
                context.insert(CareStepLog(day: day, step: step))
            } else {
                logs.forEach(context.delete)
            }
        }
    }
}

// MARK: - Produits

private struct CareProductsCard: View {
    var products: [CareProduct]
    @State private var onlyRestock = false
    @State private var editing: CareProduct?
    @State private var creating = false

    var body: some View {
        let restock = products.filter(\.showsRestockBadge)
        let shown = onlyRestock ? restock : products
        Card {
            VStack(alignment: .leading, spacing: 12) {
                CardHeader(title: "Produits", count: products.isEmpty ? nil : "\(products.count)", onAdd: { creating = true })
                SegmentedPills(options: [(false, "Tous"), (true, restock.isEmpty ? "À racheter" : "À racheter · \(restock.count)")],
                               selection: $onlyRestock)
                if shown.isEmpty {
                    EmptyHint(text: onlyRestock ? "Rien à racheter pour l'instant." : "Ajoute tes produits pour savoir ce qu'il reste.")
                }
                ForEach(CareProductCategory.allCases) { category in
                    let items = shown.filter { $0.category == category }.sorted { $0.name.frenchPrecedes($1.name) }
                    if !items.isEmpty {
                        SecondaryText(category.label.uppercased(), size: 10).padding(.top, 4)
                        ForEach(items) { product in
                            CareProductRow(product: product) { editing = product }
                        }
                    }
                }
            }
        }
        .sheet(item: $editing) { product in ThemeHost { CareProductEditor(product: product) } }
        .sheet(isPresented: $creating) { ThemeHost { CareProductEditor(product: nil) } }
    }
}

private struct CareProductRow: View {
    @Environment(\.theme) private var theme
    @Environment(\.modelContext) private var context
    @Bindable var product: CareProduct
    var onEdit: () -> Void
    @State private var addedToList = false

    var body: some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text(product.name).font(.system(size: 14)).lineLimit(1)
                    if product.showsRestockBadge { RestockBadge() }
                }
                SecondaryText(addedToList ? "Ajouté à la liste de courses" : details, size: 11).lineLimit(1)
            }
            Spacer(minLength: 6)
            LevelBars(level: product.level)
            RowMenu {
                Picker("Niveau", selection: $product.level) {
                    ForEach(ProductLevel.allCases) { Text($0.label).tag($0) }
                }
                Button(product.needsRestock ? "Retirer de « à racheter »" : "Marquer à racheter", systemImage: "cart") {
                    product.needsRestock.toggle()
                }
                Button("Racheté : remettre à plein", systemImage: "arrow.clockwise") {
                    withAnimation {
                        product.level = .full
                        product.needsRestock = false
                        product.openedAt = nil
                    }
                }
                Button("Ajouter à la liste de courses", systemImage: "cart.badge.plus", action: addToGroceries)
                Divider()
                Button("Modifier", systemImage: "pencil", action: onEdit)
                Button("Supprimer", systemImage: "trash", role: .destructive) { context.delete(product) }
            }
        }
        .contentShape(Rectangle())
        .onTapGesture(perform: onEdit)
        .task(id: addedToList) {
            guard addedToList else { return }
            try? await Task.sleep(for: .seconds(2))
            addedToList = false
        }
    }

    private var details: String {
        var parts: [String] = []
        if !product.brand.isEmpty { parts.append(product.brand) }
        parts.append(product.level.label)
        if let opened = product.openedAt { parts.append("ouvert le \(opened.dayMonthShort)") }
        return parts.joined(separator: " · ")
    }

    /// Ajoute le produit aux articles hors repas de la semaine (onglet Courses).
    private func addToGroceries() {
        let week = Date.now.startOfWeek
        let meals = (try? context.fetch(FetchDescriptor<PlannedMeal>())) ?? []
        let meal = meals.first { $0.slot == .extra && $0.day.isSameDay(as: week) }
            ?? { let m = PlannedMeal(day: week, slot: .extra); context.insert(m); return m }()
        let item = MealItem(name: product.brand.isEmpty ? product.name : "\(product.name) (\(product.brand))", quantity: 1, unit: .piece)
        context.insert(item)
        item.meal = meal
        withAnimation { addedToList = true }
    }
}

struct RestockBadge: View {
    @Environment(\.theme) private var theme

    var body: some View {
        Text("À racheter")
            .font(.system(size: 9.5, weight: .bold))
            .foregroundStyle(.white)
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(Capsule().fill(theme.palette.progress.color))
    }
}

struct LevelBars: View {
    @Environment(\.theme) private var theme
    var level: ProductLevel

    var body: some View {
        let color: Color = switch level {
        case .full, .opened: theme.palette.success.color
        case .low: theme.palette.warning.color
        case .empty: theme.palette.danger.color
        }
        HStack(spacing: 2) {
            ForEach(0..<4, id: \.self) { i in
                RoundedRectangle(cornerRadius: 1.5)
                    .fill(i < level.bars ? color : theme.palette.textSecondary.opacity(0.2).color)
                    .frame(width: 5, height: 14)
            }
        }
        .help(level.label)
        .accessibilityLabel("Niveau : \(level.label)")
    }
}
