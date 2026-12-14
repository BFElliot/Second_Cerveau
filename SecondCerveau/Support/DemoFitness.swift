import Foundation
import SwiftData

extension DemoData {
    /// Sport : 3 modèles, 8 semaines d'historique avec progression, séances manquées, séance libre, pas.
    static func seedFitness(_ context: ModelContext, today: Date) {
        let settings = FitnessSettings()
        settings.restWeekdaysMask = (1 << 0) | (1 << 3) // dimanche et mercredi
        settings.weeklyGoal = 3
        settings.stepGoal = 10_000
        context.insert(settings)

        func template(_ name: String, _ color: EventColor, notes: String,
                      _ exercises: [(String, ExerciseMode, Int, Int, Double, Int, Int)]) -> WorkoutTemplate {
            let t = WorkoutTemplate(name: name, color: color)
            t.notes = notes
            context.insert(t)
            for (i, e) in exercises.enumerated() {
                let exercise = TemplateExercise(name: e.0, mode: e.1, sets: e.2, reps: e.3, weight: e.4,
                                                seconds: e.5, restSeconds: e.6, order: i)
                exercise.template = t
                context.insert(exercise)
            }
            return t
        }

        let upper = template("Haut du corps", .progress, notes: "Échauffement : 5 min de rameur et rotations d'épaules.", [
            ("Développé couché", .weight, 4, 8, 62.5, 0, 120),
            ("Rowing haltère", .weight, 4, 10, 26, 0, 90),
            ("Développé militaire", .weight, 3, 10, 32.5, 0, 90),
            ("Gainage", .time, 3, 0, 0, 60, 45),
        ])
        let lower = template("Bas du corps", .success, notes: "Bien s'échauffer les genoux et les hanches.", [
            ("Squat", .weight, 4, 8, 85, 0, 150),
            ("Fentes", .weight, 3, 12, 16, 0, 90),
            ("Soulevé de terre roumain", .weight, 3, 10, 70, 0, 120),
            ("Mollets", .bodyweight, 3, 20, 0, 0, 45),
        ])
        let cardio = template("Cardio et gainage", .info, notes: "Allure facile, on doit pouvoir parler.", [
            ("Course à pied", .time, 1, 0, 0, 1800, 0),
            ("Corde à sauter", .time, 4, 0, 0, 60, 45),
            ("Burpees", .bodyweight, 3, 12, 0, 0, 60),
        ])

        /// Écart par semaine d'ancienneté : charge, secondes, répétitions.
        let progression: [String: (weight: Double, seconds: Int, reps: Int)] = [
            "Développé couché": (1.25, 0, 0), "Rowing haltère": (1, 0, 0), "Développé militaire": (1.25, 0, 0),
            "Gainage": (0, 4, 0), "Squat": (2.5, 0, 0), "Fentes": (1, 0, 0), "Soulevé de terre roumain": (2.5, 0, 0),
            "Mollets": (0, 0, 1), "Course à pied": (0, 60, 0), "Corde à sauter": (0, 0, 0), "Burpees": (0, 0, 1),
        ]

        func done(_ t: WorkoutTemplate, day: Date, age: Int, minutes: Int) {
            let session = WorkoutSession(title: t.name, day: day, template: t)
            context.insert(session)
            session.materializeExercises(in: context)
            for exercise in session.sortedExercises {
                let step = progression[exercise.name] ?? (0, 0, 0)
                let sets = exercise.sortedSets
                for (i, set) in sets.enumerated() {
                    set.weight = max(0, set.targetWeight - step.weight * Double(age))
                    set.seconds = max(0, set.targetSeconds - step.seconds * age)
                    set.reps = max(1, set.targetReps - step.reps * age / 2)
                    if exercise.mode == .weight && i == sets.count - 1 && age % 3 == 0 { set.reps -= 2 }
                    set.targetWeight = set.weight
                    set.targetSeconds = set.seconds
                    set.isDone = true
                }
            }
            let start = day.at(minute: 18 * 60 + 15)
            session.startedAt = start
            session.elapsedBefore = Double(minutes * 60)
            session.finish(at: start.addingTimeInterval(Double(minutes * 60)))
        }

        let week = today.startOfWeek
        for back in 1...8 {
            let start = week.adding(days: -7 * back)
            let age = back - 1
            done(upper, day: start, age: age, minutes: 52 + back % 3 * 4)
            if back == 4 {
                context.insert(WorkoutSession(title: cardio.name, day: start.adding(days: 1), template: cardio))
            } else {
                done(cardio, day: start.adding(days: 1), age: age, minutes: 38 + back % 2 * 5)
            }
            if back == 1 {
                // Séance prévue non validée, remplacée par une sortie vélo libre le samedi.
                context.insert(WorkoutSession(title: lower.name, day: start.adding(days: 4), template: lower))
                let bike = WorkoutSession(title: "Vélo en extérieur", day: start.adding(days: 5), isFree: true)
                context.insert(bike)
                let ride = SessionExercise(name: "Vélo", mode: .time, restSeconds: 0)
                ride.session = bike
                context.insert(ride)
                let set = SessionSet(order: 0, seconds: 55 * 60)
                set.isDone = true
                set.exercise = ride
                context.insert(set)
                bike.notes = "Boucle de 22 km, vent de face au retour."
                let bikeStart = start.adding(days: 5).at(minute: 10 * 60)
                bike.startedAt = bikeStart
                bike.elapsedBefore = 58 * 60
                bike.finish(at: bikeStart.addingTimeInterval(58 * 60))
            } else {
                done(lower, day: start.adding(days: 4), age: age, minutes: 55 + back % 2 * 6)
            }
        }

        // Semaine en cours : lundi haut, mardi cardio, vendredi bas. Jeudi en repos ponctuel.
        for (offset, t) in [(0, upper), (1, cardio), (4, lower)] {
            let day = week.adding(days: offset)
            if day < today {
                done(t, day: day, age: 0, minutes: 50)
            } else {
                context.insert(WorkoutSession(title: t.name, day: day, template: t))
            }
        }
        context.insert(RestDayException(day: week.adding(days: 3), isRest: true))

        // Pas des 30 derniers jours.
        let pattern = [8_420, 11_230, 6_980, 12_640, 9_870, 4_310, 10_550, 7_760, 13_120, 9_210, 5_640, 10_980, 8_030, 11_870]
        for back in 1...30 {
            context.insert(StepLog(day: today.adding(days: -back), steps: pattern[back % pattern.count]))
        }
        context.insert(StepLog(day: today, steps: 6_240))
    }
}
