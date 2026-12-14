import Foundation
import Testing
@testable import SecondCerveau

@Suite("Suivi des règles journalières")
struct RuleTrackerTests {
    /// Lundi 14 décembre 2026.
    let today = Calendar.app.date(from: DateComponents(year: 2026, month: 12, day: 14, hour: 15))!

    func day(_ offset: Int) -> Date { today.startOfDay.adding(days: offset) }

    /// Règle commencée il y a `since` jours, cochée les jours `done` (décalages par rapport à aujourd'hui).
    func rule(since: Int, done: [Int], mask: Int = WeekdayMask.everyDay, end: Int? = nil) -> RuleSnapshot {
        RuleSnapshot(startDay: day(-since), endDay: end.map(day), weekdaysMask: mask, doneDays: Set(done.map(day)))
    }

    @Test func journeeRespecteeSeulementSiToutEstCoche() {
        let tracker = RuleTracker(rules: [rule(since: 3, done: [0]), rule(since: 3, done: [])])
        #expect(tracker.result(on: today) == RuleDayResult(done: 1, total: 2))
        #expect(!tracker.result(on: today).isRespected)
    }

    @Test func serieEnCoursAvecAujourdhuiPasEncoreFait() {
        // Respectées hier et avant-hier, pas encore aujourd'hui : la série vaut 2, sans être cassée.
        let tracker = RuleTracker(rules: [rule(since: 5, done: [-1, -2, -4])])
        #expect(tracker.currentStreak(today: today) == 2)
    }

    @Test func serieEnCoursIncluantAujourdhui() {
        let tracker = RuleTracker(rules: [rule(since: 5, done: [0, -1, -2])])
        #expect(tracker.currentStreak(today: today) == 3)
    }

    @Test func serieCasseeParUnJourManque() {
        let tracker = RuleTracker(rules: [rule(since: 5, done: [-1, -3, -4, -5])])
        #expect(tracker.currentStreak(today: today) == 1)
        #expect(tracker.bestStreak(today: today) == 3)
    }

    @Test func joursNeutresNeCassentPasLaSerie() {
        // Règle seulement en semaine : samedi 12 et dimanche 13 sont neutres.
        let weekdays = 0b011_1110
        let tracker = RuleTracker(rules: [rule(since: 7, done: [-3, -4], mask: weekdays)]) // jeudi 10, vendredi 11
        #expect(tracker.result(on: day(-1)).isNeutral)
        #expect(tracker.currentStreak(today: today) == 2)
    }

    @Test func nouvelleRegleNeChangePasLePasse() {
        // Une règle ajoutée aujourd'hui ne rend pas les jours passés « manqués ».
        let old = rule(since: 3, done: [-1, -2, -3])
        let new = rule(since: 0, done: [])
        let tracker = RuleTracker(rules: [old, new])
        #expect(tracker.result(on: day(-1)).isRespected)
        #expect(tracker.currentStreak(today: today) == 3)
    }

    @Test func regleArchiveeNeComptePlus() {
        // Archivée il y a 2 jours : elle ne compte plus depuis, mais compte avant.
        let archived = rule(since: 5, done: [], end: -2)
        let kept = rule(since: 5, done: [-1, -2, -3, -4, -5])
        let tracker = RuleTracker(rules: [archived, kept])
        #expect(tracker.result(on: day(-1)).isRespected)
        #expect(!tracker.result(on: day(-3)).isRespected)
        #expect(tracker.currentStreak(today: today) == 2)
    }

    @Test func totalEtTauxDeReussite() {
        // 4 jours écoulés (-4…-1) dont 3 respectés ; aujourd'hui pas fait, donc non compté.
        let tracker = RuleTracker(rules: [rule(since: 4, done: [-1, -2, -4])])
        #expect(tracker.respectedDays(today: today) == 3)
        #expect(tracker.successRate(days: 30, today: today) == 0.75)
    }

    @Test func aucuneRegle() {
        let tracker = RuleTracker(rules: [])
        #expect(tracker.currentStreak(today: today) == 0)
        #expect(tracker.bestStreak(today: today) == 0)
        #expect(tracker.successRate(today: today) == nil)
    }
}
