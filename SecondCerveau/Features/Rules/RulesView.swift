import SwiftData
import SwiftUI

/// Onglet Règles : règles journalières personnelles, checklist du jour et suivi des jours respectés.
struct RulesView: View {
    @Environment(\.isCompactLayout) private var compact
    @Query(sort: \DailyRule.order) private var rules: [DailyRule]
    @State private var day = Date.now.startOfDay
    @State private var month = Date.now.startOfMonth
    @State private var creating = false

    var body: some View {
        let tracker = RuleTracker(rules: rules.map(\.snapshot))
        PageScroll {
            HStack {
                Text("Mes règles du jour").font(.system(size: compact ? 22 : 26, weight: .medium))
                Spacer()
                RoundAddButton(size: 32) { creating = true }
            }

            RulesHeroCard(tracker: tracker, activeCount: rules.filter { !$0.isArchived }.count)

            AdaptiveColumns {
                RuleChecklistCard(day: $day, rules: rules, tracker: tracker, onCreate: { creating = true })
                    .frame(maxWidth: .infinity)
                RuleHistoryCard(month: $month, selectedDay: $day, tracker: tracker)
                    .frame(maxWidth: compact ? .infinity : 380)
            }

            RuleListCard(rules: rules, onCreate: { creating = true })
            FooterHint(text: "Une journée est respectée quand toutes ses règles sont cochées. Les jours sans règle ne cassent pas la série.")
        }
        .sheet(isPresented: $creating) {
            ThemeHost { RuleEditor(rule: nil) }
        }
    }
}

// MARK: - Héros

private struct RulesHeroCard: View {
    @Environment(\.theme) private var theme
    @Environment(\.isCompactLayout) private var compact
    var tracker: RuleTracker
    var activeCount: Int

    var body: some View {
        let streak = tracker.currentStreak()
        Card(padding: compact ? 20 : 26) {
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .center, spacing: 24) {
                    streakBlock(streak)
                    Spacer(minLength: 10)
                    tiles.frame(maxWidth: 560)
                }
                VStack(alignment: .leading, spacing: 18) {
                    streakBlock(streak)
                    tiles
                }
            }
        }
    }

    private func streakBlock(_ streak: Int) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            SecondaryText("Série en cours", size: 12)
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Image(systemName: "flame.fill")
                    .font(.system(size: 30))
                    .foregroundStyle(streak > 0 ? theme.palette.progress.color : theme.palette.textSecondary.opacity(0.4).color)
                Text("\(streak)")
                    .font(.system(size: 54, weight: .bold))
                    .monospacedDigit()
                    .contentTransition(.numericText())
                Text(streak > 1 ? "jours" : "jour").font(.system(size: 18, weight: .medium))
            }
            SecondaryText(message(streak), size: 12)
        }
    }

    private var tiles: some View {
        let rate = tracker.successRate()
        return HStack(spacing: 10) {
            StatTile(title: "Meilleure série", value: "\(tracker.bestStreak()) j")
            StatTile(title: "Jours respectés", value: "\(tracker.respectedDays())")
            StatTile(title: "Réussite 30 j", value: rate.map { "\(Int(($0 * 100).rounded())) %" } ?? "—")
            if !compact { StatTile(title: "Règles actives", value: "\(activeCount)") }
        }
    }

    private func message(_ streak: Int) -> String {
        if activeCount == 0 { return "Définis tes règles pour commencer le suivi." }
        switch streak {
        case 0: return "Coche toutes tes règles aujourd'hui pour lancer une série."
        case 1: return "Bon début, continue demain."
        case 2...6: return "Belle lancée, tiens bon."
        default: return "Impressionnant, ne lâche rien."
        }
    }
}

/// Petite tuile de statistique (fond de champ, libellé gris, valeur).
struct StatTile: View {
    @Environment(\.theme) private var theme
    var title: String
    var value: String

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            SecondaryText(title, size: 10)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            Text(value)
                .font(.system(size: 17, weight: .semibold))
                .monospacedDigit()
                .lineLimit(1)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: theme.innerRadius, style: .continuous).fill(theme.palette.field.color))
    }
}

// MARK: - Checklist du jour

/// Liste des règles d'un jour, à cocher. Réutilisée sur l'écran Aujourd'hui.
struct RuleChecklist: View {
    @Environment(\.theme) private var theme
    @Environment(\.modelContext) private var context
    var day: Date
    var rules: [DailyRule]
    var showMenu = true
    @State private var editing: DailyRule?

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            ForEach(rules) { rule in
                HStack(spacing: 10) {
                    CheckButton(state: rule.isDone(on: day) ? .done : .todo) { toggle(rule) }
                    VStack(alignment: .leading, spacing: 1) {
                        Text(rule.title)
                            .font(.system(size: 14))
                            .foregroundStyle(rule.isDone(on: day) ? theme.palette.textSecondary.color : theme.palette.textPrimary.color)
                        if !rule.detail.isEmpty { SecondaryText(rule.detail, size: 11) }
                    }
                    Spacer(minLength: 4)
                    if showMenu {
                        RowMenu {
                            Button("Modifier", systemImage: "pencil") { editing = rule }
                            Button("Archiver", systemImage: "archivebox") { rule.archivedAt = Date.now.startOfDay }
                        }
                    }
                }
                .padding(.vertical, 2)
            }
        }
        .sheet(item: $editing) { rule in
            ThemeHost { RuleEditor(rule: rule) }
        }
    }

    private func toggle(_ rule: DailyRule) {
        if let log = (rule.logs ?? []).first(where: { $0.day.isSameDay(as: day) }) {
            context.delete(log)
        } else {
            context.insert(RuleLog(day: day, rule: rule))
        }
    }
}

private struct RuleChecklistCard: View {
    @Environment(\.theme) private var theme
    @Binding var day: Date
    var rules: [DailyRule]
    var tracker: RuleTracker
    var onCreate: () -> Void

    var body: some View {
        let active = rules.filter { $0.applies(on: day) }
        let result = tracker.result(on: day)
        Card {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 8) {
                    CircleIconButton(systemName: "chevron.left", size: 26) { day = day.adding(days: -1) }
                    Text(day.isToday ? "Aujourd'hui" : day.longDayTitle)
                        .font(.system(size: 17, weight: .semibold))
                    CircleIconButton(systemName: "chevron.right", size: 26) {
                        if !day.isToday { day = day.adding(days: 1) }
                    }
                    .opacity(day.isToday ? 0.3 : 1)
                    Spacer()
                    Text("\(result.done)/\(result.total)")
                        .font(.system(size: 12))
                        .foregroundStyle(theme.palette.textSecondary.color)
                        .monospacedDigit()
                }
                ProgressBar(progress: result.ratio, color: result.isRespected ? theme.palette.success.color : nil)
                statusLine(result)
                if active.isEmpty {
                    if rules.isEmpty {
                        HStack {
                            SecondaryText("Aucune règle pour l'instant. Exemples : « Pas de téléphone au lit », « 10 000 pas », « Pas de sucre ».", size: 12)
                            Spacer()
                            Button("Ajouter une règle", action: onCreate).buttonStyle(PrimaryButtonStyle(fullWidth: false))
                        }
                    } else {
                        EmptyHint(text: "Aucune règle ne s'applique ce jour-là.")
                    }
                }
                RuleChecklist(day: day, rules: active)
            }
        }
    }

    @ViewBuilder
    private func statusLine(_ result: RuleDayResult) -> some View {
        if result.isRespected {
            Label("Journée respectée", systemImage: "checkmark.seal.fill")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(theme.palette.success.color)
        } else if result.total > 0 {
            let left = result.total - result.done
            SecondaryText(left == 1 ? "Encore 1 règle à cocher" : "Encore \(left) règles à cocher", size: 12)
        }
    }
}

// MARK: - Historique

/// Calendrier sombre des jours respectés (comme la carte « Training days » de la vidéo).
private struct RuleHistoryCard: View {
    @Environment(\.theme) private var theme
    @Binding var month: Date
    @Binding var selectedDay: Date
    var tracker: RuleTracker

    var body: some View {
        let p = theme.palette
        let start = month.startOfMonth.startOfWeek
        let lastDay = month.startOfMonth.adding(months: 1).adding(days: -1)
        let weeks = (Calendar.app.dateComponents([.day], from: start, to: lastDay).day ?? 34) / 7 + 1
        let days = (0..<(weeks * 7)).map { start.adding(days: $0) }
        let respectedInMonth = days.filter {
            Calendar.app.isDate($0, equalTo: month, toGranularity: .month) && $0 <= Date.now && tracker.result(on: $0).isRespected
        }.count

        Card(inverted: true) {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text("Historique").font(.system(size: 17, weight: .semibold))
                    Spacer()
                    Button { month = month.adding(months: -1) } label: { Image(systemName: "chevron.left") }
                        .buttonStyle(.plain)
                    Text(month.monthYearTitle).font(.system(size: 12, weight: .medium))
                    Button { month = month.adding(months: 1) } label: { Image(systemName: "chevron.right") }
                        .buttonStyle(.plain)
                }
                let columns = Array(repeating: GridItem(.flexible(), spacing: 6), count: 7)
                // En-têtes dans une grille à part : mêmes dates que la première ligne, donc mêmes identifiants.
                LazyVGrid(columns: columns, spacing: 0) {
                    ForEach(days.prefix(7), id: \.self) { d in
                        Text(String(d.weekdayShort.prefix(2)))
                            .font(.system(size: 10))
                            .opacity(0.6)
                    }
                }
                LazyVGrid(columns: columns, spacing: 8) {
                    ForEach(days, id: \.self) { d in
                        dayDot(d)
                    }
                }
                HStack(spacing: 12) {
                    legend(fill: true, text: "Respectée")
                    legend(fill: false, text: "Partielle")
                    legend(fill: nil, text: "Manquée")
                }
                .font(.system(size: 10))
                .opacity(0.8)
                Text("\(respectedInMonth) jour\(respectedInMonth > 1 ? "s" : "") respecté\(respectedInMonth > 1 ? "s" : "") en \(month.monthYearTitle.lowercased())")
                    .font(.system(size: 11, weight: .medium))
            }
            .foregroundStyle(p.onAccent.color)
        }
    }

    private func dayDot(_ d: Date) -> some View {
        let p = theme.palette
        let inMonth = Calendar.app.isDate(d, equalTo: month, toGranularity: .month)
        let future = d.startOfDay > Date.now.startOfDay
        let r = tracker.result(on: d)
        let selected = d.isSameDay(as: selectedDay)
        return Button {
            if !future { selectedDay = d.startOfDay }
        } label: {
            ZStack {
                if !future && !r.isNeutral {
                    if r.isRespected {
                        Circle().fill(p.success.color)
                    } else if r.done > 0 {
                        Circle().stroke(p.onAccent.opacity(0.2).color, lineWidth: 1.5)
                        Circle().trim(from: 0, to: r.ratio)
                            .stroke(p.success.color, style: StrokeStyle(lineWidth: 2, lineCap: .round))
                            .rotationEffect(.degrees(-90))
                    } else if !d.isToday {
                        Circle().stroke(p.danger.opacity(0.8).color, lineWidth: 1.2)
                    } else {
                        Circle().stroke(p.onAccent.opacity(0.35).color, lineWidth: 1.2)
                    }
                } else {
                    Circle().stroke(p.onAccent.opacity(0.12).color, lineWidth: 1)
                }
                Text("\(d.dayNumber)")
                    .font(.system(size: 10, weight: d.isToday ? .bold : .medium))
                    .foregroundStyle(r.isRespected && !future ? Color.white : p.onAccent.color)
            }
            .frame(width: 28, height: 28)
            .overlay(Circle().strokeBorder(p.onAccent.color, lineWidth: selected ? 1.5 : 0).padding(-3))
            .opacity(inMonth ? 1 : 0.3)
        }
        .buttonStyle(.plain)
        .frame(maxWidth: .infinity)
    }

    private func legend(fill: Bool?, text: String) -> some View {
        let p = theme.palette
        return HStack(spacing: 4) {
            switch fill {
            case .some(true): Circle().fill(p.success.color).frame(width: 8, height: 8)
            case .some(false): Circle().trim(from: 0, to: 0.6).stroke(p.success.color, lineWidth: 1.5).frame(width: 8, height: 8)
            case .none: Circle().stroke(p.danger.color, lineWidth: 1.2).frame(width: 8, height: 8)
            }
            Text(text)
        }
    }
}

// MARK: - Liste des règles

private struct RuleListCard: View {
    @Environment(\.theme) private var theme
    @Environment(\.modelContext) private var context
    var rules: [DailyRule]
    var onCreate: () -> Void
    @State private var editing: DailyRule?
    @State private var showArchived = false

    var body: some View {
        let active = rules.filter { !$0.isArchived }
        let archived = rules.filter(\.isArchived)
        Card {
            VStack(alignment: .leading, spacing: 10) {
                CardHeader(title: "Toutes mes règles", count: "\(active.count) active\(active.count > 1 ? "s" : "")", onAdd: onCreate)
                if active.isEmpty {
                    EmptyHint(text: "Ajoute tes règles avec le bouton +. Elles apparaîtront chaque jour sur Aujourd'hui.")
                }
                ForEach(active) { rule in row(rule) }

                if !archived.isEmpty {
                    Button {
                        withAnimation(.snappy) { showArchived.toggle() }
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: showArchived ? "chevron.down" : "chevron.right").font(.system(size: 9, weight: .semibold))
                            Text("Archivées (\(archived.count))").font(.system(size: 12, weight: .medium))
                        }
                        .foregroundStyle(theme.palette.textSecondary.color)
                    }
                    .buttonStyle(.plain)
                    .padding(.top, 4)
                    if showArchived {
                        ForEach(archived) { rule in row(rule).opacity(0.6) }
                    }
                }
            }
        }
        .sheet(item: $editing) { rule in
            ThemeHost { RuleEditor(rule: rule) }
        }
    }

    private func row(_ rule: DailyRule) -> some View {
        HStack(spacing: 12) {
            Image(systemName: "checkmark.circle")
                .font(.system(size: 15))
                .foregroundStyle(theme.palette.success.color)
            VStack(alignment: .leading, spacing: 2) {
                Text(rule.title).font(.system(size: 14, weight: .medium))
                SecondaryText(subtitle(rule), size: 11)
            }
            Spacer()
            RowMenu {
                Button("Modifier", systemImage: "pencil") { editing = rule }
                if rule.isArchived {
                    Button("Réactiver", systemImage: "arrow.uturn.backward") { rule.archivedAt = nil }
                } else {
                    Button("Archiver", systemImage: "archivebox") { rule.archivedAt = Date.now.startOfDay }
                }
                Divider()
                Button("Supprimer (et son historique)", systemImage: "trash", role: .destructive) { context.delete(rule) }
            }
        }
        .padding(10)
        .background(RoundedRectangle(cornerRadius: theme.innerRadius, style: .continuous).fill(theme.palette.field.opacity(0.6).color))
    }

    private func subtitle(_ rule: DailyRule) -> String {
        var parts = [rule.weekdaysLabel, "depuis le \(rule.startDay.dayMonthShort)"]
        if let archived = rule.archivedAt { parts.append("archivée le \(archived.dayMonthShort)") }
        if !rule.detail.isEmpty { parts.insert(rule.detail, at: 0) }
        return parts.joined(separator: " · ")
    }
}

// MARK: - Fiche d'une règle

struct RuleEditor: View {
    @Environment(\.modelContext) private var context
    var rule: DailyRule?

    @State private var title = ""
    @State private var detail = ""
    @State private var mask = WeekdayMask.everyDay
    @State private var startDay = Date.now
    @State private var loaded = false

    var body: some View {
        SheetScaffold(title: rule == nil ? "Nouvelle règle" : "Modifier la règle",
                      canSave: !title.trimmingCharacters(in: .whitespaces).isEmpty,
                      onSave: save,
                      onDelete: rule.map { r in { context.delete(r) } }) {
            FieldLabel("Règle")
            TextField("Ex. Pas de téléphone au lit", text: $title).textFieldStyle(ThemedFieldStyle())
            FieldLabel("Précision")
            TextField("Facultatif", text: $detail).textFieldStyle(ThemedFieldStyle())
            FieldLabel("Jours où elle s'applique")
            WeekdayPicker(mask: $mask)
            DatePicker("Compte à partir du", selection: $startDay, in: ...Date.now, displayedComponents: .date)
                .font(.system(size: 13))
            SecondaryText("Les jours avant cette date ne sont pas pris en compte dans le suivi.", size: 11)
        }
        .environment(\.locale, AppLocale.current)
        .onAppear {
            guard !loaded else { return }
            loaded = true
            guard let rule else { return }
            title = rule.title
            detail = rule.detail
            mask = rule.weekdaysMask
            startDay = rule.startDay
        }
    }

    private func save() {
        let target = rule ?? DailyRule(title: "")
        target.title = title.trimmingCharacters(in: .whitespaces)
        target.detail = detail
        target.weekdaysMask = mask
        target.startDay = startDay.startOfDay
        if rule == nil {
            target.order = Int(Date.now.timeIntervalSince1970)
            context.insert(target)
        }
    }
}
