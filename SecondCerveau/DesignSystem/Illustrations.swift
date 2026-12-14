import SwiftUI

/// Un segment de progression représenté par un galet.
struct PebbleSegment: Identifiable {
    var id: String { name }
    var name: String
    var color: Color
    var progress: Double
}

/// Signature visuelle de l'écran Aujourd'hui : des galets empilés,
/// chacun rempli de sa couleur selon la progression de sa catégorie.
struct PebbleStack: View {
    @Environment(\.theme) private var theme
    /// Du bas (le plus gros) vers le haut.
    var segments: [PebbleSegment]
    var width: CGFloat = 120

    var body: some View {
        let count = max(segments.count, 1)
        VStack(spacing: -width * 0.07) {
            ForEach(Array(segments.enumerated().reversed()), id: \.element.id) { index, segment in
                let scale = 1 - CGFloat(index) / CGFloat(count) * 0.42
                Pebble(color: segment.color, progress: segment.progress)
                    .frame(width: width * scale, height: width * scale * 0.42)
                    .zIndex(Double(count - index))
            }
        }
        .frame(width: width)
        .padding(.bottom, 6)
        .background(alignment: .bottom) {
            Ellipse()
                .fill(.black.opacity(theme.isDark ? 0.35 : 0.08))
                .frame(width: width * 0.9, height: width * 0.1)
                .blur(radius: 6)
                .offset(y: 4)
        }
        .accessibilityHidden(true)
    }
}

private struct Pebble: View {
    @Environment(\.theme) private var theme
    var color: Color
    var progress: Double

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            ZStack(alignment: .leading) {
                // Partie non faite : teinte pâle, sur un fond opaque pour masquer le galet du dessous.
                Ellipse().fill(theme.palette.card.opacity(1).color)
                Ellipse().fill(color.opacity(0.28))
                // Partie faite : couleur pleine, de gauche à droite.
                Ellipse().fill(color)
                    .mask(alignment: .leading) {
                        Rectangle().frame(width: w * min(max(progress, 0), 1))
                    }
                // Volume : reflet en haut à gauche, ombre en bas.
                Ellipse().fill(
                    RadialGradient(colors: [.white.opacity(0.55), .clear],
                                   center: UnitPoint(x: 0.3, y: 0.2),
                                   startRadius: 0, endRadius: w * 0.45))
                Ellipse().fill(
                    LinearGradient(colors: [.clear, .black.opacity(0.12)],
                                   startPoint: .top, endPoint: .bottom))
            }
            .shadow(color: .black.opacity(0.08), radius: 3, y: 2)
        }
        .animation(.snappy, value: progress)
    }
}

// MARK: - Bande semaine

/// Les 7 cartes jour de la vidéo : nom du jour, numéro dans un anneau de progression,
/// libellé optionnel dessous ; le jour sélectionné est une carte pleine.
struct WeekStrip: View {
    @Environment(\.theme) private var theme
    @Environment(\.isCompactLayout) private var compact
    @Binding var selectedDay: Date
    /// Progression (0…1) de chaque jour, ou `nil` si rien n'est prévu.
    var progress: (Date) -> Double?
    var caption: ((Date) -> String?)? = nil

    var body: some View {
        HStack(spacing: compact ? 5 : 10) {
            ForEach(selectedDay.weekDays, id: \.self) { day in
                dayCard(day)
            }
        }
    }

    private func dayCard(_ day: Date) -> some View {
        let selected = day.isSameDay(as: selectedDay)
        let p = theme.palette
        let fg = selected ? p.onAccent.color : p.textPrimary.color
        return Button {
            withAnimation(.snappy(duration: 0.25)) { selectedDay = day }
        } label: {
            VStack(spacing: 6) {
                Text(day.weekdayShort)
                    .font(.system(size: 11, weight: selected ? .semibold : .regular))
                    .foregroundStyle(selected ? p.onAccent.color : p.textSecondary.color)
                ProgressRing(progress: progress(day) ?? 0,
                             size: compact ? 26 : 30,
                             lineWidth: 1.8,
                             tint: fg,
                             track: (selected ? p.onAccent : p.textSecondary).opacity(0.3).color) {
                    Text("\(day.dayNumber)")
                        .font(.system(size: compact ? 10 : 11, weight: .semibold))
                        .foregroundStyle(fg)
                }
                if let text = caption?(day), !compact {
                    Text(text)
                        .font(.system(size: 9))
                        .foregroundStyle(selected ? p.onAccent.opacity(0.75).color : p.textSecondary.color)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }
            }
            .padding(.vertical, compact ? 8 : 12)
            .frame(maxWidth: .infinity)
            .background {
                if selected {
                    RoundedRectangle(cornerRadius: theme.innerRadius + 4, style: .continuous)
                        .fill(p.accent.color)
                } else {
                    CardBackground()
                        .clipShape(RoundedRectangle(cornerRadius: theme.innerRadius + 4, style: .continuous))
                }
            }
            .overlay(alignment: .top) {
                if day.isToday && !selected {
                    Circle().fill(p.progress.color).frame(width: 4, height: 4).offset(y: 3)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
