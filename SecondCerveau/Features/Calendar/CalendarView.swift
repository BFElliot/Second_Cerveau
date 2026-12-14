import SwiftData
import SwiftUI

/// Onglet Calendrier : grille du mois, détail du jour, temps forts.
struct CalendarView: View {
    @Environment(\.theme) private var theme
    @Environment(\.isCompactLayout) private var compact
    @Query(sort: \CalendarEvent.start) private var events: [CalendarEvent]
    @Query(sort: \TaskItem.createdAt) private var tasks: [TaskItem]
    @State private var month = Date.now.startOfMonth
    @State private var selected = Date.now.startOfDay
    @State private var creatingOn: Date?
    @State private var editing: CalendarEvent?

    var body: some View {
        PageScroll {
            HStack(spacing: 12) {
                DateNavigator(title: month.monthYearTitle, titleSize: compact ? 20 : 26,
                              onPrevious: { withAnimation(.snappy) { month = month.adding(months: -1) } },
                              onNext: { withAnimation(.snappy) { month = month.adding(months: 1) } },
                              todayLabel: "Ce mois-ci",
                              onToday: {
                                  withAnimation(.snappy) {
                                      month = Date.now.startOfMonth
                                      selected = Date.now.startOfDay
                                  }
                              })
                Spacer(minLength: 0)
                RoundAddButton(size: 32) { creatingOn = selected }
            }

            AdaptiveColumns {
                MonthGrid(month: month, selected: $selected, events: events,
                          onAdd: { creatingOn = $0 }, onOpen: { editing = $0 })
                    .frame(maxWidth: .infinity)
                DayDetailCard(day: selected,
                              events: events.filter { $0.occurs(on: selected) },
                              tasks: tasks.filter { $0.day?.isSameDay(as: selected) == true },
                              onAdd: { creatingOn = selected }, onOpen: { editing = $0 })
                    .frame(maxWidth: compact ? .infinity : 320)
            }

            HighlightsCard(month: month, events: events, onOpen: { editing = $0 })
        }
        .sheet(item: Binding(get: { creatingOn.map(IdentifiedDate.init) }, set: { creatingOn = $0?.date })) { item in
            ThemeHost { EventEditor(event: nil, defaultDay: item.date) }
        }
        .sheet(item: $editing) { event in
            ThemeHost { EventEditor(event: event, defaultDay: event.start) }
        }
    }
}

private struct IdentifiedDate: Identifiable {
    var date: Date
    var id: Date { date }
}

// MARK: - Grille

private struct MonthGrid: View {
    @Environment(\.theme) private var theme
    @Environment(\.isCompactLayout) private var compact
    var month: Date
    @Binding var selected: Date
    var events: [CalendarEvent]
    var onAdd: (Date) -> Void
    var onOpen: (CalendarEvent) -> Void

    var body: some View {
        let start = month.startOfMonth.startOfWeek
        let lastDay = month.startOfMonth.adding(months: 1).adding(days: -1)
        let weeks = (Calendar.app.dateComponents([.day], from: start, to: lastDay).day ?? 34) / 7 + 1
        let days = (0..<(weeks * 7)).map { start.adding(days: $0) }
        let columns = Array(repeating: GridItem(.flexible(), spacing: compact ? 4 : 8), count: 7)
        Card(padding: compact ? 10 : 16) {
            VStack(spacing: compact ? 4 : 8) {
                LazyVGrid(columns: columns, spacing: 0) {
                    ForEach(days.prefix(7), id: \.self) { d in
                        SecondaryText(d.weekdayShort, size: 11).frame(maxWidth: .infinity)
                    }
                }
                LazyVGrid(columns: columns, spacing: compact ? 4 : 8) {
                    ForEach(days, id: \.self) { d in cell(d) }
                }
            }
        }
    }

    private func cell(_ d: Date) -> some View {
        let inMonth = Calendar.app.isDate(d, equalTo: month, toGranularity: .month)
        let isSelected = d.isSameDay(as: selected)
        let dayEvents = events.filter { $0.occurs(on: d) }
        let p = theme.palette
        return VStack(alignment: .leading, spacing: 3) {
            Text("\(d.dayNumber)")
                .font(.system(size: 11, weight: d.isToday ? .bold : .medium))
                .foregroundStyle(d.isToday ? p.onAccent.color : (inMonth ? p.textPrimary.color : p.textSecondary.opacity(0.5).color))
                .frame(width: 20, height: 20)
                .background(Circle().fill(d.isToday ? p.accent.color : .clear))
            if compact {
                HStack(spacing: 2) {
                    ForEach(dayEvents.prefix(3)) { e in
                        Circle().fill(e.color.color(in: p).color).frame(width: 4, height: 4)
                    }
                }
                .frame(height: 4)
            } else {
                ForEach(dayEvents.prefix(2)) { e in
                    Text(e.title)
                        .font(.system(size: 10))
                        .lineLimit(1)
                        .padding(.horizontal, 5)
                        .padding(.vertical, 2)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(RoundedRectangle(cornerRadius: 5).fill(e.color.color(in: p).opacity(0.18).color))
                        .overlay(alignment: .leading) {
                            RoundedRectangle(cornerRadius: 1).fill(e.color.color(in: p).color).frame(width: 2)
                        }
                        .onTapGesture { onOpen(e) }
                }
                if dayEvents.count > 2 {
                    SecondaryText("+\(dayEvents.count - 2)", size: 9)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(compact ? 4 : 6)
        .frame(maxWidth: .infinity, minHeight: compact ? 44 : 84, alignment: .topLeading)
        .background(
            RoundedRectangle(cornerRadius: theme.innerRadius, style: .continuous)
                .fill(inMonth ? p.card.opacity(1).color : p.field.opacity(0.4).color))
        .overlay(
            RoundedRectangle(cornerRadius: theme.innerRadius, style: .continuous)
                .strokeBorder(isSelected ? p.accent.color : p.cardBorder.color, lineWidth: isSelected ? 1.5 : 1))
        .contentShape(Rectangle())
        .onTapGesture(count: 2) { onAdd(d) }
        .onTapGesture { withAnimation(.snappy(duration: 0.2)) { selected = d } }
    }
}

// MARK: - Détail du jour

private struct DayDetailCard: View {
    @Environment(\.theme) private var theme
    var day: Date
    var events: [CalendarEvent]
    var tasks: [TaskItem]
    var onAdd: () -> Void
    var onOpen: (CalendarEvent) -> Void

    var body: some View {
        Card {
            VStack(alignment: .leading, spacing: 10) {
                CardHeader(title: day.isToday ? "Aujourd'hui" : day.longDayTitle, onAdd: onAdd)
                if events.isEmpty && tasks.isEmpty {
                    EmptyHint(text: "Rien de prévu. Double-clique un jour ou touche + pour ajouter un événement.")
                }
                ForEach(events) { event in
                    Button { onOpen(event) } label: {
                        HStack(spacing: 10) {
                            RoundedRectangle(cornerRadius: 2).fill(event.color.color(in: theme.palette).color).frame(width: 3, height: 30)
                            VStack(alignment: .leading, spacing: 1) {
                                Text(event.title).font(.system(size: 13, weight: .medium))
                                SecondaryText(event.isAllDay ? "Toute la journée" : event.start.clock, size: 11)
                            }
                            Spacer()
                            if event.isHighlight {
                                Image(systemName: "star.fill").font(.system(size: 10)).foregroundStyle(theme.palette.warning.color)
                            }
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
                if !tasks.isEmpty {
                    SecondaryText("Tâches", size: 11).padding(.top, 4)
                    ForEach(tasks) { TaskRow(task: $0) }
                }
            }
        }
    }
}

// MARK: - Temps forts

private struct HighlightsCard: View {
    @Environment(\.theme) private var theme
    var month: Date
    var events: [CalendarEvent]
    var onOpen: (CalendarEvent) -> Void

    var body: some View {
        let inMonth = events.filter { Calendar.app.isDate($0.start, equalTo: month, toGranularity: .month) }
        let highlights = inMonth.filter(\.isHighlight)
        Card {
            VStack(alignment: .leading, spacing: 10) {
                CardHeader(title: "Temps forts du mois", count: "\(inMonth.count) événement\(inMonth.count > 1 ? "s" : "")")
                if highlights.isEmpty {
                    EmptyHint(text: "Marque un événement comme temps fort (★) pour le retrouver ici.")
                }
                FlowLayout(spacing: 8) {
                    ForEach(highlights) { event in
                        Button { onOpen(event) } label: {
                            HStack(spacing: 6) {
                                Image(systemName: "star.fill").font(.system(size: 9)).foregroundStyle(theme.palette.warning.color)
                                Text(event.title).font(.system(size: 12, weight: .medium))
                                SecondaryText(event.start.dayMonthShort, size: 11)
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 7)
                            .background(Capsule().fill(theme.palette.field.color))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }
}

// MARK: - Fiche d'événement

struct EventEditor: View {
    @Environment(\.theme) private var theme
    @Environment(\.modelContext) private var context
    var event: CalendarEvent?
    var defaultDay: Date

    @State private var title = ""
    @State private var isAllDay = true
    @State private var start = Date.now
    @State private var end = Date.now
    @State private var color = EventColor.neutral
    @State private var isHighlight = false
    @State private var notes = ""
    @State private var loaded = false

    var body: some View {
        SheetScaffold(title: event == nil ? "Nouvel événement" : "Modifier l'événement",
                      canSave: !title.trimmingCharacters(in: .whitespaces).isEmpty,
                      onSave: save,
                      onDelete: event.map { e in { context.delete(e) } }) {
            FieldLabel("Titre")
            TextField("Ex. Réunion d'équipe", text: $title).textFieldStyle(ThemedFieldStyle())
            Toggle("Toute la journée", isOn: $isAllDay).font(.system(size: 13))
            DatePicker("Début", selection: $start, displayedComponents: isAllDay ? .date : [.date, .hourAndMinute])
                .font(.system(size: 13))
            DatePicker("Fin", selection: $end, in: start..., displayedComponents: isAllDay ? .date : [.date, .hourAndMinute])
                .font(.system(size: 13))
            FieldLabel("Couleur")
            HStack(spacing: 10) {
                ForEach(EventColor.allCases) { c in
                    Button { color = c } label: {
                        Circle().fill(c.color(in: theme.palette).color)
                            .frame(width: 24, height: 24)
                            .overlay(Circle().strokeBorder(theme.palette.textPrimary.color, lineWidth: color == c ? 2 : 0).padding(-3))
                    }
                    .buttonStyle(.plain)
                }
            }
            Toggle("Temps fort du mois ★", isOn: $isHighlight).font(.system(size: 13))
            FieldLabel("Notes")
            TextField("Facultatif", text: $notes, axis: .vertical)
                .lineLimit(2...6)
                .textFieldStyle(ThemedFieldStyle())
        }
        .environment(\.locale, AppLocale.current)
        .onChange(of: start) { _, newStart in if end < newStart { end = newStart } }
        .onAppear(perform: load)
    }

    private func load() {
        guard !loaded else { return }
        loaded = true
        guard let event else {
            start = defaultDay.startOfDay.at(minute: 9 * 60)
            end = start.addingTimeInterval(3600)
            return
        }
        title = event.title
        isAllDay = event.isAllDay
        start = event.start
        end = event.end
        color = event.color
        isHighlight = event.isHighlight
        notes = event.notes
    }

    private func save() {
        let target = event ?? CalendarEvent(title: "", start: start)
        target.title = title.trimmingCharacters(in: .whitespaces)
        target.isAllDay = isAllDay
        target.start = start
        target.end = max(end, start)
        target.color = color
        target.isHighlight = isHighlight
        target.notes = notes
        if event == nil { context.insert(target) }
    }
}
