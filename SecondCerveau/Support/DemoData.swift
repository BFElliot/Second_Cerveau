import Foundation
import SwiftData

/// Données d'exemple, chargées avec l'argument de lancement `-demo` ou depuis un écran vide.
/// Jamais chargées automatiquement, pour ne pas mélanger exemples et vraies données.
enum DemoData {
    static func seedIfEmpty(_ context: ModelContext) {
        let existing = (try? context.fetchCount(FetchDescriptor<RoutineItem>())) ?? 0
        guard existing == 0 else { return }
        seed(context)
    }

    static func seed(_ context: ModelContext) {
        let today = Date.now.startOfDay

        // Programme de la journée
        let schedule: [(Int, String, String)] = [
            (6 * 60, "Réveil : lampe, visage, dents", ""),
            (6 * 60 + 10, "Respiration + yoga", "15 à 30 min, près de la lampe"),
            (6 * 60 + 45, "Soins du visage", "Masque LED"),
            (9 * 60 + 30, "Sport", ""),
            (10 * 60 + 15, "Ménage", ""),
            (12 * 60 + 30, "Déjeuner", ""),
            (13 * 60 + 30, "Travail", "Projet principal"),
            (19 * 60 + 30, "Dîner", ""),
        ]
        for (i, item) in schedule.enumerated() {
            context.insert(RoutineItem(kind: .schedule, title: item.1, subtitle: item.2, minuteOfDay: item.0, order: i))
        }

        // Suivis
        for (i, title) in ["Magnésium", "Vitamine D", "B12", "Lire 20 pages"].enumerated() {
            context.insert(RoutineItem(kind: .tracker, title: title, order: i))
        }

        // Habitudes, avec un peu d'historique pour les séries
        let habits = ["Debout à 6:00", "Lumière du jour 20 min", "Soins du visage", "Téléphone rangé à 21:00", "Au lit à 22:00"]
        for (i, title) in habits.enumerated() {
            let habit = RoutineItem(kind: .habit, title: title, order: i)
            context.insert(habit)
            for back in 1...6 where (back + i) % 3 != 0 {
                context.insert(RoutineLog(day: today.adding(days: -back), item: habit))
            }
        }

        // Tâches
        let tasks: [(String, Int, Int?, TaskPriority, Bool)] = [
            ("Préparer la réunion d'équipe", 0, 9 * 60, .high, false),
            ("Répondre aux mails", 0, nil, .medium, true),
            ("Relire la présentation", 0, 14 * 60, .medium, false),
            ("Mettre à jour le planning", -1, nil, .low, false),
            ("Envoyer la facture", -2, nil, .high, false),
            ("Point avec le client", 2, 11 * 60, .medium, false),
            ("Bilan du mois", 5, nil, .low, false),
        ]
        for t in tasks {
            let task = TaskItem(title: t.0, day: today.adding(days: t.1), minuteOfDay: t.2, priority: t.3)
            if t.4 { task.toggle() }
            context.insert(task)
        }

        // Événements
        let meeting = CalendarEvent(title: "Réunion d'équipe 10:00", start: today.adding(days: 1).at(minute: 600), isAllDay: false)
        meeting.color = .info
        context.insert(meeting)
        let office = CalendarEvent(title: "Journée au bureau", start: today.adding(days: 3))
        office.color = .progress
        context.insert(office)
        let trip = CalendarEvent(title: "Week-end à la mer", start: today.adding(days: 9), end: today.adding(days: 10))
        trip.color = .success
        trip.isHighlight = true
        context.insert(trip)

        // Règles journalières, avec 3 semaines d'historique
        let rules = [
            DailyRule(title: "Pas de téléphone au lit", startDay: today.adding(days: -21), order: 0),
            DailyRule(title: "10 000 pas", detail: "Marche ou sport", startDay: today.adding(days: -21), order: 1),
            DailyRule(title: "Pas de sucre ajouté", startDay: today.adding(days: -21), order: 2),
        ]
        for (i, rule) in rules.enumerated() {
            context.insert(rule)
            for back in 1...21 {
                // Quelques oublis il y a plus d'une semaine, série intacte ensuite.
                let missed = back > 6 && (back + i * 5) % 6 == 0
                if !missed { context.insert(RuleLog(day: today.adding(days: -back), rule: rule)) }
            }
        }
        context.insert(RuleLog(day: today, rule: rules[0]))

        // Journée et rappel
        let log = DayLog(day: today)
        log.label = "Journée à la maison"
        log.water = 3
        log.mood = 3
        log.energy = 3
        context.insert(log)
        context.insert(ReminderItem(title: "Prendre rendez-vous chez le dentiste"))

        // Sessions de Focus des deux dernières semaines (aucune aujourd'hui)
        let focusPerDay = [0, 2, 1, 3, 0, 2, 1, 2, 0, 3, 1, 2, 1, 2]
        let labels = ["Projet principal", "Lecture", "Révisions", "Écriture"]
        for (back, count) in focusPerDay.enumerated() where back > 0 {
            for i in 0..<count {
                let start = today.adding(days: -back).at(minute: 9 * 60 + i * 35)
                context.insert(FocusSession(start: start, end: start.addingTimeInterval(25 * 60), minutes: 25,
                                            label: labels[(back + i) % labels.count]))
            }
        }

        try? context.save()
    }
}
