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
    @Environment(GameCenter.self) private var game
    @Environment(PomodoroController.self) private var pomodoro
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
        .background(GamificationMonitor())
        .overlay(alignment: .bottom) {
            XPToastView().padding(.bottom, 20)
        }
        .overlay { LevelUpOverlay() }
        .animation(.snappy, value: game.toast?.id)
        .animation(.snappy, value: game.levelUp?.id)
        .sheet(isPresented: $showSettings) {
            ThemeHost { SettingsView(isSheet: true) }
        }
        .onAppear(perform: applyLaunchArguments)
    }

    /// Arguments de test : `-tab work` ouvre un onglet, `-settings` ouvre la personnalisation,
    /// `-pomodoro` démarre une session de Focus, `-levelup` montre la célébration de niveau.
    private func applyLaunchArguments() {
        let args = ProcessInfo.processInfo.arguments
        if let i = args.firstIndex(of: "-tab"), i + 1 < args.count, let tab = AppTab(rawValue: args[i + 1]) {
            tabRaw = tab.rawValue
        }
        if args.contains("-settings") { showSettings = true }
        if args.contains("-pomodoro") && pomodoro.state.isIdle { pomodoro.start() }
        if args.contains("-levelup") {
            Task {
                try? await Task.sleep(for: .seconds(1))
                withAnimation(.snappy) { game.previewLevelUp() }
            }
        }
    }

    @ViewBuilder
    private func page(for tab: AppTab) -> some View {
        switch tab {
        case .today: TodayView()
        case .focus: FocusView()
        case .work: WorkView()
        case .calendar: CalendarView()
        case .groceries: GroceriesView()
        case .selfCare: SelfCareView()
        case .fitness: FitnessView()
        case .rules: RulesView()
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
                    HStack(spacing: 8) {
                        BrainBadge { selection = .focus }
                        MiniTimer { selection = .focus }
                        Spacer()
                        ThemeQuickMenu(onCustomize: onOpenSettings)
                    }
                    PillTabBar(selection: $selection, scrolls: true)
                }
                .padding(.horizontal, 14)
            } else {
                HStack(spacing: 12) {
                    HStack(spacing: 8) {
                        BrainBadge { selection = .focus }
                        MiniTimer { selection = .focus }
                    }
                    Spacer(minLength: 0)
                    ViewThatFits(in: .horizontal) {
                        PillTabBar(selection: $selection, scrolls: false)
                        PillTabBar(selection: $selection, scrolls: true)
                    }
                    Spacer(minLength: 0)
                    HStack(spacing: 8) {
                        ThemeQuickMenu(onCustomize: onOpenSettings)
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

/// Changement rapide de thème depuis la barre du haut.
private struct ThemeQuickMenu: View {
    @Environment(\.theme) private var theme
    @Query(sort: \StoredTheme.updatedAt) private var storedThemes: [StoredTheme]
    @AppStorage(ThemePrefs.mode) private var modeRaw = ThemeMode.fixed.rawValue
    @AppStorage(ThemePrefs.fixed) private var fixedID = AppTheme.cremeID.uuidString
    @Environment(GameCenter.self) private var game
    var onCustomize: () -> Void

    var body: some View {
        Menu {
            Section("Thème") {
                ForEach(ThemeLibrary.all(storedThemes)) { item in
                    if item.isLocked(at: game.level) {
                        Button("\(item.name) · niveau \(item.requiredLevel ?? 0)", systemImage: "lock.fill") {}
                            .disabled(true)
                    } else {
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
