import SwiftUI

/// Champ entier (répétitions, pas, minutes).
struct IntField: View {
    var placeholder = "0"
    @Binding var value: Int
    var width: CGFloat = 56

    var body: some View {
        TextField(placeholder, value: $value, format: .number.locale(AppLocale.current))
            .textFieldStyle(ThemedFieldStyle())
            .multilineTextAlignment(.trailing)
            .monospacedDigit()
            .frame(width: width)
            #if os(iOS)
            .keyboardType(.numberPad)
            #endif
    }
}

/// Durée en minutes et secondes, stockée en secondes.
struct DurationField: View {
    @Binding var seconds: Int

    var body: some View {
        HStack(spacing: 4) {
            IntField(value: Binding(get: { seconds / 60 }, set: { seconds = max(0, $0) * 60 + seconds % 60 }), width: 50)
            SecondaryText("min", size: 11)
            IntField(value: Binding(get: { seconds % 60 }, set: { seconds = (seconds / 60) * 60 + min(max(0, $0), 59) }), width: 46)
            SecondaryText("s", size: 11)
        }
    }
}

/// Pastilles de couleur à choisir.
struct ColorDotsPicker: View {
    @Environment(\.theme) private var theme
    @Binding var color: EventColor

    var body: some View {
        HStack(spacing: 8) {
            ForEach(EventColor.allCases) { option in
                Button { color = option } label: {
                    Circle().fill(option.color(in: theme.palette).color)
                        .frame(width: 22, height: 22)
                        .overlay(Circle().strokeBorder(theme.palette.textPrimary.color, lineWidth: color == option ? 2 : 0))
                }
                .buttonStyle(.plain)
            }
        }
    }
}

/// Puce d'état d'une séance : prévue, en cours, faite, non effectuée.
struct WorkoutStateChip: View {
    @Environment(\.theme) private var theme
    var state: WorkoutState
    var compact = false

    var body: some View {
        let color = tint
        HStack(spacing: 4) {
            Image(systemName: icon).font(.system(size: 9, weight: .bold))
            if !compact { Text(state.label).font(.system(size: 11, weight: .semibold)) }
        }
        .foregroundStyle(color)
        .padding(.horizontal, compact ? 6 : 8)
        .padding(.vertical, 4)
        .background(Capsule().fill(color.opacity(0.14)))
        .fixedSize()
        .accessibilityLabel(state.label)
    }

    private var icon: String {
        switch state {
        case .planned: "clock"
        case .inProgress: "timer"
        case .done: "checkmark"
        case .missed: "xmark"
        }
    }

    private var tint: Color {
        let p = theme.palette
        switch state {
        case .planned: return p.info.color
        case .inProgress: return p.warning.color
        case .done: return p.success.color
        case .missed: return p.danger.color
        }
    }
}

/// Choix du temps de repos entre les séries.
struct RestPicker: View {
    @Binding var seconds: Int
    static let options = [0, 30, 45, 60, 90, 120, 180, 240]

    var body: some View {
        Menu {
            ForEach(Self.options, id: \.self) { value in
                Button(value == 0 ? "Sans repos" : FitnessTracker.duration(Double(value))) { seconds = value }
            }
        } label: {
            Label(seconds == 0 ? "Sans repos" : "Repos \(FitnessTracker.duration(Double(seconds)))", systemImage: "hourglass")
                .font(.system(size: 12))
        }
        .menuStyle(.button)
        .buttonStyle(SoftButtonStyle())
        .fixedSize()
    }
}

/// Choix du type d'exercice.
struct ExerciseModePicker: View {
    @Binding var mode: ExerciseMode

    var body: some View {
        Menu {
            ForEach(ExerciseMode.allCases) { option in
                Button(option.label) { mode = option }
            }
        } label: {
            Text(mode.label).font(.system(size: 12))
        }
        .menuStyle(.button)
        .buttonStyle(SoftButtonStyle())
        .fixedSize()
    }
}
