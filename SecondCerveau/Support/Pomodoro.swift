import Foundation

// Minuteur Pomodoro : machine à états pure (testée dans PomodoroTests).
// Le minuteur repose sur une date de fin, donc il continue quand l'app est fermée.

enum PomodoroPhase: String, Codable, CaseIterable, Identifiable {
    case focus, shortBreak, longBreak
    var id: String { rawValue }

    var label: String {
        switch self {
        case .focus: "Focus"
        case .shortBreak: "Pause courte"
        case .longBreak: "Pause longue"
        }
    }

    var isBreak: Bool { self != .focus }
}

struct PomodoroSettings: Codable, Equatable {
    var focusMinutes = 25
    var shortBreakMinutes = 5
    var longBreakMinutes = 15
    var sessionsBeforeLongBreak = 4

    func minutes(for phase: PomodoroPhase) -> Int {
        switch phase {
        case .focus: focusMinutes
        case .shortBreak: shortBreakMinutes
        case .longBreak: longBreakMinutes
        }
    }

    func duration(for phase: PomodoroPhase) -> TimeInterval { TimeInterval(minutes(for: phase) * 60) }
}

/// Phase terminée, à enregistrer (une session Focus rapporte de l'XP).
struct PomodoroCompletion: Equatable {
    var phase: PomodoroPhase
    var start: Date
    var end: Date
    var minutes: Int
    var label: String
}

struct PomodoroState: Codable, Equatable {
    var phase: PomodoroPhase = .focus
    /// Date de fin quand le minuteur tourne.
    var endDate: Date?
    /// Temps restant quand le minuteur est en pause.
    var pausedRemaining: TimeInterval?
    var phaseStartedAt: Date?
    /// Sessions Focus terminées dans le cycle en cours (pause longue au bout de N).
    var completedFocusInCycle = 0
    var label = ""

    var isRunning: Bool { endDate != nil }
    var isPaused: Bool { pausedRemaining != nil }
    var isIdle: Bool { !isRunning && !isPaused }

    func remaining(at now: Date, settings: PomodoroSettings) -> TimeInterval {
        if let endDate { return max(0, endDate.timeIntervalSince(now)) }
        if let pausedRemaining { return pausedRemaining }
        return settings.duration(for: phase)
    }

    func progress(at now: Date, settings: PomodoroSettings) -> Double {
        let total = settings.duration(for: phase)
        return total == 0 ? 0 : 1 - remaining(at: now, settings: settings) / total
    }

    mutating func start(at now: Date, settings: PomodoroSettings) {
        guard !isRunning else { return }
        endDate = now.addingTimeInterval(remaining(at: now, settings: settings))
        pausedRemaining = nil
        if phaseStartedAt == nil { phaseStartedAt = now }
    }

    mutating func pause(at now: Date) {
        guard let endDate else { return }
        pausedRemaining = max(0, endDate.timeIntervalSince(now))
        self.endDate = nil
    }

    /// Remet la phase en cours à zéro.
    mutating func reset() {
        endDate = nil
        pausedRemaining = nil
        phaseStartedAt = nil
    }

    /// Passe à la phase suivante sans compter la phase en cours.
    mutating func skip(settings: PomodoroSettings) {
        advance(countingFocus: false, settings: settings)
    }

    /// Si la phase en cours est arrivée à son terme, la termine et passe à la suivante.
    mutating func completeIfNeeded(at now: Date, settings: PomodoroSettings) -> PomodoroCompletion? {
        guard let endDate, now >= endDate else { return nil }
        let completion = PomodoroCompletion(
            phase: phase,
            start: phaseStartedAt ?? endDate.addingTimeInterval(-settings.duration(for: phase)),
            end: endDate,
            minutes: settings.minutes(for: phase),
            label: label)
        advance(countingFocus: true, settings: settings)
        return completion
    }

    private mutating func advance(countingFocus: Bool, settings: PomodoroSettings) {
        switch phase {
        case .focus:
            if countingFocus { completedFocusInCycle += 1 }
            phase = completedFocusInCycle >= settings.sessionsBeforeLongBreak ? .longBreak : .shortBreak
        case .longBreak:
            completedFocusInCycle = 0
            phase = .focus
        case .shortBreak:
            phase = .focus
        }
        reset()
    }
}
