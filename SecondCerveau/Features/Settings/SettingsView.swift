import SwiftData
import SwiftUI

/// Réglages : pour l'instant la personnalisation de l'apparence.
struct SettingsView: View {
    @Environment(\.theme) private var theme
    @Environment(\.dismiss) private var dismiss
    var isSheet: Bool

    var body: some View {
        VStack(spacing: 0) {
            if isSheet {
                HStack {
                    Text("Personnalisation").font(.system(size: 22, weight: .bold))
                    Spacer()
                    Button("Fermer") { dismiss() }.buttonStyle(SoftButtonStyle())
                }
                .padding(.horizontal, 24)
                .padding(.top, 22)
                .padding(.bottom, 6)
            }
            PersonalizationView()
        }
        .background(AppBackground())
        .foregroundStyle(theme.palette.textPrimary.color)
        #if os(macOS)
        .frame(minWidth: 700, minHeight: 640)
        #endif
    }
}

struct PersonalizationView: View {
    @Environment(\.theme) private var theme
    @Environment(\.modelContext) private var context
    @Query(sort: \StoredTheme.updatedAt) private var storedThemes: [StoredTheme]
    @Query(sort: \StoredThemeSlot.order) private var storedSlots: [StoredThemeSlot]
    @AppStorage(ThemePrefs.mode) private var modeRaw = ThemeMode.fixed.rawValue
    @AppStorage(ThemePrefs.fixed) private var fixedID = AppTheme.cremeID.uuidString
    @AppStorage(ThemePrefs.light) private var lightID = AppTheme.cremeID.uuidString
    @AppStorage(ThemePrefs.dark) private var darkID = AppTheme.nuitID.uuidString
    @AppStorage(ThemePrefs.fallback) private var fallbackID = AppTheme.cremeID.uuidString
    @Environment(GameCenter.self) private var game
    @State private var editing: AppTheme?

    private var themes: [AppTheme] { ThemeLibrary.all(storedThemes) }
    private var mode: Binding<ThemeMode> {
        Binding(get: { ThemeMode(rawValue: modeRaw) ?? .fixed }, set: { modeRaw = $0.rawValue })
    }

    var body: some View {
        PageScroll(maxWidth: 820) {
            Card {
                VStack(alignment: .leading, spacing: 14) {
                    CardHeader(title: "Choix du thème")
                    SegmentedPills(options: ThemeMode.allCases.map { ($0, $0.label) }, selection: mode)
                    switch mode.wrappedValue {
                    case .fixed:
                        SecondaryText("Le même thème tout le temps. Touche un thème pour l'appliquer.")
                        ThemeGrid(themes: themes, selectedID: UUID(uuidString: fixedID)) { fixedID = $0.uuidString }
                    case .system:
                        SecondaryText("Un thème quand ton appareil est en mode clair, un autre en mode sombre.")
                        LabeledThemeRow(title: "Mode clair", themes: themes, selection: $lightID)
                        LabeledThemeRow(title: "Mode sombre", themes: themes, selection: $darkID)
                    case .schedule:
                        scheduleSection
                    }
                }
            }

            Card {
                VStack(alignment: .leading, spacing: 14) {
                    CardHeader(title: "Mes thèmes", count: "\(themes.count)", onAdd: newTheme)
                    SecondaryText("Les thèmes intégrés se dupliquent pour être modifiés ; tes thèmes se modifient directement. Les thèmes bonus se débloquent en montant de niveau (onglet Focus).")
                    VStack(spacing: 8) {
                        ForEach(themes) { item in
                            ThemeLibraryRow(theme: item, isLocked: item.isLocked(at: game.level),
                                            onEdit: { editing = item.isBuiltIn ? item.duplicated(named: "\(item.name) perso") : item },
                                            onDelete: item.isBuiltIn ? nil : { delete(item) })
                        }
                    }
                }
            }
        }
        .sheet(item: $editing) { draft in
            ThemeHost {
                ThemeEditorView(draft: draft) { saved in save(saved) }
            }
        }
    }

    // MARK: Plages horaires

    @ViewBuilder
    private var scheduleSection: some View {
        let now = ThemeScheduler.activeThemeID(at: .now, slots: storedSlots.map(\.slot), calendar: .app)
        SecondaryText("Le thème change tout seul selon l'heure et les jours. La première plage qui correspond l'emporte ; en dehors des plages, le thème par défaut s'applique.")
        HStack(spacing: 6) {
            Image(systemName: "clock").font(.system(size: 11))
            Text("En ce moment : \(ThemeLibrary.find(now ?? UUID(uuidString: fallbackID), in: themes, level: game.level).name)")
                .font(.system(size: 12, weight: .medium))
        }
        .foregroundStyle(theme.palette.progress.color)

        VStack(spacing: 10) {
            ForEach(storedSlots) { slot in
                ThemeSlotEditor(slot: slot, themes: themes) {
                    context.delete(slot)
                }
            }
            if storedSlots.isEmpty {
                EmptyHint(text: "Aucune plage pour l'instant. Exemple : « Crème » de 7:00 à 19:00 et « Nuit » de 19:00 à 7:00.")
            }
        }
        HStack {
            Button("Ajouter une plage", systemImage: "plus") { addSlot() }
                .buttonStyle(SoftButtonStyle())
            if storedSlots.isEmpty {
                Button("Exemple jour / nuit") { addDayNightExample() }
                    .buttonStyle(SoftButtonStyle())
            }
        }
        LabeledThemeRow(title: "Thème par défaut", themes: themes, selection: $fallbackID)
    }

    private func addSlot() {
        let slot = ThemeSlot(themeID: theme.id, startMinute: 9 * 60, endMinute: 18 * 60)
        context.insert(StoredThemeSlot(slot: slot, order: (storedSlots.map(\.order).max() ?? -1) + 1))
    }

    private func addDayNightExample() {
        context.insert(StoredThemeSlot(slot: ThemeSlot(themeID: AppTheme.cremeID, startMinute: 7 * 60, endMinute: 19 * 60), order: 0))
        context.insert(StoredThemeSlot(slot: ThemeSlot(themeID: AppTheme.nuitID, startMinute: 19 * 60, endMinute: 7 * 60), order: 1))
    }

    // MARK: Thèmes

    private func newTheme() {
        editing = theme.duplicated(named: "Nouveau thème")
    }

    private func save(_ edited: AppTheme) {
        if let existing = storedThemes.first(where: { $0.themeID == edited.id }) {
            existing.update(with: edited)
        } else {
            context.insert(StoredTheme(theme: edited))
        }
    }

    private func delete(_ item: AppTheme) {
        storedThemes.filter { $0.themeID == item.id }.forEach(context.delete)
        for slot in storedSlots where slot.themeID == item.id { slot.themeID = AppTheme.cremeID }
        if fixedID == item.id.uuidString { fixedID = AppTheme.cremeID.uuidString }
    }
}

// MARK: - Galerie

/// Aperçu miniature d'un thème : fond, carte, pilule et pastilles de couleur.
struct ThemeSwatch: View {
    var theme: AppTheme
    var height: CGFloat = 64

    var body: some View {
        let p = theme.palette
        let r = min(theme.cornerRadius, 18) * 0.6
        ZStack(alignment: .topLeading) {
            RoundedRectangle(cornerRadius: r + 4, style: .continuous).fill(p.background.color)
            VStack(alignment: .leading, spacing: 6) {
                Capsule().fill(p.accent.color).frame(width: 34, height: 9)
                RoundedRectangle(cornerRadius: r * 0.6, style: .continuous)
                    .fill(p.card.opacity(1).color)
                    .overlay(alignment: .leading) {
                        HStack(spacing: 4) {
                            Circle().fill(p.success.color)
                            Circle().fill(p.progress.color)
                            Circle().fill(p.highlight.color)
                        }
                        .frame(height: 8)
                        .padding(.leading, 6)
                    }
            }
            .padding(8)
        }
        .frame(height: height)
        .overlay(RoundedRectangle(cornerRadius: r + 4, style: .continuous).strokeBorder(.black.opacity(0.08)))
    }
}

private struct ThemeGrid: View {
    @Environment(\.theme) private var current
    @Environment(GameCenter.self) private var game
    var themes: [AppTheme]
    var selectedID: UUID?
    var onSelect: (UUID) -> Void

    var body: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 120), spacing: 10)], spacing: 10) {
            ForEach(themes) { item in
                let locked = item.isLocked(at: game.level)
                let selected = item.id == selectedID && !locked
                Button { onSelect(item.id) } label: {
                    VStack(alignment: .leading, spacing: 6) {
                        ThemeSwatch(theme: item)
                            .overlay { if locked { LockedVeil(level: item.requiredLevel ?? 0) } }
                        HStack(spacing: 4) {
                            Text(item.name).font(.system(size: 12, weight: selected ? .semibold : .regular))
                            if item.isDark { Image(systemName: "moon.fill").font(.system(size: 8)) }
                            if item.requiredLevel != nil && !locked { Image(systemName: "star.fill").font(.system(size: 8)) }
                        }
                        .foregroundStyle(locked ? current.palette.textSecondary.color : current.palette.textPrimary.color)
                    }
                    .padding(6)
                    .background(
                        RoundedRectangle(cornerRadius: current.innerRadius + 4, style: .continuous)
                            .strokeBorder(selected ? current.palette.accent.color : .clear, lineWidth: 2))
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .disabled(locked)
                .help(locked ? "Se débloque au niveau \(item.requiredLevel ?? 0)" : item.name)
            }
        }
    }
}

/// Voile posé sur la miniature d'un thème bonus encore verrouillé.
struct LockedVeil: View {
    var level: Int

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 12, style: .continuous).fill(.black.opacity(0.45))
            VStack(spacing: 2) {
                Image(systemName: "lock.fill").font(.system(size: 12, weight: .semibold))
                Text("Niveau \(level)").font(.system(size: 10, weight: .semibold))
            }
            .foregroundStyle(.white)
        }
    }
}

/// Ligne « Mode clair : [menu des thèmes] ».
private struct LabeledThemeRow: View {
    @Environment(\.theme) private var theme
    var title: String
    var themes: [AppTheme]
    @Binding var selection: String

    var body: some View {
        HStack(spacing: 12) {
            Text(title).font(.system(size: 14, weight: .medium))
            Spacer()
            ThemePickerMenu(themes: themes, selectedID: UUID(uuidString: selection)) { selection = $0.uuidString }
        }
        .padding(10)
        .background(RoundedRectangle(cornerRadius: theme.innerRadius, style: .continuous).fill(theme.palette.field.color))
    }
}

/// Menu de choix d'un thème, avec sa miniature.
struct ThemePickerMenu: View {
    @Environment(\.theme) private var theme
    @Environment(GameCenter.self) private var game
    var themes: [AppTheme]
    var selectedID: UUID?
    var onSelect: (UUID) -> Void

    var body: some View {
        let selected = ThemeLibrary.find(selectedID, in: themes, level: game.level)
        Menu {
            ForEach(themes) { item in
                if item.isLocked(at: game.level) {
                    Button("\(item.name) · niveau \(item.requiredLevel ?? 0)", systemImage: "lock.fill") {}
                        .disabled(true)
                } else {
                    Button(item.name) { onSelect(item.id) }
                }
            }
        } label: {
            HStack(spacing: 8) {
                ThemeSwatch(theme: selected, height: 26).frame(width: 40)
                Text(selected.name).font(.system(size: 13, weight: .medium))
                Image(systemName: "chevron.up.chevron.down").font(.system(size: 9))
            }
            .foregroundStyle(theme.palette.textPrimary.color)
        }
        .menuStyle(.button)
        .buttonStyle(.plain)
        .menuIndicator(.hidden)
        .fixedSize()
    }
}

private struct ThemeLibraryRow: View {
    @Environment(\.theme) private var current
    var theme: AppTheme
    var isLocked = false
    var onEdit: () -> Void
    var onDelete: (() -> Void)?

    var body: some View {
        HStack(spacing: 12) {
            ThemeSwatch(theme: theme, height: 40).frame(width: 64)
                .overlay { if isLocked { LockedVeil(level: theme.requiredLevel ?? 0) } }
            VStack(alignment: .leading, spacing: 2) {
                Text(theme.name).font(.system(size: 14, weight: .medium))
                SecondaryText([theme.requiredLevel.map { "Bonus niveau \($0)" } ?? (theme.isBuiltIn ? "Intégré" : "Personnel"),
                               theme.isDark ? "sombre" : "clair",
                               theme.fontDesign.label.lowercased()].joined(separator: " · "), size: 11)
            }
            Spacer()
            Button(theme.isBuiltIn ? "Dupliquer" : "Modifier", action: onEdit)
                .buttonStyle(SoftButtonStyle())
                .disabled(isLocked)
                .opacity(isLocked ? 0.4 : 1)
            if let onDelete {
                Button(role: .destructive, action: onDelete) {
                    Image(systemName: "trash").font(.system(size: 12))
                        .foregroundStyle(current.palette.danger.color)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Supprimer \(theme.name)")
            }
        }
        .padding(8)
        .background(RoundedRectangle(cornerRadius: current.innerRadius, style: .continuous).fill(current.palette.field.opacity(0.6).color))
    }
}

// MARK: - Éditeur de plage

private struct ThemeSlotEditor: View {
    @Environment(\.theme) private var theme
    @Bindable var slot: StoredThemeSlot
    var themes: [AppTheme]
    var onDelete: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                Toggle("", isOn: $slot.isEnabled).labelsHidden().toggleStyle(.switch).controlSize(.small)
                ThemePickerMenu(themes: themes, selectedID: slot.themeID) { slot.themeID = $0 }
                Spacer()
                Button(role: .destructive, action: onDelete) {
                    Image(systemName: "trash").font(.system(size: 12)).foregroundStyle(theme.palette.danger.color)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Supprimer la plage")
            }
            HStack(spacing: 8) {
                SecondaryText("De")
                DatePicker("", selection: minuteBinding(\.startMinute), displayedComponents: .hourAndMinute)
                    .labelsHidden()
                SecondaryText("à")
                DatePicker("", selection: minuteBinding(\.endMinute), displayedComponents: .hourAndMinute)
                    .labelsHidden()
                if slot.endMinute < slot.startMinute {
                    SecondaryText("(le lendemain)", size: 11)
                }
                Spacer(minLength: 0)
            }
            HStack(spacing: 5) {
                ForEach(WeekdayMask.mondayFirst, id: \.weekday) { day in
                    let on = slot.weekdaysMask == 0 || WeekdayMask.contains(slot.weekdaysMask, weekday: day.weekday)
                    Button {
                        let base = slot.weekdaysMask == 0 ? WeekdayMask.everyDay : slot.weekdaysMask
                        let next = WeekdayMask.toggled(base, weekday: day.weekday)
                        slot.weekdaysMask = next == WeekdayMask.everyDay ? 0 : next
                    } label: {
                        Text(day.letter)
                            .font(.system(size: 11, weight: .semibold))
                            .frame(width: 26, height: 26)
                            .foregroundStyle(on ? theme.palette.onAccent.color : theme.palette.textSecondary.color)
                            .background(Circle().fill(on ? theme.palette.accent.color : theme.palette.field.color))
                    }
                    .buttonStyle(.plain)
                }
                Spacer(minLength: 0)
                SecondaryText(slot.weekdaysMask == 0 ? "Tous les jours" : "", size: 11)
            }
        }
        .padding(12)
        .background(RoundedRectangle(cornerRadius: theme.innerRadius, style: .continuous).fill(theme.palette.field.opacity(0.6).color))
        .opacity(slot.isEnabled ? 1 : 0.55)
    }

    private func minuteBinding(_ keyPath: ReferenceWritableKeyPath<StoredThemeSlot, Int>) -> Binding<Date> {
        Binding(
            get: { Date.now.startOfDay.at(minute: slot[keyPath: keyPath]) },
            set: { slot[keyPath: keyPath] = $0.minuteOfDay })
    }
}
