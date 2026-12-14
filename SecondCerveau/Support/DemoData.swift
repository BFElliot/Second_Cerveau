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

        seedGroceries(context, today: today)
        seedSelfCare(context, today: today)
        seedFitness(context, today: today)

        try? context.save()
    }

    // MARK: Soins

    private static func seedSelfCare(_ context: ModelContext, today: Date) {
        func mask(_ weekdays: [Int]) -> Int { weekdays.reduce(0) { $0 | (1 << ($1 - 1)) } }
        let exfo = CareDayType(name: "Exfoliation", color: .progress, weekdaysMask: mask([2, 5]),
                               notes: "Exfoliant le soir, pas de rétinol.", order: 0)
        let retinol = CareDayType(name: "Rétinol", color: .special, weekdaysMask: mask([3, 6]),
                                  notes: "Rétinol le soir, crème bien nourrissante.", order: 1)
        let recovery = CareDayType(name: "Récupération", color: .success, weekdaysMask: mask([4, 7, 1]),
                                   notes: "Peau au repos : hydratation et baume réparateur.", order: 2)
        let mask_ = CareDayType(name: "Masque", color: .info, notes: "Masque hydratant 15 min.", order: 3)
        [exfo, retinol, recovery, mask_].forEach(context.insert)

        func product(_ name: String, _ brand: String = "", _ category: CareProductCategory = .face,
                     _ level: ProductLevel = .opened, restock: Bool = false) -> CareProduct {
            let p = CareProduct(name: name, brand: brand, category: category, level: level)
            p.needsRestock = restock
            if level != .full { p.openedAt = today.adding(days: -40) }
            context.insert(p)
            return p
        }
        let cleanser = product("Nettoyant doux")
        let vitaminC = product("Sérum vitamine C", "", .face, .low)
        let cream = product("Crème hydratante")
        let spf = product("Écran solaire SPF 50")
        let aha = product("Exfoliant AHA", "", .face, .full)
        let retinolSerum = product("Sérum rétinol 0,2 %")
        let balm = product("Baume réparateur")
        let shampoo = product("Shampoing doux", "", .hair, .empty)
        let hairMask = product("Masque cheveux", "", .hair, .opened, restock: true)
        let oil = product("Huile pour les pointes", "", .hair)
        _ = product("Lait corps", "", .body, .full)

        func routine(_ name: String, _ kind: CareRoutineKind, order: Int, weekdays: Int = WeekdayMask.everyDay,
                     _ steps: [(String, String, Int, CareProduct?, [CareDayType])]) -> CareRoutine {
            let r = CareRoutine(name: name, kind: kind, order: order)
            r.weekdaysMask = weekdays
            context.insert(r)
            for (i, s) in steps.enumerated() {
                let step = CareStep(title: s.0, detail: s.1, order: i, minutes: s.2)
                context.insert(step)
                step.product = s.3
                step.dayTypeIDs = Set(s.4.map(\.typeID))
                step.routine = r
            }
            return r
        }
        let morning = routine("Routine du matin", .morning, order: 0, [
            ("Nettoyant doux", "Eau tiède, 30 secondes", 1, cleanser, []),
            ("Sérum vitamine C", "3 gouttes", 0, vitaminC, []),
            ("Crème hydratante", "", 0, cream, []),
            ("Écran solaire", "Même par temps gris", 0, spf, []),
        ])
        _ = routine("Routine du soir", .evening, order: 1, [
            ("Démaquillage et nettoyant", "", 2, cleanser, []),
            ("Exfoliant AHA", "Laisser agir, ne pas rincer", 0, aha, [exfo]),
            ("Sérum rétinol", "Une noisette, éviter le contour des yeux", 0, retinolSerum, [retinol]),
            ("Masque hydratant", "", 15, nil, [mask_]),
            ("Baume réparateur", "Couche épaisse", 0, balm, [recovery]),
            ("Crème hydratante", "", 0, cream, []),
        ])
        _ = routine("Cheveux", .hair, order: 2, weekdays: mask([2, 5]), [
            ("Shampoing", "Deux fois, sur les racines", 0, shampoo, []),
            ("Masque cheveux", "Sur les longueurs", 5, hairMask, []),
            ("Huile sur les pointes", "Sur cheveux essorés", 0, oil, []),
        ])
        // Matin d'aujourd'hui commencé, et quelques jours passés cochés
        for (i, step) in morning.sortedSteps.enumerated() {
            if i < 2 { context.insert(CareStepLog(day: today, step: step)) }
            for back in 1...5 { context.insert(CareStepLog(day: today.adding(days: -back), step: step)) }
        }
    }

    // MARK: Courses

    private static func seedGroceries(_ context: ModelContext, today: Date) {
        func recipe(_ name: String, serves: Int, notes: String = "", _ items: [(String, Double, GroceryUnit)]) -> Recipe {
            let r = Recipe(name: name, servings: serves, notes: notes)
            context.insert(r)
            for (i, item) in items.enumerated() {
                let ingredient = RecipeIngredient(name: item.0, quantity: item.1, unit: item.2, order: i)
                context.insert(ingredient)
                ingredient.recipe = r
            }
            return r
        }
        let lasagnes = recipe("Lasagnes", serves: 4, notes: "Four 180 °C, 40 min.", [
            ("Feuilles de lasagne", 250, .g), ("Bœuf haché", 500, .g), ("Coulis de tomate", 700, .ml),
            ("Oignon", 1, .piece), ("Mozzarella", 2, .piece), ("Lait", 0.5, .l), ("Farine", 40, .g), ("Beurre", 40, .g),
        ])
        let crepes = recipe("Crêpes", serves: 4, notes: "Laisser reposer la pâte 1 h.", [
            ("Farine", 250, .g), ("Œufs", 4, .piece), ("Lait", 0.5, .l), ("Sucre", 2, .tbsp), ("Beurre", 30, .g),
        ])
        let porridge = recipe("Porridge banane", serves: 1, [
            ("Flocons d'avoine", 50, .g), ("Lait", 200, .ml), ("Banane", 1, .piece), ("Miel", 1, .tsp),
        ])
        let quinoa = recipe("Salade de quinoa", serves: 2, [
            ("Quinoa", 150, .g), ("Tomates cerises", 250, .g), ("Concombre", 1, .piece), ("Feta", 100, .g),
            ("Citron", 1, .piece), ("Huile d'olive", 2, .tbsp),
        ])

        let week = today.startOfWeek
        func plan(_ offset: Int, _ slot: MealSlot, _ r: Recipe?, people: Int = 2, items: [(String, Double, GroceryUnit)] = []) {
            let meal = PlannedMeal(day: week.adding(days: offset), slot: slot, people: people)
            context.insert(meal)
            meal.recipe = r
            for item in items {
                let m = MealItem(name: item.0, quantity: item.1, unit: item.2)
                context.insert(m)
                m.meal = meal
            }
        }
        for offset in 0..<5 { plan(offset, .breakfast, porridge, people: 1) }
        plan(0, .dinner, lasagnes, people: 4)
        plan(1, .lunch, quinoa, people: 2)
        plan(2, .snack, crepes, people: 6)
        plan(3, .lunch, quinoa, people: 1)
        plan(4, .dinner, nil, items: [("Pizza surgelée", 1, .piece), ("Salade verte", 1, .piece)])
        plan(5, .breakfast, nil, items: [("Croissants", 4, .piece), ("Jus d'orange", 1, .l)])
        plan(0, .extra, nil, items: [("Liquide vaisselle", 1, .piece), ("Café", 1, .pack)])

        for (name, qty, unit) in [("Farine", 1.0, GroceryUnit.kg), ("Œufs", 2, .piece), ("Lait", 1, .l),
                                  ("Sucre", 0.5, .kg), ("Huile d'olive", 1, .l), ("Miel", 1, .piece), ("Quinoa", 0, .g)] {
            context.insert(PantryItem(name: name, quantity: qty, unit: unit))
        }

        // Courses de la semaine dernière, terminées
        let last = GroceryWeek(weekStart: week.adding(days: -7))
        context.insert(last)
        last.completedAt = week.adding(days: -6).at(minute: 18 * 60)
        for (name, qty, bought) in [("Bananes", "5", true), ("Flocons d'avoine", "250 g", true), ("Poulet", "600 g", true),
                                    ("Riz basmati", "500 g", true), ("Brocolis", "2", false), ("Yaourts", "1 paquet", true)] {
            let purchase = GroceryPurchase(name: name, quantityText: qty, bought: bought, sources: "")
            context.insert(purchase)
            purchase.week = last
        }
    }
}
