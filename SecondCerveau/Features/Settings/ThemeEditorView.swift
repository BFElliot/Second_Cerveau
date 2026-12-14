import SwiftUI

/// Éditeur de thème : couleurs, arrondis, police, style des cartes, avec aperçu en direct.
struct ThemeEditorView: View {
    @Environment(\.theme) private var appTheme
    @Environment(\.dismiss) private var dismiss
    @Environment(\.isCompactLayout) private var compact
    @State var draft: AppTheme
    var onSave: (AppTheme) -> Void

    init(draft: AppTheme, onSave: @escaping (AppTheme) -> Void) {
        _draft = State(initialValue: draft)
        self.onSave = onSave
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Button("Annuler") { dismiss() }.buttonStyle(SoftButtonStyle())
                Spacer()
                Text("Modifier le thème").font(.system(size: 16, weight: .semibold))
                Spacer()
                Button("Enregistrer") {
                    onSave(draft)
                    dismiss()
                }
                .buttonStyle(PrimaryButtonStyle(fullWidth: false))
                .disabled(draft.name.trimmingCharacters(in: .whitespaces).isEmpty)
            }
            .padding(18)

            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    // L'aperçu utilise le thème en cours d'édition.
                    ThemePreview()
                        .environment(\.theme, draft)
                        .fontDesign(draft.fontDesign.design)

                    Card {
                        VStack(alignment: .leading, spacing: 12) {
                            CardHeader(title: "Général")
                            TextField("Nom du thème", text: $draft.name).textFieldStyle(ThemedFieldStyle())
                            Toggle("Thème sombre (claviers et menus du système en sombre)", isOn: $draft.isDark)
                                .font(.system(size: 13))
                            VStack(alignment: .leading, spacing: 6) {
                                SecondaryText("Arrondi des cartes : \(Int(draft.cornerRadius)) pt")
                                Slider(value: $draft.cornerRadius, in: 4...32, step: 1)
                            }
                            VStack(alignment: .leading, spacing: 6) {
                                SecondaryText("Police")
                                SegmentedPills(options: FontDesignOption.allCases.map { ($0, $0.label) }, selection: $draft.fontDesign)
                            }
                            VStack(alignment: .leading, spacing: 6) {
                                SecondaryText("Cartes")
                                SegmentedPills(options: CardStyle.allCases.map { ($0, $0.label) }, selection: $draft.cardStyle)
                            }
                        }
                    }

                    Card {
                        VStack(alignment: .leading, spacing: 4) {
                            CardHeader(title: "Couleurs")
                            colorGroup("Fond et cartes", [
                                ("Fond", \.background, false), ("Halo", \.glow, false),
                                ("Cartes", \.card, true), ("Liseré des cartes", \.cardBorder, true),
                                ("Champs et puces", \.field, false),
                            ])
                            colorGroup("Texte et sélection", [
                                ("Texte", \.textPrimary, false), ("Texte secondaire", \.textSecondary, false),
                                ("Sélection / bouton", \.accent, false), ("Texte sur sélection", \.onAccent, false),
                            ])
                            colorGroup("Couleurs de catégorie", [
                                ("Fait", \.success, false), ("Progression", \.progress, false),
                                ("Rose / priorité haute", \.highlight, false), ("Jaune / priorité moyenne", \.warning, false),
                                ("Raté", \.danger, false), ("Bleu", \.info, false), ("Violet", \.special, false),
                            ])
                        }
                    }
                }
                .padding(.horizontal, 18)
                .padding(.bottom, 30)
            }
        }
        .background(AppBackground())
        .foregroundStyle(appTheme.palette.textPrimary.color)
        #if os(macOS)
        .frame(minWidth: 620, minHeight: 700)
        #endif
    }

    private func colorGroup(_ title: String, _ items: [(String, WritableKeyPath<ThemePalette, RGBA>, Bool)]) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            SecondaryText(title.uppercased(), size: 10)
                .padding(.top, 10)
            ForEach(items, id: \.0) { label, keyPath, opacity in
                ColorPicker(selection: colorBinding(keyPath), supportsOpacity: opacity) {
                    Text(label).font(.system(size: 13))
                }
                .padding(.vertical, 3)
            }
        }
    }

    private func colorBinding(_ keyPath: WritableKeyPath<ThemePalette, RGBA>) -> Binding<Color> {
        Binding(
            get: { draft.palette[keyPath: keyPath].color },
            set: { draft.palette[keyPath: keyPath] = RGBA($0) })
    }
}

/// Mini écran qui montre les composants principaux avec le thème courant.
private struct ThemePreview: View {
    @Environment(\.theme) private var theme
    @State private var tab = 0
    @State private var chip = 2

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            SegmentedPills(options: [(0, "Aujourd'hui"), (1, "Travail"), (2, "Calendrier")], selection: $tab)
            HStack(alignment: .top, spacing: 12) {
                Card {
                    VStack(alignment: .leading, spacing: 10) {
                        CardHeader(title: "Travail", count: "2/3", onAdd: {})
                        ProgressBar(progress: 0.66)
                        row("Relire le dossier", .done)
                        row("Appeler le client", .todo)
                        row("Ancienne tâche", .skipped)
                    }
                }
                Card {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            PebbleStack(segments: [
                                PebbleSegment(name: "1", color: theme.palette.success.color, progress: 1),
                                PebbleSegment(name: "2", color: theme.palette.highlight.color, progress: 0.6),
                                PebbleSegment(name: "3", color: theme.palette.progress.color, progress: 0.4),
                            ], width: 56)
                            Text("80 %").font(.system(size: 30, weight: .bold))
                        }
                        HStack(spacing: 6) {
                            Chip(label: "Haute", dot: theme.palette.highlight.color, isSelected: chip == 1) { chip = 1 }
                            Chip(label: "Moyenne", dot: theme.palette.warning.color, isSelected: chip == 2) { chip = 2 }
                        }
                        Button("Ajouter") {}.buttonStyle(PrimaryButtonStyle())
                    }
                }
            }
        }
        .padding(16)
        .background(
            AppBackground()
                .clipShape(RoundedRectangle(cornerRadius: theme.cornerRadius + 6, style: .continuous)))
        .foregroundStyle(theme.palette.textPrimary.color)
    }

    private func row(_ title: String, _ state: CheckState) -> some View {
        HStack(spacing: 8) {
            CheckCircle(state: state, size: 18)
            Text(title).font(.system(size: 12))
                .strikethrough(state == .done)
                .foregroundStyle(state == .done ? theme.palette.textSecondary.color : theme.palette.textPrimary.color)
        }
    }
}
