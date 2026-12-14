import SwiftData
import SwiftUI

/// Clés des réglages de thème, propres à chaque appareil.
enum ThemePrefs {
    static let mode = "theme.mode"
    static let fixed = "theme.fixed"
    static let light = "theme.light"
    static let dark = "theme.dark"
    static let fallback = "theme.fallback"
}

/// Accès aux thèmes disponibles (intégrés + créés par l'utilisateur).
enum ThemeLibrary {
    /// Thèmes intégrés, thèmes bonus (verrouillés ou non), puis thèmes personnels.
    static func all(_ stored: [StoredTheme]) -> [AppTheme] {
        AppTheme.builtIns + AppTheme.bonus + stored.compactMap(\.theme).sorted { $0.name < $1.name }
    }

    /// Un thème encore verrouillé au niveau `level` est remplacé par `fallback`.
    static func find(_ id: UUID?, in themes: [AppTheme], fallback: AppTheme = .creme, level: Int = .max) -> AppTheme {
        guard let id, let theme = themes.first(where: { $0.id == id }), !theme.isLocked(at: level) else { return fallback }
        return theme
    }

    /// Choisit le thème à afficher selon le mode réglé.
    static func resolve(mode: ThemeMode, themes: [AppTheme], slots: [ThemeSlot],
                        fixedID: UUID?, lightID: UUID?, darkID: UUID?, fallbackID: UUID?,
                        systemScheme: ColorScheme, date: Date, level: Int = .max) -> AppTheme {
        switch mode {
        case .fixed:
            return find(fixedID, in: themes, level: level)
        case .system:
            return systemScheme == .dark
                ? find(darkID, in: themes, fallback: .nuit, level: level)
                : find(lightID, in: themes, level: level)
        case .schedule:
            let id = ThemeScheduler.activeThemeID(at: date, slots: slots, calendar: .app) ?? fallbackID
            return find(id, in: themes, level: level)
        }
    }
}

/// Résout le thème actif et l'applique à tout le contenu (couleurs, police, clair/sombre).
/// En mode « plages », le thème est réévalué à chaque minute.
struct ThemeHost<Content: View>: View {
    @Query(sort: \StoredTheme.updatedAt) private var storedThemes: [StoredTheme]
    @Query(sort: \StoredThemeSlot.order) private var storedSlots: [StoredThemeSlot]
    @AppStorage(ThemePrefs.mode) private var modeRaw = ThemeMode.fixed.rawValue
    @AppStorage(ThemePrefs.fixed) private var fixedID = AppTheme.cremeID.uuidString
    @AppStorage(ThemePrefs.light) private var lightID = AppTheme.cremeID.uuidString
    @AppStorage(ThemePrefs.dark) private var darkID = AppTheme.nuitID.uuidString
    @AppStorage(ThemePrefs.fallback) private var fallbackID = AppTheme.cremeID.uuidString
    @Environment(\.colorScheme) private var systemScheme
    @Environment(GameCenter.self) private var game
    @ViewBuilder var content: Content

    private var mode: ThemeMode { ThemeMode(rawValue: modeRaw) ?? .fixed }

    var body: some View {
        if mode == .schedule {
            TimelineView(.everyMinute) { context in
                themed(at: context.date)
            }
        } else {
            themed(at: .now)
        }
    }

    private func themed(at date: Date) -> some View {
        let theme = ThemeLibrary.resolve(
            mode: mode,
            themes: ThemeLibrary.all(storedThemes),
            slots: storedSlots.map(\.slot),
            fixedID: UUID(uuidString: fixedID),
            lightID: UUID(uuidString: lightID),
            darkID: UUID(uuidString: darkID),
            fallbackID: UUID(uuidString: fallbackID),
            systemScheme: systemScheme,
            date: date,
            level: game.level)
        return content
            .environment(\.theme, theme)
            .fontDesign(theme.fontDesign.design)
            .tint(theme.palette.accent.color)
            .preferredColorScheme(mode == .system ? nil : theme.colorScheme)
    }
}

/// Fond de l'app : couleur du thème et halo doux en haut.
struct AppBackground: View {
    @Environment(\.theme) private var theme

    var body: some View {
        ZStack {
            theme.palette.background.color
            RadialGradient(colors: [theme.palette.glow.color, theme.palette.background.color.opacity(0)],
                           center: UnitPoint(x: 0.5, y: 0), startRadius: 0, endRadius: 700)
        }
        .ignoresSafeArea()
    }
}
