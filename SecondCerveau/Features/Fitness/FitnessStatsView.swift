import Charts
import SwiftUI

/// Suivi : chiffres clés, séances par semaine, évolution des performances par exercice, pas quotidiens.
struct FitnessStatsSection: View {
    @Environment(\.isCompactLayout) private var compact
    var sessions: [WorkoutSession]
    var stepLogs: [StepLog]
    var weeklyGoal: Int
    var stepGoal: Int
    var onSteps: () -> Void

    var body: some View {
        let done = sessions.filter { $0.status == .done }
        VStack(alignment: .leading, spacing: 16) {
            KeyFiguresCard(sessions: sessions, done: done, stepLogs: stepLogs, weeklyGoal: weeklyGoal)
            AdaptiveColumns {
                WeeklySessionsChart(doneDays: done.map(\.day), goal: weeklyGoal)
                StepsChartCard(logs: stepLogs, goal: stepGoal, onSteps: onSteps)
            }
            AdaptiveColumns {
                ExerciseProgressCard(done: done)
                FavoriteSessionsCard(done: done)
                    .frame(maxWidth: compact ? .infinity : 360)
            }
        }
    }
}

// MARK: - Chiffres clés

private struct KeyFiguresCard: View {
    @Environment(\.isCompactLayout) private var compact
    var sessions: [WorkoutSession]
    var done: [WorkoutSession]
    var stepLogs: [StepLog]
    var weeklyGoal: Int

    var body: some View {
        let monthStart = Date.now.startOfMonth
        let month = done.filter { $0.day >= monthStart }
        let last30 = sessions.filter { $0.day >= Date.now.startOfDay.adding(days: -30) }.map { $0.state() }
        let rate = FitnessTracker.completionRate(last30)
        let streak = FitnessTracker.weekStreak(doneDays: done.map(\.day), goal: weeklyGoal)
        let week = stepLogs.filter { $0.day >= Date.now.startOfDay.adding(days: -6) }
        let stepsAverage = week.isEmpty ? 0 : week.reduce(0) { $0 + $1.steps } / week.count
        Card(padding: 16) {
            VStack(alignment: .leading, spacing: 12) {
                CardHeader(title: "Activité globale", count: "\(done.count) séances au total")
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: compact ? 2 : 6), spacing: 10) {
                    StatTile(title: "Séances ce mois", value: "\(month.count)")
                    StatTile(title: "Temps ce mois", value: FitnessTracker.duration(month.reduce(0) { $0 + $1.durationSeconds }))
                    StatTile(title: "Réalisées (30 j)", value: rate.map { "\(Int(($0 * 100).rounded())) %" } ?? "–")
                    StatTile(title: "Série d'objectifs", value: "\(streak) sem.")
                    StatTile(title: "Tonnage ce mois", value: ExerciseFormat.tonnage(month.reduce(0) { $0 + $1.volume }))
                    StatTile(title: "Pas / jour (7 j)", value: ExerciseFormat.steps(stepsAverage))
                }
            }
        }
    }
}

// MARK: - Séances par semaine

private struct WeeklySessionsChart: View {
    @Environment(\.theme) private var theme
    var doneDays: [Date]
    var goal: Int

    var body: some View {
        let weeks = 10
        let counts = FitnessTracker.weeklyCounts(doneDays: doneDays, weeks: weeks)
        let starts = (0..<weeks).reversed().map { Date.now.startOfWeek.adding(days: -7 * $0) }
        let points = Array(zip(starts, counts))
        Card(padding: 16) {
            VStack(alignment: .leading, spacing: 12) {
                CardHeader(title: "Séances par semaine", count: "objectif \(goal)")
                Chart {
                    ForEach(points, id: \.0) { start, count in
                        BarMark(x: .value("Semaine", start, unit: .weekOfYear), y: .value("Séances", count))
                            .foregroundStyle(count >= goal ? theme.palette.success.color : theme.palette.progress.color)
                            .cornerRadius(4)
                    }
                    RuleMark(y: .value("Objectif", goal))
                        .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 3]))
                        .foregroundStyle(theme.palette.textSecondary.color)
                }
                .chartXAxis {
                    AxisMarks(values: .stride(by: .weekOfYear, count: 2)) { value in
                        AxisValueLabel {
                            if let date = value.as(Date.self) { Text(date.dayMonthShort) }
                        }
                    }
                }
                .chartYAxis { AxisMarks(values: .automatic(desiredCount: 4)) }
                .frame(height: 170)
            }
        }
    }
}

// MARK: - Pas

private struct StepsChartCard: View {
    @Environment(\.theme) private var theme
    var logs: [StepLog]
    var goal: Int
    var onSteps: () -> Void

    var body: some View {
        let days = (0..<14).reversed().map { Date.now.startOfDay.adding(days: -$0) }
        let values = days.map { day in (day, logs.first { $0.day.isSameDay(as: day) }?.steps ?? 0) }
        let entered = values.filter { $0.1 > 0 }
        let average = entered.isEmpty ? 0 : entered.reduce(0) { $0 + $1.1 } / entered.count
        let reached = entered.filter { $0.1 >= goal }.count
        Card(padding: 16) {
            VStack(alignment: .leading, spacing: 12) {
                CardHeader(title: "Pas quotidiens", count: "objectif \(ExerciseFormat.steps(goal))") {
                    Button("Saisir", systemImage: "plus", action: onSteps).buttonStyle(SoftButtonStyle())
                }
                Chart {
                    ForEach(values, id: \.0) { day, steps in
                        BarMark(x: .value("Jour", day, unit: .day), y: .value("Pas", steps))
                            .foregroundStyle(steps >= goal ? theme.palette.success.color : theme.palette.info.color.opacity(0.7))
                            .cornerRadius(3)
                    }
                    RuleMark(y: .value("Objectif", goal))
                        .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 3]))
                        .foregroundStyle(theme.palette.textSecondary.color)
                }
                .chartXAxis {
                    AxisMarks(values: .stride(by: .day, count: 3)) { value in
                        AxisValueLabel {
                            if let date = value.as(Date.self) { Text(date.dayMonthShort) }
                        }
                    }
                }
                .frame(height: 170)
                SecondaryText(entered.isEmpty ? "Aucun pas saisi sur les 14 derniers jours."
                              : "Moyenne \(ExerciseFormat.steps(average)) pas · objectif atteint \(reached) jour\(reached > 1 ? "s" : "") sur \(entered.count)", size: 11)
            }
        }
    }
}

// MARK: - Évolution des performances

private struct ExerciseProgressCard: View {
    @Environment(\.theme) private var theme
    var done: [WorkoutSession]
    @State private var selected: String?

    private struct Point: Identifiable {
        var day: Date
        var value: Double
        var id: Date { day }
    }

    /// Exercices faits au moins une fois, le plus fréquent d'abord.
    private var exercises: [(key: String, name: String, mode: ExerciseMode, count: Int)] {
        var result: [String: (name: String, mode: ExerciseMode, count: Int)] = [:]
        for session in done {
            for exercise in session.sortedExercises where exercise.best != nil {
                let key = GroceryPlanner.normalizedName(exercise.name)
                let previous = result[key]
                result[key] = (previous?.name ?? exercise.name, exercise.mode, (previous?.count ?? 0) + 1)
            }
        }
        return result.map { (key: $0.key, name: $0.value.name, mode: $0.value.mode, count: $0.value.count) }
            .sorted { $0.count != $1.count ? $0.count > $1.count : $0.name.frenchPrecedes($1.name) }
    }

    var body: some View {
        let list = exercises
        let current = list.first { $0.key == selected } ?? list.first
        let points = current.map { points(for: $0.key) } ?? []
        Card(padding: 16) {
            VStack(alignment: .leading, spacing: 12) {
                CardHeader(title: "Évolution des performances") {
                    if let current {
                        Menu {
                            ForEach(list, id: \.key) { item in
                                Button(item.name) { selected = item.key }
                            }
                        } label: {
                            Label(current.name, systemImage: "chevron.up.chevron.down").font(.system(size: 12))
                        }
                        .menuStyle(.button)
                        .buttonStyle(SoftButtonStyle())
                        .fixedSize()
                    }
                }
                if let current, !points.isEmpty {
                    chart(points, mode: current.mode)
                    summary(points, mode: current.mode)
                } else {
                    EmptyHint(text: "Termine des séances pour voir tes progrès exercice par exercice.")
                }
            }
        }
    }

    private func points(for key: String) -> [Point] {
        done.compactMap { session -> Point? in
            let values = session.sortedExercises
                .filter { GroceryPlanner.normalizedName($0.name) == key }
                .compactMap(\.best)
            return values.max().map { Point(day: session.day, value: $0) }
        }
        .sorted { $0.day < $1.day }
    }

    private func chart(_ points: [Point], mode: ExerciseMode) -> some View {
        let tint = theme.palette.special.color
        let values = points.map(\.value)
        let low = values.min() ?? 0, high = values.max() ?? 1
        let margin = max((high - low) * 0.2, 1)
        return Chart(points) { point in
            AreaMark(x: .value("Jour", point.day), yStart: .value("Base", low - margin), yEnd: .value("Valeur", point.value))
                .foregroundStyle(LinearGradient(colors: [tint.opacity(0.25), tint.opacity(0)], startPoint: .top, endPoint: .bottom))
                .interpolationMethod(.monotone)
            LineMark(x: .value("Jour", point.day), y: .value("Valeur", point.value))
                .foregroundStyle(tint)
                .interpolationMethod(.monotone)
                .lineStyle(StrokeStyle(lineWidth: 2.5))
            PointMark(x: .value("Jour", point.day), y: .value("Valeur", point.value))
                .foregroundStyle(tint)
                .symbolSize(30)
        }
        .chartYScale(domain: (low - margin)...(high + margin))
        .chartYAxis {
            AxisMarks(values: .automatic(desiredCount: 4)) { value in
                AxisGridLine()
                AxisValueLabel {
                    if let v = value.as(Double.self) { Text(axisLabel(v, mode: mode)) }
                }
            }
        }
        .chartXAxis {
            AxisMarks(values: .automatic(desiredCount: 5)) { value in
                AxisValueLabel {
                    if let date = value.as(Date.self) { Text(date.dayMonthShort) }
                }
            }
        }
        .frame(height: 190)
    }

    private func axisLabel(_ value: Double, mode: ExerciseMode) -> String {
        switch mode {
        case .weight: "\(GroceryPlanner.number(value, digits: 0)) kg"
        case .time: FitnessTracker.duration(value)
        case .bodyweight: "\(Int(value))"
        }
    }

    private func summary(_ points: [Point], mode: ExerciseMode) -> some View {
        let record = points.max { $0.value < $1.value }
        let first = points.first, last = points.last
        let delta = (last?.value ?? 0) - (first?.value ?? 0)
        return HStack(spacing: 10) {
            StatTile(title: "Record", value: record.map { FitnessTracker.describe($0.value, mode: mode) } ?? "–")
            StatTile(title: "Dernière fois", value: last.map { FitnessTracker.describe($0.value, mode: mode) } ?? "–")
            StatTile(title: first.map { "Depuis le \($0.day.dayMonthShort)" } ?? "Progrès",
                     value: points.count < 2 ? "–" : (delta >= 0 ? "+" : "−") + FitnessTracker.describe(abs(delta), mode: mode))
        }
    }
}

// MARK: - Séances les plus faites

private struct FavoriteSessionsCard: View {
    @Environment(\.theme) private var theme
    var done: [WorkoutSession]

    var body: some View {
        let recent = done.filter { $0.day >= Date.now.startOfDay.adding(days: -30) }
        let groups = Dictionary(grouping: recent) { $0.title }
            .map { (title: $0.key, count: $0.value.count, color: $0.value.first?.color ?? .neutral,
                    minutes: $0.value.reduce(0) { $0 + $1.durationSeconds }) }
            .sorted { $0.count > $1.count }
        let top = groups.first?.count ?? 1
        Card(padding: 16) {
            VStack(alignment: .leading, spacing: 12) {
                CardHeader(title: "Répartition (30 jours)", count: "\(recent.count) séances")
                if groups.isEmpty { EmptyHint(text: "Aucune séance faite ces 30 derniers jours.") }
                ForEach(groups, id: \.title) { group in
                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            Text(group.title).font(.system(size: 13))
                            Spacer()
                            SecondaryText("\(group.count) · \(FitnessTracker.duration(group.minutes))", size: 11)
                        }
                        ProgressBar(progress: Double(group.count) / Double(top),
                                    color: group.color.color(in: theme.palette).color, height: 6)
                    }
                }
            }
        }
    }
}
