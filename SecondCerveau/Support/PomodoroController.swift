import Foundation
import Observation
import UserNotifications

/// Pilote le minuteur Pomodoro : actions, sauvegarde entre deux lancements et notification de fin.
/// L'enregistrement des sessions terminées est fait par `GamificationMonitor` (qui a accès à la base).
@Observable
final class PomodoroController {
    var state: PomodoroState { didSet { save() } }
    var settings: PomodoroSettings { didSet { save() } }

    @ObservationIgnored private let defaults: UserDefaults?
    @ObservationIgnored private let notificationID = "pomodoro.end"

    private enum Keys {
        static let state = "pomodoro.state"
        static let settings = "pomodoro.settings"
    }

    /// `persist: false` (données de démo en mémoire) : rien n'est écrit dans les réglages.
    init(persist: Bool = true) {
        let defaults: UserDefaults? = persist ? .standard : nil
        self.defaults = defaults
        state = defaults?.data(forKey: Keys.state).flatMap { try? JSONDecoder().decode(PomodoroState.self, from: $0) } ?? PomodoroState()
        settings = defaults?.data(forKey: Keys.settings).flatMap { try? JSONDecoder().decode(PomodoroSettings.self, from: $0) } ?? PomodoroSettings()
    }

    // MARK: Actions

    func start() {
        state.start(at: .now, settings: settings)
        scheduleNotification()
    }

    func pause() {
        state.pause(at: .now)
        cancelNotification()
    }

    func reset() {
        state.reset()
        cancelNotification()
    }

    func skip() {
        state.skip(settings: settings)
        cancelNotification()
    }

    /// Change de phase à la main (seulement quand le minuteur est à l'arrêt).
    func select(_ phase: PomodoroPhase) {
        guard state.isIdle else { return }
        state.phase = phase
    }

    func completeIfNeeded(at now: Date = .now) -> PomodoroCompletion? {
        state.completeIfNeeded(at: now, settings: settings)
    }

    // MARK: Sauvegarde

    private func save() {
        guard let defaults else { return }
        defaults.set(try? JSONEncoder().encode(state), forKey: Keys.state)
        defaults.set(try? JSONEncoder().encode(settings), forKey: Keys.settings)
    }

    // MARK: Notification de fin

    private func scheduleNotification() {
        guard let end = state.endDate else { return }
        let interval = end.timeIntervalSinceNow
        guard interval > 1 else { return }
        let phase = state.phase
        let next = phase == .focus
            ? (state.completedFocusInCycle + 1 >= settings.sessionsBeforeLongBreak ? PomodoroPhase.longBreak : .shortBreak)
            : .focus
        let content = UNMutableNotificationContent()
        content.title = phase == .focus ? "Session de Focus terminée" : "\(phase.label) terminée"
        content.body = phase == .focus
            ? "+\(settings.focusMinutes) XP pour ton cerveau. Place à : \(next.label.lowercased()) (\(settings.minutes(for: next)) min)."
            : "On s'y remet ? Prochaine session : \(settings.focusMinutes) min de Focus."
        content.sound = .default
        let request = UNNotificationRequest(identifier: notificationID, content: content,
                                            trigger: UNTimeIntervalNotificationTrigger(timeInterval: interval, repeats: false))
        let center = UNUserNotificationCenter.current()
        center.requestAuthorization(options: [.alert, .sound]) { granted, _ in
            guard granted else { return }
            center.add(request)
        }
    }

    private func cancelNotification() {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [notificationID])
    }
}
