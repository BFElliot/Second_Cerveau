import SwiftData
import SwiftUI

struct RootView: View {
    var body: some View {
        ThemeHost {
            RootContent()
        }
    }
}

private struct RootContent: View {
    @Environment(\.theme) private var theme
    @SceneStorage("selectedTab") private var tabRaw = AppTab.today.rawValue
    @State private var compact = false
    @State private var showSettings = false

    private var tab: Binding<AppTab> {
        Binding(get: { AppTab(rawValue: tabRaw) ?? .today }, set: { tabRaw = $0.rawValue })
    }

    var body: some View {
        VStack(spacing: 0) {
            TopBar(selection: tab, onOpenSettings: { showSettings = true })
            page(for: tab.wrappedValue)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .id(tab.wrappedValue)
                .transition(.opacity)
        }
        .animation(.easeOut(duration: 0.18), value: tab.wrappedValue)
        .background(AppBackground())
        .foregroundStyle(theme.palette.textPrimary.color)
        .environment(\.isCompactLayout, compact)
        .environment(\.openTab, OpenTabAction { tabRaw = $0.rawValue })
        .onGeometryChange(for: Bool.self) { $0.size.width < 720 } action: { compact = $0 }
        .sheet(isPresented: $showSettings) {
            ThemeHost { SettingsView(isSheet: true) }
        }
        .onAppear(perform: applyLaunchArguments)
    }

    /// Arguments de test : `-tab work` ouvre un onglet, `-settings` ouvre la personnalisation.
    private func applyLaunchArguments() {
        let args = ProcessInfo.processInfo.arguments
        if let i = args.firstIndex(of: "-tab"), i + 1 < args.count, let tab = AppTab(rawValue: args[i + 1]) {
            tabRaw = tab.rawValue
        }
        if args.contains("-settings") { showSettings = true }
    }

    @ViewBuilder
    private func page(for tab: AppTab) -> some View {
        switch tab {
        case .today: TodayView()
        case .work: WorkView()
        case .calendar: CalendarView()
        default: ComingSoonView(tab: tab)
        }
    }
}

// MARK: - Barre du haut

private struct TopBar: View {
    @Environment(\.theme) private var theme
    @Environment(\.isCompactLayout) private var compact
    @Binding var selection: AppTab
    var onOpenSettings: () -> Void

    var body: some View {
        Group {
            if compact {
                VStack(spacing: 10) {
                    HStack {
                        AvatarButton(action: onOpenSettings)
                        Spacer()
                        ThemeQuickMenu(onCustomize: onOpenSettings)
                        SyncBadge()
                    }
                    PillTabBar(selection: $selection, scrolls: true)
                }
                .padding(.horizontal, 14)
            } else {
                HStack(spacing: 12) {
                    AvatarButton(action: onOpenSettings)
                    Spacer(minLength: 0)
                    ViewThatFits(in: .horizontal) {
                        PillTabBar(selection: $selection, scrolls: false)
                        PillTabBar(selection: $selection, scrolls: true)
                    }
                    Spacer(minLength: 0)
                    HStack(spacing: 8) {
                        ThemeQuickMenu(onCustomize: onOpenSettings)
                        SyncBadge()
                    }
                }
                .padding(.horizontal, 24)
            }
        }
        #if os(macOS)
        .padding(.top, 34) // place pour les boutons de fenêtre
        #else
        .padding(.top, 6)
        #endif
        .padding(.bottom, 12)
    }
}

/// La barre d'onglets en pilules : l'onglet actif est une pilule pleine.
struct PillTabBar: View {
    @Environment(\.theme) private var theme
    @Binding var selection: AppTab
    var scrolls: Bool
    @Namespace private var ns

    var body: some View {
        if scrolls {
            // Le fond en pilule reste fixe, seuls les onglets défilent à l'intérieur.
            ScrollViewReader { proxy in
                ScrollView(.horizontal) {
                    pills
                }
                .scrollIndicators(.hidden)
                .onChange(of: selection, initial: true) { _, tab in
                    withAnimation { proxy.scrollTo(tab, anchor: .center) }
                }
            }
            .modifier(PillChrome())
        } else {
            pills.modifier(PillChrome())
        }
    }

    private var pills: some View {
        HStack(spacing: 2) {
            ForEach(AppTab.allCases) { tab in
                let selected = tab == selection
                Button {
                    withAnimation(.snappy(duration: 0.28)) { selection = tab }
                } label: {
                    Text(tab.title)
                        .font(.system(size: 13, weight: selected ? .semibold : .regular))
                        .foregroundStyle(selected ? theme.palette.onAccent.color : theme.palette.textSecondary.color)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background {
                            if selected {
                                Capsule().fill(theme.palette.accent.color)
                                    .matchedGeometryEffect(id: "tab", in: ns)
                            }
                        }
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .id(tab)
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }
    }
}

/// Fond en pilule de la barre d'onglets.
private struct PillChrome: ViewModifier {
    @Environment(\.theme) private var theme

    func body(content: Content) -> some View {
        content
            .padding(4)
            .background(Capsule().fill(theme.palette.card.color))
            .clipShape(Capsule())
            .overlay(Capsule().strokeBorder(theme.palette.cardBorder.color))
            .shadow(color: .black.opacity(theme.isDark ? 0.2 : 0.04), radius: 8, y: 3)
    }
}

/// Avatar rond (mini galets) qui ouvre les réglages.
private struct AvatarButton: View {
    @Environment(\.theme) private var theme
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            PebbleStack(segments: [
                PebbleSegment(name: "a", color: theme.palette.success.color, progress: 1),
                PebbleSegment(name: "b", color: theme.palette.highlight.color, progress: 1),
                PebbleSegment(name: "c", color: theme.palette.progress.color, progress: 1),
            ], width: 18)
            .frame(width: 36, height: 36)
            .background(Circle().fill(theme.palette.card.color))
            .overlay(Circle().strokeBorder(theme.palette.cardBorder.color))
        }
        .buttonStyle(.plain)
        .help("Réglages et personnalisation")
        .accessibilityLabel("Réglages")
    }
}

/// Changement rapide de thème depuis la barre du haut.
private struct ThemeQuickMenu: View {
    @Environment(\.theme) private var theme
    @Query(sort: \StoredTheme.updatedAt) private var storedThemes: [StoredTheme]
    @AppStorage(ThemePrefs.mode) private var modeRaw = ThemeMode.fixed.rawValue
    @AppStorage(ThemePrefs.fixed) private var fixedID = AppTheme.cremeID.uuidString
    var onCustomize: () -> Void

    var body: some View {
        Menu {
            Section("Thème") {
                ForEach(ThemeLibrary.all(storedThemes)) { item in
                    Button {
                        fixedID = item.id.uuidString
                        modeRaw = ThemeMode.fixed.rawValue
                    } label: {
                        if modeRaw == ThemeMode.fixed.rawValue && item.id == theme.id {
                            Label(item.name, systemImage: "checkmark")
                        } else {
                            Text(item.name)
                        }
                    }
                }
            }
            Section {
                Button { modeRaw = ThemeMode.system.rawValue } label: {
                    Label("Suivre le système", systemImage: modeRaw == ThemeMode.system.rawValue ? "checkmark" : "circle.lefthalf.filled")
                }
                Button { modeRaw = ThemeMode.schedule.rawValue } label: {
                    Label("Selon mes plages", systemImage: modeRaw == ThemeMode.schedule.rawValue ? "checkmark" : "clock")
                }
            }
            Button("Personnaliser…", systemImage: "paintpalette", action: onCustomize)
        } label: {
            HStack(spacing: 5) {
                Image(systemName: modeRaw == ThemeMode.schedule.rawValue ? "clock" : (theme.isDark ? "moon" : "sun.max"))
                    .font(.system(size: 11, weight: .semibold))
                Text(theme.name).font(.system(size: 12, weight: .medium))
            }
            .foregroundStyle(theme.palette.textPrimary.color)
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(Capsule().fill(theme.palette.card.color))
            .overlay(Capsule().strokeBorder(theme.palette.cardBorder.color))
        }
        .menuStyle(.button)
        .buttonStyle(.plain)
        .menuIndicator(.hidden)
        .fixedSize()
    }
}

/// État de la synchro : iCloud quand elle est activée, sinon données locales.
private struct SyncBadge: View {
    @Environment(\.theme) private var theme

    var body: some View {
        let cloud = AppSchema.isCloudSyncEnabled
        HStack(spacing: 4) {
            Image(systemName: cloud ? "icloud" : "internaldrive")
                .font(.system(size: 10, weight: .semibold))
            Text(cloud ? "Synchro" : "Local").font(.system(size: 11))
        }
        .foregroundStyle(theme.palette.textSecondary.color)
        .help(cloud ? "Synchronisé avec iCloud" : "Données sur cet appareil uniquement : la synchro iCloud n'est pas encore activée")
    }
}

// MARK: - Onglets à venir

struct ComingSoonView: View {
    @Environment(\.theme) private var theme
    var tab: AppTab

    var body: some View {
        PageScroll(maxWidth: 640) {
            Card(padding: 28) {
                VStack(alignment: .leading, spacing: 14) {
                    Image(systemName: tab.icon)
                        .font(.system(size: 28, weight: .medium))
                        .foregroundStyle(theme.palette.progress.color)
                    Text(tab.title)
                        .font(.system(size: 28, weight: .bold))
                    SecondaryText("Cet onglet arrive bientôt. Il contiendra :", size: 13)
                    VStack(alignment: .leading, spacing: 8) {
                        ForEach(tab.plannedFeatures, id: \.self) { feature in
                            HStack(alignment: .firstTextBaseline, spacing: 8) {
                                Circle().fill(theme.palette.success.color).frame(width: 6, height: 6)
                                Text(feature).font(.system(size: 14))
                            }
                        }
                    }
                }
            }
            .padding(.top, 30)
        }
    }
}
