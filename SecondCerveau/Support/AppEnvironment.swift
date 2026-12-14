import SwiftUI

/// Permet à un écran d'ouvrir un autre onglet (« Ouvrir → » sur Aujourd'hui).
struct OpenTabAction {
    var handler: (AppTab) -> Void = { _ in }
    func callAsFunction(_ tab: AppTab) { handler(tab) }
}

private struct OpenTabKey: EnvironmentKey { static let defaultValue = OpenTabAction() }

extension EnvironmentValues {
    var openTab: OpenTabAction {
        get { self[OpenTabKey.self] }
        set { self[OpenTabKey.self] = newValue }
    }
}

/// Lecture des arguments de lancement de test (`-tab focus`, `-section list`…).
enum LaunchArgs {
    static func value(after flag: String) -> String? {
        let args = ProcessInfo.processInfo.arguments
        guard let i = args.firstIndex(of: flag), i + 1 < args.count else { return nil }
        return args[i + 1]
    }
}
