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
