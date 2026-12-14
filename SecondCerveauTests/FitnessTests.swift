import Foundation
import Testing
@testable import SecondCerveau

@Suite("Sport : séances, repos, statistiques")
struct FitnessTests {
    /// Lundi 14 décembre 2026, 15 h.
    let today = Calendar.app.date(from: DateComponents(year: 2026, month: 12, day: 14, hour: 15))!
    func day(_ offset: Int) -> Date { today.startOfDay.adding(days: offset) }

    @Test func seanceNonEffectueeUneFoisLaDatePassee() {
        #expect(FitnessTracker.state(status: .planned, day: day(-1), today: today) == .missed)
        #expect(FitnessTracker.state(status: .planned, day: day(0), today: today) == .planned)
        #expect(FitnessTracker.state(status: .planned, day: day(2), today: today) == .planned)
        #expect(FitnessTracker.state(status: .done, day: day(-3), today: today) == .done)
        #expect(FitnessTracker.state(status: .inProgress, day: day(-1), today: today) == .inProgress)
    }

    @Test func joursDeRepos() {
        let sundays = 1 << 0
        #expect(FitnessTracker.isRestDay(day(6), restMask: sundays, exceptions: []))   // dimanche 20
        #expect(!FitnessTracker.isRestDay(day(0), restMask: sundays, exceptions: []))
        #expect(FitnessTracker.isRestDay(day(0), restMask: sundays, exceptions: [(day(0), true)]))
        #expect(!FitnessTracker.isRestDay(day(6), restMask: sundays, exceptions: [(day(6), false)]))
    }

    @Test func statistiquesHebdomadaires() {
        // Semaine en cours : 1 séance ; semaine -1 : 3 ; semaine -2 : 3 ; semaine -3 : 1.
        let done = [day(0), day(-7), day(-5), day(-3), day(-14), day(-12), day(-10), day(-20)]
        #expect(FitnessTracker.weeklyCounts(doneDays: done, weeks: 4, today: today) == [1, 3, 3, 1])
        #expect(FitnessTracker.weekStreak(doneDays: done, goal: 3, today: today) == 2)
        #expect(FitnessTracker.weekStreak(doneDays: done + [day(0), day(0)], goal: 3, today: today) == 3)
        #expect(FitnessTracker.completionRate([.done, .done, .missed, .planned]) == 2.0 / 3.0)
        #expect(FitnessTracker.completionRate([.planned]) == nil)
    }

    @Test func meilleuresPerformances() {
        let sets = [SetPerformance(reps: 8, weight: 60), SetPerformance(reps: 6, weight: 65),
                    SetPerformance(reps: 0, weight: 80), SetPerformance(reps: 10, weight: 90, isDone: false)]
        #expect(FitnessTracker.best(sets, mode: .weight) == 65)
        #expect(FitnessTracker.volume(sets) == 8 * 60 + 6 * 65)
        #expect(FitnessTracker.best([SetPerformance(seconds: 45), SetPerformance(seconds: 60)], mode: .time) == 60)
        #expect(FitnessTracker.best([], mode: .bodyweight) == nil)
    }

    @Test func chronometreAvecPause() {
        let start = today
        #expect(FitnessTracker.elapsed(before: 0, runningSince: start, now: start.addingTimeInterval(90)) == 90)
        #expect(FitnessTracker.elapsed(before: 300, runningSince: nil, now: start) == 300)
        #expect(FitnessTracker.elapsed(before: 300, runningSince: start, now: start.addingTimeInterval(60)) == 360)
        #expect(FitnessTracker.clock(3725) == "1:02:05")
        #expect(FitnessTracker.duration(3900) == "1 h 05")
        #expect(FitnessTracker.duration(2520) == "42 min")
    }
}
