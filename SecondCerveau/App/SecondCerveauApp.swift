import SwiftData
import SwiftUI

@main
struct SecondCerveauApp: App {
    private let container: ModelContainer
    @State private var game: GameCenter
    @State private var pomodoro: PomodoroController

    init() {
        let args = ProcessInfo.processInfo.arguments
        let inMemory = args.contains("-inMemory")
        container = AppSchema.makeContainer(inMemory: inMemory)
        // En mémoire (démo, essais), le niveau et le minuteur ne touchent pas aux vrais réglages.
        _game = State(initialValue: GameCenter(persist: !inMemory))
        _pomodoro = State(initialValue: PomodoroController(persist: !inMemory))
        if args.contains("-demo") {
            DemoData.seedIfEmpty(container.mainContext)
        }
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(game)
                .environment(pomodoro)
                #if os(macOS)
                .frame(minWidth: 420, minHeight: 560)
                #endif
        }
        .modelContainer(container)
        #if os(macOS)
        .windowStyle(.hiddenTitleBar)
        .defaultSize(width: 1280, height: 860)
        #endif

        #if os(macOS)
        Settings {
            ThemeHost { SettingsView(isSheet: false) }
                .frame(width: 760, height: 680)
                .environment(game)
                .environment(pomodoro)
                .modelContainer(container)
        }
        #endif
    }
}
