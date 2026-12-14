import SwiftUI

// MARK: - Carte

/// Fond de carte selon le style du thème (givrée, pleine, contour).
struct CardBackground: View {
    @Environment(\.theme) private var theme
    var inverted = false

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: theme.cornerRadius, style: .continuous)
        let p = theme.palette
        if inverted {
            shape.fill(p.accent.color)
                .shadow(color: .black.opacity(0.12), radius: 14, y: 6)
        } else {
            switch theme.cardStyle {
            case .frosted:
                shape.fill(p.card.color)
                    .overlay(shape.strokeBorder(p.cardBorder.color, lineWidth: 1))
                    .shadow(color: .black.opacity(theme.isDark ? 0.25 : 0.05), radius: 16, y: 6)
            case .solid:
                shape.fill(p.card.opacity(1).color)
                    .shadow(color: .black.opacity(theme.isDark ? 0.3 : 0.07), radius: 10, y: 4)
            case .outlined:
                shape.fill(p.card.opacity(0.35).color)
                    .overlay(shape.strokeBorder(p.textSecondary.opacity(0.35).color, lineWidth: 1))
            }
        }
    }
}

struct Card<Content: View>: View {
    var padding: CGFloat = 18
    var inverted = false
    @ViewBuilder var content: Content

    var body: some View {
        content
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .topLeading)
            .background(CardBackground(inverted: inverted))
    }
}

/// En-tête de carte : titre à gauche, compteur et bouton + à droite.
struct CardHeader<Trailing: View>: View {
    @Environment(\.theme) private var theme
    var title: String
    var count: String? = nil
    var onAdd: (() -> Void)? = nil
    @ViewBuilder var trailing: Trailing

    var body: some View {
        HStack(alignment: .center, spacing: 8) {
            Text(title)
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(theme.palette.textPrimary.color)
            Spacer(minLength: 8)
            trailing
            if let count {
                Text(count)
                    .font(.system(size: 12))
                    .foregroundStyle(theme.palette.textSecondary.color)
                    .monospacedDigit()
            }
            if let onAdd { RoundAddButton(action: onAdd) }
        }
    }
}

extension CardHeader where Trailing == EmptyView {
    init(title: String, count: String? = nil, onAdd: (() -> Void)? = nil) {
        self.init(title: title, count: count, onAdd: onAdd) { EmptyView() }
    }
}

// MARK: - Boutons

struct RoundAddButton: View {
    @Environment(\.theme) private var theme
    var size: CGFloat = 26
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: "plus")
                .font(.system(size: size * 0.45, weight: .bold))
                .foregroundStyle(theme.palette.onAccent.color)
                .frame(width: size, height: size)
                .background(Circle().fill(theme.palette.accent.color))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Ajouter")
    }
}

/// Gros bouton plein (« Ajouter la tâche »).
struct PrimaryButtonStyle: ButtonStyle {
    @Environment(\.theme) private var theme
    var fullWidth = true

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 14, weight: .semibold))
            .foregroundStyle(theme.palette.onAccent.color)
            .padding(.horizontal, 18)
            .padding(.vertical, 11)
            .frame(maxWidth: fullWidth ? .infinity : nil)
            .background(Capsule().fill(theme.palette.accent.color))
            .opacity(configuration.isPressed ? 0.8 : 1)
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
    }
}

/// Petit bouton secondaire en pilule claire (« Aujourd'hui », « Calendrier »).
struct SoftButtonStyle: ButtonStyle {
    @Environment(\.theme) private var theme

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 12, weight: .medium))
            .foregroundStyle(theme.palette.textPrimary.color)
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .background(Capsule().fill(theme.palette.field.color))
            .overlay(Capsule().strokeBorder(theme.palette.cardBorder.color))
            .opacity(configuration.isPressed ? 0.7 : 1)
    }
}

/// Bouton rond avec chevron, pour naviguer entre dates.
struct CircleIconButton: View {
    @Environment(\.theme) private var theme
    var systemName: String
    var size: CGFloat = 30
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: size * 0.38, weight: .semibold))
                .foregroundStyle(theme.palette.textPrimary.color)
                .frame(width: size, height: size)
                .background(Circle().fill(theme.palette.card.opacity(1).color))
                .overlay(Circle().strokeBorder(theme.palette.cardBorder.color))
                .shadow(color: .black.opacity(0.05), radius: 4, y: 2)
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Navigation de dates

struct DateNavigator: View {
    @Environment(\.theme) private var theme
    var title: String
    var titleSize: CGFloat = 24
    var onPrevious: () -> Void
    var onNext: () -> Void
    var todayLabel: String? = nil
    var onToday: (() -> Void)? = nil

    var body: some View {
        HStack(spacing: 10) {
            CircleIconButton(systemName: "chevron.left", action: onPrevious)
            Text(title)
                .font(.system(size: titleSize, weight: .medium))
                .foregroundStyle(theme.palette.textPrimary.color)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            CircleIconButton(systemName: "chevron.right", action: onNext)
            if let todayLabel, let onToday {
                Button(todayLabel, action: onToday).buttonStyle(SoftButtonStyle())
            }
        }
    }
}

// MARK: - Sélecteurs

/// Choix exclusif en pilules (« Jour / Semaine »).
struct SegmentedPills<Value: Hashable>: View {
    @Environment(\.theme) private var theme
    var options: [(Value, String)]
    @Binding var selection: Value
    @Namespace private var ns

    var body: some View {
        HStack(spacing: 2) {
            ForEach(options, id: \.0) { value, label in
                let selected = value == selection
                Button {
                    withAnimation(.snappy(duration: 0.25)) { selection = value }
                } label: {
                    Text(label)
                        .font(.system(size: 12, weight: selected ? .semibold : .regular))
                        .foregroundStyle(selected ? theme.palette.onAccent.color : theme.palette.textSecondary.color)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background {
                            if selected {
                                Capsule().fill(theme.palette.accent.color)
                                    .matchedGeometryEffect(id: "seg", in: ns)
                            }
                        }
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(3)
        .background(Capsule().fill(theme.palette.card.color))
        .overlay(Capsule().strokeBorder(theme.palette.cardBorder.color))
    }
}

/// Puce sélectionnable avec pastille de couleur optionnelle (priorités, humeur, catégories).
struct Chip: View {
    @Environment(\.theme) private var theme
    var label: String
    var dot: Color? = nil
    var isSelected: Bool
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 5) {
                if let dot { Circle().fill(dot).frame(width: 6, height: 6) }
                Text(label).font(.system(size: 12, weight: isSelected ? .semibold : .regular))
            }
            .foregroundStyle(isSelected ? theme.palette.onAccent.color : theme.palette.textSecondary.color)
            .padding(.horizontal, 11)
            .padding(.vertical, 7)
            .background(Capsule().fill(isSelected ? theme.palette.accent.color : theme.palette.field.color))
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Cases à cocher et progression

enum CheckState { case todo, done, skipped }

/// Le rond à cocher de la vidéo : vide, coche verte pleine ou ✕ rouge.
struct CheckCircle: View {
    @Environment(\.theme) private var theme
    var state: CheckState
    var size: CGFloat = 22

    var body: some View {
        ZStack {
            switch state {
            case .done:
                Circle().fill(theme.palette.success.color)
                Image(systemName: "checkmark")
                    .font(.system(size: size * 0.45, weight: .bold))
                    .foregroundStyle(.white)
            case .todo:
                Circle().strokeBorder(theme.palette.textSecondary.opacity(0.4).color, lineWidth: 1.5)
            case .skipped:
                Circle().strokeBorder(theme.palette.danger.color, lineWidth: 1.5)
                Image(systemName: "xmark")
                    .font(.system(size: size * 0.38, weight: .semibold))
                    .foregroundStyle(theme.palette.danger.color)
            }
        }
        .frame(width: size, height: size)
        .contentShape(Circle())
    }
}

struct CheckButton: View {
    var state: CheckState
    var size: CGFloat = 22
    var action: () -> Void

    var body: some View {
        Button {
            withAnimation(.snappy(duration: 0.2)) { action() }
        } label: {
            CheckCircle(state: state, size: size)
        }
        .buttonStyle(.plain)
        .sensoryFeedback(.selection, trigger: state == .done)
    }
}

struct ProgressBar: View {
    @Environment(\.theme) private var theme
    var progress: Double
    var color: Color? = nil
    var height: CGFloat = 4

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(theme.palette.textSecondary.opacity(0.15).color)
                Capsule().fill(color ?? theme.palette.progress.color)
                    .frame(width: geo.size.width * min(max(progress, 0), 1))
            }
        }
        .frame(height: height)
        .animation(.snappy, value: progress)
    }
}

/// Anneau de progression autour d'un numéro de jour.
struct ProgressRing<Label: View>: View {
    @Environment(\.theme) private var theme
    var progress: Double
    var size: CGFloat = 30
    var lineWidth: CGFloat = 2
    var tint: Color? = nil
    var track: Color? = nil
    @ViewBuilder var label: Label

    var body: some View {
        ZStack {
            Circle().stroke(track ?? theme.palette.textSecondary.opacity(0.25).color, lineWidth: lineWidth)
            Circle()
                .trim(from: 0, to: min(max(progress, 0), 1))
                .stroke(tint ?? theme.palette.textPrimary.color, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
            label
        }
        .frame(width: size, height: size)
        .animation(.snappy, value: progress)
    }
}

/// Les 7 pastilles de série sous une habitude.
struct StreakDots: View {
    @Environment(\.theme) private var theme
    var values: [Bool]

    var body: some View {
        HStack(spacing: 3) {
            ForEach(values.indices, id: \.self) { i in
                Circle()
                    .fill(values[i] ? theme.palette.success.color : theme.palette.textSecondary.opacity(0.25).color)
                    .frame(width: 5, height: 5)
            }
        }
    }
}

// MARK: - Champs

struct ThemedFieldStyle: TextFieldStyle {
    @Environment(\.theme) private var theme

    func _body(configuration: TextField<Self._Label>) -> some View {
        configuration
            .textFieldStyle(.plain)
            .font(.system(size: 14))
            .foregroundStyle(theme.palette.textPrimary.color)
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .background(RoundedRectangle(cornerRadius: theme.innerRadius, style: .continuous).fill(theme.palette.field.color))
    }
}

// MARK: - Textes utilitaires

struct SecondaryText: View {
    @Environment(\.theme) private var theme
    var text: String
    var size: CGFloat = 12

    init(_ text: String, size: CGFloat = 12) {
        self.text = text
        self.size = size
    }

    var body: some View {
        Text(text)
            .font(.system(size: size))
            .foregroundStyle(theme.palette.textSecondary.color)
    }
}

struct EmptyHint: View {
    @Environment(\.theme) private var theme
    var text: String

    var body: some View {
        Text(text)
            .font(.system(size: 12))
            .foregroundStyle(theme.palette.textSecondary.color)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.vertical, 6)
    }
}

/// Menu « … » d'une ligne.
struct RowMenu<Items: View>: View {
    @Environment(\.theme) private var theme
    @ViewBuilder var items: Items

    var body: some View {
        Menu {
            items
        } label: {
            Image(systemName: "ellipsis")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(theme.palette.textSecondary.color)
                .frame(width: 26, height: 22)
                .contentShape(Rectangle())
        }
        .menuStyle(.button)
        .buttonStyle(.plain)
        .menuIndicator(.hidden)
        .fixedSize()
    }
}

// MARK: - Mise en page

/// Disposition en lignes qui passent à la ligne (puces de catégories).
struct FlowLayout: Layout {
    var spacing: CGFloat = 6

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let maxWidth = proposal.width ?? .infinity
        var x: CGFloat = 0, y: CGFloat = 0, rowHeight: CGFloat = 0, widest: CGFloat = 0
        for view in subviews {
            let size = view.sizeThatFits(.unspecified)
            if x + size.width > maxWidth, x > 0 {
                y += rowHeight + spacing
                x = 0
                rowHeight = 0
            }
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
            widest = max(widest, x - spacing)
        }
        return CGSize(width: proposal.width ?? widest, height: y + rowHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX, y = bounds.minY, rowHeight: CGFloat = 0
        for view in subviews {
            let size = view.sizeThatFits(.unspecified)
            if x + size.width > bounds.maxX, x > bounds.minX {
                y += rowHeight + spacing
                x = bounds.minX
                rowHeight = 0
            }
            view.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }
    }
}

/// Page défilante centrée, largeur maximale commune à tous les onglets.
struct PageScroll<Content: View>: View {
    @Environment(\.isCompactLayout) private var compact
    var maxWidth: CGFloat = 1120
    @ViewBuilder var content: Content

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                content
            }
            .frame(maxWidth: maxWidth)
            .padding(.horizontal, compact ? 14 : 28)
            .padding(.top, 8)
            .padding(.bottom, 40)
            .frame(maxWidth: .infinity)
        }
        .scrollIndicators(.hidden)
    }
}

/// Texte d'aide en bas de page, comme dans la vidéo.
struct FooterHint: View {
    var text = "Touchez un rond pour cocher. Le bouton … permet de modifier, déplacer, copier ou supprimer."
    var body: some View { SecondaryText(text, size: 11).padding(.top, 4) }
}

// MARK: - Mise en page compacte

private struct CompactLayoutKey: EnvironmentKey { static let defaultValue = false }

extension EnvironmentValues {
    /// Vrai quand la fenêtre est étroite (iPhone, petite fenêtre Mac).
    var isCompactLayout: Bool {
        get { self[CompactLayoutKey.self] }
        set { self[CompactLayoutKey.self] = newValue }
    }
}

/// Grille de colonnes qui passe en une colonne en mode compact.
struct AdaptiveColumns<Content: View>: View {
    @Environment(\.isCompactLayout) private var compact
    var spacing: CGFloat = 16
    @ViewBuilder var content: Content

    var body: some View {
        if compact {
            VStack(alignment: .leading, spacing: spacing) { content }
        } else {
            HStack(alignment: .top, spacing: spacing) { content }
        }
    }
}
