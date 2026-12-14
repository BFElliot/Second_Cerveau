import SwiftData
import SwiftUI

@main
struct SecondCerveauApp: App {
    private let container: ModelContainer

    init() {
        let args = ProcessInfo.processInfo.arguments
        container = AppSchema.makeContainer(inMemory: args.contains("-inMemory"))
        if args.contains("-demo") {
            DemoData.seedIfEmpty(container.mainContext)
        }
    }

    var body: some Scene {
        WindowGroup {
            RootView()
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
                .modelContainer(container)
        }
        #endif
    }
}
