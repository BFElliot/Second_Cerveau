import SwiftUI

// MARK: - Couleur sérialisable

/// Couleur stockable (JSON / SwiftData) et convertible en `Color`.
struct RGBA: Codable, Hashable {
    var r: Double
    var g: Double
    var b: Double
    var a: Double = 1

    init(r: Double, g: Double, b: Double, a: Double = 1) {
        self.r = r; self.g = g; self.b = b; self.a = a
    }

    /// `RGBA(hex: 0xECE9E5)`
    init(hex: UInt32, alpha: Double = 1) {
        r = Double((hex >> 16) & 0xFF) / 255
        g = Double((hex >> 8) & 0xFF) / 255
        b = Double(hex & 0xFF) / 255
        a = alpha
    }

    var color: Color { Color(.sRGB, red: r, green: g, blue: b, opacity: a) }

    init(_ color: Color) {
        #if os(macOS)
        let ns = NSColor(color).usingColorSpace(.sRGB) ?? .black
        r = Double(ns.redComponent); g = Double(ns.greenComponent)
        b = Double(ns.blueComponent); a = Double(ns.alphaComponent)
        #else
        var rr: CGFloat = 0, gg: CGFloat = 0, bb: CGFloat = 0, aa: CGFloat = 0
        UIColor(color).getRed(&rr, green: &gg, blue: &bb, alpha: &aa)
        r = Double(rr); g = Double(gg); b = Double(bb); a = Double(aa)
        #endif
    }

    func opacity(_ value: Double) -> RGBA { RGBA(r: r, g: g, b: b, a: value) }
}

// MARK: - Palette

/// Les rôles de couleur utilisés par toute l'interface.
struct ThemePalette: Codable, Hashable {
    var background: RGBA       // fond de l'app
    var glow: RGBA             // halo doux derrière le contenu
    var card: RGBA             // fond des cartes
    var cardBorder: RGBA       // liseré des cartes
    var field: RGBA            // champs de saisie, puces inactives
    var textPrimary: RGBA
    var textSecondary: RGBA
    var accent: RGBA           // sélection, bouton principal (noir dans la vidéo)
    var onAccent: RGBA         // texte sur l'accent
    var success: RGBA          // fait (vert sauge)
    var progress: RGBA         // barres de progression (orange doux)
    var highlight: RGBA        // rose / corail (soins, priorité haute)
    var warning: RGBA          // jaune (priorité moyenne)
    var danger: RGBA           // raté / sauté
    var info: RGBA             // bleu (graphiques, liens)
    var special: RGBA          // violet (graphiques)
}

enum FontDesignOption: String, Codable, CaseIterable, Identifiable {
    case rounded, standard, serif, mono
    var id: String { rawValue }

    var design: Font.Design {
        switch self {
        case .rounded: .rounded
        case .standard: .default
        case .serif: .serif
        case .mono: .monospaced
        }
    }

    var label: String {
        switch self {
        case .rounded: "Arrondie"
        case .standard: "Classique"
        case .serif: "Serif"
        case .mono: "Machine à écrire"
        }
    }
}

enum CardStyle: String, Codable, CaseIterable, Identifiable {
    case frosted, solid, outlined
    var id: String { rawValue }

    var label: String {
        switch self {
        case .frosted: "Givrée"
        case .solid: "Pleine"
        case .outlined: "Contour"
        }
    }
}

// MARK: - Thème

struct AppTheme: Codable, Hashable, Identifiable {
    var id: UUID
    var name: String
    var isDark: Bool
    var palette: ThemePalette
    var cornerRadius: Double = 22
    var fontDesign: FontDesignOption = .rounded
    var cardStyle: CardStyle = .frosted
    var isBuiltIn: Bool = false
    /// Niveau à atteindre pour débloquer le thème (thèmes bonus). `nil` = toujours disponible.
    var requiredLevel: Int? = nil

    var colorScheme: ColorScheme { isDark ? .dark : .light }

    /// Rayon secondaire (éléments à l'intérieur d'une carte).
    var innerRadius: Double { max(6, cornerRadius * 0.6) }

    func isLocked(at level: Int) -> Bool { (requiredLevel ?? 0) > level }

    /// Copie modifiable d'un thème (nouvel identifiant).
    func duplicated(named newName: String) -> AppTheme {
        var copy = self
        copy.id = UUID()
        copy.name = newName
        copy.isBuiltIn = false
        copy.requiredLevel = nil
        return copy
    }
}

// MARK: - Thèmes intégrés

extension AppTheme {
    // Identifiants fixes pour que les plages horaires restent valides d'un lancement à l'autre.
    static let cremeID = UUID(uuidString: "6A1F7C2E-0000-4000-8000-000000000001")!
    static let nuitID = UUID(uuidString: "6A1F7C2E-0000-4000-8000-000000000002")!
    static let saugeID = UUID(uuidString: "6A1F7C2E-0000-4000-8000-000000000003")!
    static let lavandeID = UUID(uuidString: "6A1F7C2E-0000-4000-8000-000000000004")!
    static let terracottaID = UUID(uuidString: "6A1F7C2E-0000-4000-8000-000000000005")!
    static let oceanID = UUID(uuidString: "6A1F7C2E-0000-4000-8000-000000000006")!

    /// Le style de la vidéo modèle : crème chaud, pilule noire, accents pastel.
    static let creme = AppTheme(
        id: cremeID, name: "Crème", isDark: false,
        palette: ThemePalette(
            background: RGBA(hex: 0xECE9E5),
            glow: RGBA(hex: 0xF7F3EE),
            card: RGBA(hex: 0xF7F5F2, alpha: 0.86),
            cardBorder: RGBA(hex: 0xFFFFFF, alpha: 0.7),
            field: RGBA(hex: 0xEEEBE7),
            textPrimary: RGBA(hex: 0x1C1B1A),
            textSecondary: RGBA(hex: 0x9A958F),
            accent: RGBA(hex: 0x1C1B1A),
            onAccent: RGBA(hex: 0xFFFFFF),
            success: RGBA(hex: 0x86AD80),
            progress: RGBA(hex: 0xE8925A),
            highlight: RGBA(hex: 0xE88A8A),
            warning: RGBA(hex: 0xE8C14F),
            danger: RGBA(hex: 0xE07A7A),
            info: RGBA(hex: 0x4F7FD9),
            special: RGBA(hex: 0x7B5CE0)),
        isBuiltIn: true)

    /// Version sombre assortie à « Crème ».
    static let nuit = AppTheme(
        id: nuitID, name: "Nuit", isDark: true,
        palette: ThemePalette(
            background: RGBA(hex: 0x161514),
            glow: RGBA(hex: 0x24211E),
            card: RGBA(hex: 0x22201E, alpha: 0.92),
            cardBorder: RGBA(hex: 0xFFFFFF, alpha: 0.06),
            field: RGBA(hex: 0x2C2A27),
            textPrimary: RGBA(hex: 0xF1EDE6),
            textSecondary: RGBA(hex: 0x8C867E),
            accent: RGBA(hex: 0xF1EDE6),
            onAccent: RGBA(hex: 0x161514),
            success: RGBA(hex: 0x8DB886),
            progress: RGBA(hex: 0xE89A66),
            highlight: RGBA(hex: 0xE59595),
            warning: RGBA(hex: 0xE5C25C),
            danger: RGBA(hex: 0xE07A7A),
            info: RGBA(hex: 0x6E97E6),
            special: RGBA(hex: 0x9479EA)),
        isBuiltIn: true)

    static let sauge = AppTheme(
        id: saugeID, name: "Sauge", isDark: false,
        palette: ThemePalette(
            background: RGBA(hex: 0xE4E9E1),
            glow: RGBA(hex: 0xF1F4EE),
            card: RGBA(hex: 0xF4F6F1, alpha: 0.88),
            cardBorder: RGBA(hex: 0xFFFFFF, alpha: 0.7),
            field: RGBA(hex: 0xE6EBE2),
            textPrimary: RGBA(hex: 0x1F2A1F),
            textSecondary: RGBA(hex: 0x8A968A),
            accent: RGBA(hex: 0x3F5A3F),
            onAccent: RGBA(hex: 0xFFFFFF),
            success: RGBA(hex: 0x6E9E6A),
            progress: RGBA(hex: 0xD99A5B),
            highlight: RGBA(hex: 0xD98A8A),
            warning: RGBA(hex: 0xDDBB52),
            danger: RGBA(hex: 0xD27272),
            info: RGBA(hex: 0x5A86C9),
            special: RGBA(hex: 0x8268CF)),
        isBuiltIn: true)

    static let lavande = AppTheme(
        id: lavandeID, name: "Lavande", isDark: false,
        palette: ThemePalette(
            background: RGBA(hex: 0xE9E6EF),
            glow: RGBA(hex: 0xF5F2FA),
            card: RGBA(hex: 0xF6F4FA, alpha: 0.88),
            cardBorder: RGBA(hex: 0xFFFFFF, alpha: 0.7),
            field: RGBA(hex: 0xEAE6F1),
            textPrimary: RGBA(hex: 0x221E2E),
            textSecondary: RGBA(hex: 0x958FA3),
            accent: RGBA(hex: 0x4B3F72),
            onAccent: RGBA(hex: 0xFFFFFF),
            success: RGBA(hex: 0x82AA8F),
            progress: RGBA(hex: 0xB58AE0),
            highlight: RGBA(hex: 0xE58FB4),
            warning: RGBA(hex: 0xE5C25C),
            danger: RGBA(hex: 0xDB7A8A),
            info: RGBA(hex: 0x6C8FE0),
            special: RGBA(hex: 0x8C6CE0)),
        isBuiltIn: true)

    static let terracotta = AppTheme(
        id: terracottaID, name: "Terracotta", isDark: false,
        palette: ThemePalette(
            background: RGBA(hex: 0xEFE4DA),
            glow: RGBA(hex: 0xF8EFE6),
            card: RGBA(hex: 0xFAF3EC, alpha: 0.88),
            cardBorder: RGBA(hex: 0xFFFFFF, alpha: 0.6),
            field: RGBA(hex: 0xF1E6DC),
            textPrimary: RGBA(hex: 0x2E1F17),
            textSecondary: RGBA(hex: 0xA48F80),
            accent: RGBA(hex: 0xA4512F),
            onAccent: RGBA(hex: 0xFFFFFF),
            success: RGBA(hex: 0x8CA872),
            progress: RGBA(hex: 0xD9774A),
            highlight: RGBA(hex: 0xE08C7A),
            warning: RGBA(hex: 0xE2B24C),
            danger: RGBA(hex: 0xC9583F),
            info: RGBA(hex: 0x5B82B5),
            special: RGBA(hex: 0x8A6AB8)),
        isBuiltIn: true)

    static let ocean = AppTheme(
        id: oceanID, name: "Océan", isDark: true,
        palette: ThemePalette(
            background: RGBA(hex: 0x0F1A24),
            glow: RGBA(hex: 0x16293A),
            card: RGBA(hex: 0x172634, alpha: 0.92),
            cardBorder: RGBA(hex: 0xFFFFFF, alpha: 0.07),
            field: RGBA(hex: 0x1E3142),
            textPrimary: RGBA(hex: 0xE6EEF5),
            textSecondary: RGBA(hex: 0x7F93A6),
            accent: RGBA(hex: 0x7CC4E8),
            onAccent: RGBA(hex: 0x0F1A24),
            success: RGBA(hex: 0x6CC3A0),
            progress: RGBA(hex: 0xF0A868),
            highlight: RGBA(hex: 0xEE8FA0),
            warning: RGBA(hex: 0xEAC85E),
            danger: RGBA(hex: 0xE57A7A),
            info: RGBA(hex: 0x7CC4E8),
            special: RGBA(hex: 0xA48BEB)),
        isBuiltIn: true)

    static let builtIns: [AppTheme] = [.creme, .nuit, .sauge, .lavande, .terracotta, .ocean]
}

// MARK: - Thèmes bonus (débloqués en montant de niveau)

extension AppTheme {
    static let auroreID = UUID(uuidString: "6A1F7C2E-0000-4000-8000-000000000007")!
    static let foretID = UUID(uuidString: "6A1F7C2E-0000-4000-8000-000000000008")!
    static let orID = UUID(uuidString: "6A1F7C2E-0000-4000-8000-000000000009")!
    static let cosmosID = UUID(uuidString: "6A1F7C2E-0000-4000-8000-00000000000A")!

    /// Lever de soleil : rose poudré et pêche.
    static let aurore = AppTheme(
        id: auroreID, name: "Aurore", isDark: false,
        palette: ThemePalette(
            background: RGBA(hex: 0xF3E7E4),
            glow: RGBA(hex: 0xFFF1E6),
            card: RGBA(hex: 0xFFF8F4, alpha: 0.88),
            cardBorder: RGBA(hex: 0xFFFFFF, alpha: 0.7),
            field: RGBA(hex: 0xF6E9E4),
            textPrimary: RGBA(hex: 0x2C1E24),
            textSecondary: RGBA(hex: 0xA8919A),
            accent: RGBA(hex: 0xC9577D),
            onAccent: RGBA(hex: 0xFFFFFF),
            success: RGBA(hex: 0x8DBF9A),
            progress: RGBA(hex: 0xF29E6D),
            highlight: RGBA(hex: 0xF08BA8),
            warning: RGBA(hex: 0xF2C46D),
            danger: RGBA(hex: 0xE0707A),
            info: RGBA(hex: 0x7FA0E6),
            special: RGBA(hex: 0xA77FE0)),
        cornerRadius: 24, isBuiltIn: true, requiredLevel: 3)

    /// Sous-bois sombre, vert mousse.
    static let foret = AppTheme(
        id: foretID, name: "Forêt", isDark: true,
        palette: ThemePalette(
            background: RGBA(hex: 0x111A15),
            glow: RGBA(hex: 0x1D2D23),
            card: RGBA(hex: 0x18241D, alpha: 0.92),
            cardBorder: RGBA(hex: 0xFFFFFF, alpha: 0.06),
            field: RGBA(hex: 0x213128),
            textPrimary: RGBA(hex: 0xE4EEE6),
            textSecondary: RGBA(hex: 0x7F9586),
            accent: RGBA(hex: 0x9BCB8E),
            onAccent: RGBA(hex: 0x111A15),
            success: RGBA(hex: 0x7FC48A),
            progress: RGBA(hex: 0xE0A465),
            highlight: RGBA(hex: 0xE09A8E),
            warning: RGBA(hex: 0xD9C466),
            danger: RGBA(hex: 0xE07A6E),
            info: RGBA(hex: 0x79A9D9),
            special: RGBA(hex: 0xB49AE0)),
        fontDesign: .standard, isBuiltIn: true, requiredLevel: 6)

    /// Noir chaud et dorures, typographie serif.
    static let or = AppTheme(
        id: orID, name: "Or", isDark: true,
        palette: ThemePalette(
            background: RGBA(hex: 0x15130F),
            glow: RGBA(hex: 0x2B2416),
            card: RGBA(hex: 0x1F1B14, alpha: 0.94),
            cardBorder: RGBA(hex: 0xE8C77A, alpha: 0.14),
            field: RGBA(hex: 0x2A2419),
            textPrimary: RGBA(hex: 0xF3E9D2),
            textSecondary: RGBA(hex: 0x9C8F74),
            accent: RGBA(hex: 0xE2BE6A),
            onAccent: RGBA(hex: 0x15130F),
            success: RGBA(hex: 0xA9C27A),
            progress: RGBA(hex: 0xE8A55A),
            highlight: RGBA(hex: 0xE69A84),
            warning: RGBA(hex: 0xF0CC6A),
            danger: RGBA(hex: 0xE07A66),
            info: RGBA(hex: 0x8FB0D9),
            special: RGBA(hex: 0xC9A0E8)),
        cornerRadius: 18, fontDesign: .serif, isBuiltIn: true, requiredLevel: 10)

    /// Espace profond, violet et néons doux.
    static let cosmos = AppTheme(
        id: cosmosID, name: "Cosmos", isDark: true,
        palette: ThemePalette(
            background: RGBA(hex: 0x0D0B1E),
            glow: RGBA(hex: 0x2A1E55),
            card: RGBA(hex: 0x171433, alpha: 0.9),
            cardBorder: RGBA(hex: 0xFFFFFF, alpha: 0.08),
            field: RGBA(hex: 0x221E44),
            textPrimary: RGBA(hex: 0xEDE9FF),
            textSecondary: RGBA(hex: 0x8E88B8),
            accent: RGBA(hex: 0xB59CFF),
            onAccent: RGBA(hex: 0x0D0B1E),
            success: RGBA(hex: 0x7FD6B5),
            progress: RGBA(hex: 0xFF9E7A),
            highlight: RGBA(hex: 0xFF8FC8),
            warning: RGBA(hex: 0xFFD36E),
            danger: RGBA(hex: 0xFF7A8A),
            info: RGBA(hex: 0x7FB8FF),
            special: RGBA(hex: 0xB59CFF)),
        cornerRadius: 24, isBuiltIn: true, requiredLevel: 15)

    static let bonus: [AppTheme] = [.aurore, .foret, .or, .cosmos]
}

// MARK: - Environnement

private struct ThemeKey: EnvironmentKey {
    static let defaultValue: AppTheme = .creme
}

extension EnvironmentValues {
    var theme: AppTheme {
        get { self[ThemeKey.self] }
        set { self[ThemeKey.self] = newValue }
    }
}
