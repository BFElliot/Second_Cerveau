import Foundation
import Testing
@testable import SecondCerveau

@Suite("Soins : type du jour et étapes")
struct CareTests {
    /// Lundi 14 décembre 2026.
    let monday = Calendar.app.date(from: DateComponents(year: 2026, month: 12, day: 14))!
    let exfo = UUID(), retinol = UUID(), recovery = UUID()

    var types: [CareDayTypeSnapshot] {
        [CareDayTypeSnapshot(id: exfo, weekdaysMask: 1 << 1 | 1 << 4, order: 0),        // lundi, jeudi
         CareDayTypeSnapshot(id: retinol, weekdaysMask: 1 << 2 | 1 << 5, order: 1),     // mardi, vendredi
         CareDayTypeSnapshot(id: recovery, weekdaysMask: 1 << 1 | 1 << 3, order: 2)]    // lundi (en conflit), mercredi
    }

    @Test func typeDuJourSelonLeCycle() {
        #expect(CarePlanner.dayTypeID(on: monday, types: types, choices: []) == exfo)
        #expect(CarePlanner.dayTypeID(on: monday.adding(days: 1), types: types, choices: []) == retinol)
        #expect(CarePlanner.dayTypeID(on: monday.adding(days: 2), types: types, choices: []) == recovery)
        #expect(CarePlanner.dayTypeID(on: monday.adding(days: 5), types: types, choices: []) == nil)
        #expect(CarePlanner.conflictingWeekdays(types) == [2])
    }

    @Test func choixDuJourPrioritaire() {
        let choices = [CareDayChoice(day: monday, typeID: recovery), CareDayChoice(day: monday.adding(days: 1), typeID: nil)]
        #expect(CarePlanner.dayTypeID(on: monday.adding(hours: 20), types: types, choices: choices) == recovery)
        #expect(CarePlanner.dayTypeID(on: monday.adding(days: 1), types: types, choices: choices) == nil)
        // Un type supprimé depuis ne s'applique plus.
        let stale = [CareDayChoice(day: monday, typeID: UUID())]
        #expect(CarePlanner.dayTypeID(on: monday, types: types, choices: stale) == nil)
    }

    @Test func etapesSelonLeTypeDuJour() {
        #expect(CarePlanner.stepApplies(filter: [], dayType: nil))
        #expect(CarePlanner.stepApplies(filter: [exfo], dayType: exfo))
        #expect(!CarePlanner.stepApplies(filter: [exfo], dayType: retinol))
        #expect(!CarePlanner.stepApplies(filter: [exfo], dayType: nil))
        #expect(CarePlanner.isComplete(applicableDone: [true, true]))
        #expect(!CarePlanner.isComplete(applicableDone: [true, false]))
        #expect(!CarePlanner.isComplete(applicableDone: []))
    }

    @Test func routineFaiteEnEntier() {
        let tue = monday.adding(days: 1)
        // Base tous les jours, + exfoliant seulement les jours « exfoliation » (lundi).
        let routine = CareRoutineSnapshot(weekdaysMask: WeekdayMask.everyDay, steps: [
            ([], [monday, tue, monday.adding(days: 2)]),
            ([exfo], [tue]),
        ])
        // Lundi : l'exfoliant manque. Mardi : seule la base compte. Mercredi : base faite.
        let days = CarePlanner.completedDays(routine, types: types, choices: [])
        #expect(days == [tue, monday.adding(days: 2)])
        // Lundi choisi en « jour classique » : la base suffit.
        let classic = CarePlanner.completedDays(routine, types: types, choices: [CareDayChoice(day: monday, typeID: nil)])
        #expect(classic.first == monday)
    }
}

private extension Date {
    func adding(hours: Int) -> Date { addingTimeInterval(TimeInterval(hours * 3600)) }
}
