import SwiftUI

/// Cadre commun des fiches d'édition : Annuler / titre / Enregistrer, contenu défilant.
struct SheetScaffold<Content: View>: View {
    @Environment(\.theme) private var theme
    @Environment(\.dismiss) private var dismiss
    var title: String
    var saveLabel = "Enregistrer"
    var canSave = true
    var onSave: () -> Void
    var onDelete: (() -> Void)? = nil
    @ViewBuilder var content: Content

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Button("Annuler") { dismiss() }.buttonStyle(SoftButtonStyle())
                Spacer()
                Text(title).font(.system(size: 16, weight: .semibold))
                Spacer()
                Button(saveLabel) {
                    onSave()
                    dismiss()
                }
                .buttonStyle(PrimaryButtonStyle(fullWidth: false))
                .disabled(!canSave)
                .opacity(canSave ? 1 : 0.4)
            }
            .padding(18)

            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    content
                    if let onDelete {
                        Button(role: .destructive) {
                            onDelete()
                            dismiss()
                        } label: {
                            Label("Supprimer", systemImage: "trash")
                                .font(.system(size: 13, weight: .medium))
                                .foregroundStyle(theme.palette.danger.color)
                        }
                        .buttonStyle(.plain)
                        .padding(.top, 8)
                    }
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 30)
            }
        }
        .background(AppBackground())
        .foregroundStyle(theme.palette.textPrimary.color)
        #if os(macOS)
        .frame(minWidth: 460, minHeight: 480)
        #endif
        #if os(iOS)
        .presentationDetents([.medium, .large])
        #endif
    }
}

/// Libellé de champ dans une fiche.
struct FieldLabel: View {
    var text: String
    init(_ text: String) { self.text = text }
    var body: some View { SecondaryText(text.uppercased(), size: 10).padding(.bottom, -6) }
}

/// Choix des jours de la semaine (L M M J V S D) sur un masque de bits.
struct WeekdayPicker: View {
    @Environment(\.theme) private var theme
    @Binding var mask: Int
    /// Autorise à ne garder aucun jour.
    var allowsEmpty = false

    var body: some View {
        HStack(spacing: 6) {
            ForEach(WeekdayMask.mondayFirst, id: \.weekday) { day in
                let on = WeekdayMask.contains(mask, weekday: day.weekday)
                Button {
                    let next = WeekdayMask.toggled(mask, weekday: day.weekday)
                    if next != 0 || allowsEmpty { mask = next }
                } label: {
                    Text(day.letter)
                        .font(.system(size: 12, weight: .semibold))
                        .frame(width: 30, height: 30)
                        .foregroundStyle(on ? theme.palette.onAccent.color : theme.palette.textSecondary.color)
                        .background(Circle().fill(on ? theme.palette.accent.color : theme.palette.field.color))
                }
                .buttonStyle(.plain)
            }
        }
    }
}

extension TaskPriority {
    func color(in palette: ThemePalette) -> Color {
        switch self {
        case .high: palette.highlight.color
        case .medium: palette.warning.color
        case .low: palette.textSecondary.opacity(0.6).color
        case .none: palette.textSecondary.opacity(0.25).color
        }
    }
}
