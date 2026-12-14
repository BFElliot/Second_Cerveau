import Foundation
import Testing
@testable import SecondCerveau

@Suite("Plages horaires de thème")
struct ThemeSchedulerTests {
    let day = AppTheme.cremeID
    let night = AppTheme.nuitID

    /// 2026-12-14 est un lundi.
    func date(_ day: Int, _ hour: Int, _ minute: Int = 0) -> Date {
        Calendar.app.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour, minute: minute))!
    }

    var dayNight: [ThemeSlot] {
        [ThemeSlot(themeID: day, startMinute: 7 * 60, endMinute: 19 * 60),
         ThemeSlot(themeID: night, startMinute: 19 * 60, endMinute: 7 * 60)]
    }

    @Test func plageDeJour() {
        #expect(ThemeScheduler.activeThemeID(at: date(14, 12), slots: dayNight, calendar: .app) == day)
        #expect(ThemeScheduler.activeThemeID(at: date(14, 7), slots: dayNight, calendar: .app) == day)
    }

    @Test func plageDeNuitAvantEtApresMinuit() {
        #expect(ThemeScheduler.activeThemeID(at: date(14, 19), slots: dayNight, calendar: .app) == night)
        #expect(ThemeScheduler.activeThemeID(at: date(14, 23, 59), slots: dayNight, calendar: .app) == night)
        #expect(ThemeScheduler.activeThemeID(at: date(15, 2), slots: dayNight, calendar: .app) == night)
        #expect(ThemeScheduler.activeThemeID(at: date(15, 6, 59), slots: dayNight, calendar: .app) == night)
    }

    @Test func aucunePlageRenvoieNil() {
        let slots = [ThemeSlot(themeID: day, startMinute: 9 * 60, endMinute: 10 * 60)]
        #expect(ThemeScheduler.activeThemeID(at: date(14, 11), slots: slots, calendar: .app) == nil)
    }

    @Test func plageDesactiveeIgnoree() {
        var slot = ThemeSlot(themeID: day, startMinute: 0, endMinute: 0)
        slot.isEnabled = false
        #expect(ThemeScheduler.activeThemeID(at: date(14, 12), slots: [slot], calendar: .app) == nil)
    }

    @Test func premierePlageGagne() {
        let slots = [ThemeSlot(themeID: night, startMinute: 12 * 60, endMinute: 13 * 60),
                     ThemeSlot(themeID: day, startMinute: 0, endMinute: 0)]
        #expect(ThemeScheduler.activeThemeID(at: date(14, 12, 30), slots: slots, calendar: .app) == night)
        #expect(ThemeScheduler.activeThemeID(at: date(14, 14), slots: slots, calendar: .app) == day)
    }

    @Test func joursDeLaSemaine() {
        // Week-end seulement (samedi = 7, dimanche = 1), toute la journée.
        let slots = [ThemeSlot(themeID: night, startMinute: 0, endMinute: 0, weekdays: [7, 1])]
        #expect(ThemeScheduler.activeThemeID(at: date(19, 12), slots: slots, calendar: .app) == night) // samedi
        #expect(ThemeScheduler.activeThemeID(at: date(14, 12), slots: slots, calendar: .app) == nil)   // lundi
    }

    @Test func nuitDuVendrediDebordeSurSamedi() {
        // Vendredi 22:00 → 03:00 : samedi 02:00 appartient à la plage du vendredi.
        let slots = [ThemeSlot(themeID: night, startMinute: 22 * 60, endMinute: 3 * 60, weekdays: [6])]
        #expect(ThemeScheduler.activeThemeID(at: date(18, 23), slots: slots, calendar: .app) == night) // vendredi
        #expect(ThemeScheduler.activeThemeID(at: date(19, 2), slots: slots, calendar: .app) == night)  // samedi matin
        #expect(ThemeScheduler.activeThemeID(at: date(19, 23), slots: slots, calendar: .app) == nil)   // samedi soir
    }

    @Test func resolutionSelonLeMode() {
        let themes = AppTheme.builtIns
        let fixed = ThemeLibrary.resolve(mode: .fixed, themes: themes, slots: [], fixedID: AppTheme.saugeID,
                                         lightID: nil, darkID: nil, fallbackID: nil, systemScheme: .light, date: .now)
        #expect(fixed.id == AppTheme.saugeID)
        let system = ThemeLibrary.resolve(mode: .system, themes: themes, slots: [], fixedID: nil,
                                          lightID: AppTheme.cremeID, darkID: AppTheme.oceanID, fallbackID: nil,
                                          systemScheme: .dark, date: .now)
        #expect(system.id == AppTheme.oceanID)
        let fallback = ThemeLibrary.resolve(mode: .schedule, themes: themes, slots: [], fixedID: nil,
                                            lightID: nil, darkID: nil, fallbackID: AppTheme.lavandeID,
                                            systemScheme: .light, date: .now)
        #expect(fallback.id == AppTheme.lavandeID)
    }

    @Test func themeInconnuRetombeSurCreme() {
        #expect(ThemeLibrary.find(UUID(), in: AppTheme.builtIns).id == AppTheme.cremeID)
    }

    @Test func couleurAllerRetour() {
        let rgba = RGBA(hex: 0xE8925A)
        let back = RGBA(rgba.color)
        #expect(abs(back.r - rgba.r) < 0.01 && abs(back.g - rgba.g) < 0.01 && abs(back.b - rgba.b) < 0.01)
    }
}
