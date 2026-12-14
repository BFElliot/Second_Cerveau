import SwiftUI

/// L'avatar : un cerveau dessiné en code, qui évolue avec le niveau (stade)
/// et change d'expression selon la vitalité (humeur).
struct BrainAvatar: View {
    var stage: AvatarStage
    var mood: Mood
    var size: CGFloat = 160
    /// Léger flottement, réservé aux grands avatars.
    var animated = true
    @State private var floating = false

    var body: some View {
        Canvas { ctx, canvasSize in
            let side = min(canvasSize.width, canvasSize.height)
            ctx.translateBy(x: (canvasSize.width - side) / 2, y: (canvasSize.height - side) / 2)
            ctx.scaleBy(x: side / 100, y: side / 100)
            BrainDrawing(stage: stage, mood: mood).draw(in: &ctx)
        }
        .frame(width: size, height: size)
        .saturation(mood == .exhausted ? 0.45 : (mood == .tired ? 0.8 : 1))
        .offset(y: animated ? (floating ? -size * 0.02 : size * 0.02) : 0)
        .onAppear {
            guard animated else { return }
            withAnimation(.easeInOut(duration: 2.2).repeatForever(autoreverses: true)) { floating = true }
        }
        .accessibilityElement()
        .accessibilityLabel("Avatar cerveau, stade \(stage.label), \(mood.label.lowercased())")
    }
}

/// Le dessin, dans un carré de 100 × 100.
private struct BrainDrawing {
    var stage: AvatarStage
    var mood: Mood

    private struct Colors {
        var top: Color, bottom: Color, line: Color, face: Color
    }

    private var colors: Colors {
        func c(_ hex: UInt32) -> Color { RGBA(hex: hex).color }
        switch stage {
        case .seed: return Colors(top: c(0xFAD0D8), bottom: c(0xF2A9B7), line: c(0xD27D91), face: c(0x4A2E38))
        case .awake: return Colors(top: c(0xF8B8C6), bottom: c(0xEE8FA6), line: c(0xC4607A), face: c(0x45283A))
        case .bright: return Colors(top: c(0xFFC0C8), bottom: c(0xF4849C), line: c(0xC2526E), face: c(0x45283A))
        case .sage: return Colors(top: c(0xEDC0F2), bottom: c(0xC98FDB), line: c(0x9258AD), face: c(0x3A2448))
        case .cosmic: return Colors(top: c(0xB79CFF), bottom: c(0x5F8BEA), line: c(0x3C3A9C), face: c(0x16133A))
        }
    }

    /// Les lobes du cerveau (cercles qui se recouvrent).
    private let lobes: [(CGFloat, CGFloat, CGFloat)] = [
        (31, 42, 17), (50, 35, 19), (69, 42, 17), (25, 58, 15),
        (75, 58, 15), (39, 64, 17), (61, 64, 17), (50, 52, 22),
    ]

    private var scale: CGFloat {
        switch stage {
        case .seed: 0.8
        case .awake: 0.9
        default: 1
        }
    }

    func draw(in ctx: inout GraphicsContext) {
        let col = colors
        drawBackdrop(&ctx)

        var brain = ctx
        brain.translateBy(x: 50, y: 52)
        brain.scaleBy(x: scale, y: scale)
        brain.translateBy(x: -50, y: -52)

        // Contour (lobes un peu plus grands), puis remplissage dégradé.
        brain.fill(lobesPath(extra: 2.4), with: .color(col.line))
        brain.fill(lobesPath(extra: 0), with: .linearGradient(
            Gradient(colors: [col.top, col.bottom]), startPoint: CGPoint(x: 50, y: 16), endPoint: CGPoint(x: 50, y: 82)))
        // Reflet
        brain.fill(Path(ellipseIn: CGRect(x: 26, y: 27, width: 14, height: 7)), with: .color(.white.opacity(0.4)))

        drawFolds(&brain, color: col.line)
        drawFace(&brain, color: col.face)
        drawAccessories(&ctx, &brain)
    }

    private func lobesPath(extra: CGFloat) -> Path {
        var path = Path()
        for (x, y, r) in lobes {
            path.addEllipse(in: CGRect(x: x - r - extra, y: y - r - extra, width: 2 * (r + extra), height: 2 * (r + extra)))
        }
        return path
    }

    // MARK: Plis (circonvolutions)

    private func drawFolds(_ ctx: inout GraphicsContext, color: Color) {
        let style = StrokeStyle(lineWidth: 2, lineCap: .round)
        var folds = Path()
        folds.move(to: CGPoint(x: 50, y: 18))
        folds.addQuadCurve(to: CGPoint(x: 50, y: 33), control: CGPoint(x: 46, y: 26))
        folds.addQuadCurve(to: CGPoint(x: 50, y: 44), control: CGPoint(x: 54, y: 39))
        folds.move(to: CGPoint(x: 25, y: 41))
        folds.addQuadCurve(to: CGPoint(x: 38, y: 32), control: CGPoint(x: 28, y: 31))
        folds.move(to: CGPoint(x: 75, y: 41))
        folds.addQuadCurve(to: CGPoint(x: 62, y: 32), control: CGPoint(x: 72, y: 31))
        if stage >= .awake {
            folds.move(to: CGPoint(x: 15, y: 57))
            folds.addQuadCurve(to: CGPoint(x: 28, y: 52), control: CGPoint(x: 20, y: 50))
            folds.move(to: CGPoint(x: 85, y: 57))
            folds.addQuadCurve(to: CGPoint(x: 72, y: 52), control: CGPoint(x: 80, y: 50))
            folds.move(to: CGPoint(x: 29, y: 71))
            folds.addQuadCurve(to: CGPoint(x: 41, y: 73), control: CGPoint(x: 34, y: 76))
            folds.move(to: CGPoint(x: 71, y: 71))
            folds.addQuadCurve(to: CGPoint(x: 59, y: 73), control: CGPoint(x: 66, y: 76))
        }
        if stage >= .bright {
            folds.move(to: CGPoint(x: 36, y: 22))
            folds.addQuadCurve(to: CGPoint(x: 42, y: 28), control: CGPoint(x: 41, y: 22))
            folds.move(to: CGPoint(x: 64, y: 22))
            folds.addQuadCurve(to: CGPoint(x: 58, y: 28), control: CGPoint(x: 59, y: 22))
        }
        ctx.stroke(folds, with: .color(color.opacity(0.55)), style: style)
    }

    // MARK: Visage

    private func drawFace(_ ctx: inout GraphicsContext, color: Color) {
        let line = StrokeStyle(lineWidth: 2.2, lineCap: .round, lineJoin: .round)
        let eyes: [CGFloat] = [41, 59]
        let eyeY: CGFloat = 55

        switch mood {
        case .radiant:
            var path = Path()
            for x in eyes {
                path.move(to: CGPoint(x: x - 3.5, y: eyeY + 1))
                path.addQuadCurve(to: CGPoint(x: x + 3.5, y: eyeY + 1), control: CGPoint(x: x, y: eyeY - 4.5))
            }
            ctx.stroke(path, with: .color(color), style: line)
            var mouth = Path()
            mouth.move(to: CGPoint(x: 44, y: 61.5))
            mouth.addQuadCurve(to: CGPoint(x: 56, y: 61.5), control: CGPoint(x: 50, y: 71))
            mouth.closeSubpath()
            ctx.fill(mouth, with: .color(color))
            drawBlush(&ctx)
        case .good:
            for x in eyes {
                ctx.fill(Path(ellipseIn: CGRect(x: x - 3, y: eyeY - 3.4, width: 6, height: 6.8)), with: .color(color))
                ctx.fill(Path(ellipseIn: CGRect(x: x - 0.4, y: eyeY - 2.6, width: 2, height: 2)), with: .color(.white))
            }
            var mouth = Path()
            mouth.move(to: CGPoint(x: 45, y: 62))
            mouth.addQuadCurve(to: CGPoint(x: 55, y: 62), control: CGPoint(x: 50, y: 67))
            ctx.stroke(mouth, with: .color(color), style: line)
            drawBlush(&ctx, opacity: 0.25)
        case .tired:
            for x in eyes {
                var lower = Path()
                lower.move(to: CGPoint(x: x - 3.2, y: eyeY))
                lower.addArc(center: CGPoint(x: x, y: eyeY), radius: 3.2, startAngle: .degrees(0), endAngle: .degrees(180), clockwise: false)
                lower.closeSubpath()
                ctx.fill(lower, with: .color(color))
                var lid = Path()
                lid.move(to: CGPoint(x: x - 4, y: eyeY))
                lid.addLine(to: CGPoint(x: x + 4, y: eyeY))
                ctx.stroke(lid, with: .color(color), style: line)
            }
            var mouth = Path()
            mouth.move(to: CGPoint(x: 46, y: 64))
            mouth.addLine(to: CGPoint(x: 54, y: 64))
            ctx.stroke(mouth, with: .color(color), style: line)
        case .exhausted:
            var path = Path()
            for x in eyes {
                path.move(to: CGPoint(x: x - 3.5, y: eyeY))
                path.addQuadCurve(to: CGPoint(x: x + 3.5, y: eyeY), control: CGPoint(x: x, y: eyeY + 3.5))
            }
            // Sourcils inquiets
            path.move(to: CGPoint(x: 37, y: 49.5))
            path.addLine(to: CGPoint(x: 44, y: 51.5))
            path.move(to: CGPoint(x: 63, y: 49.5))
            path.addLine(to: CGPoint(x: 56, y: 51.5))
            // Bouche triste
            path.move(to: CGPoint(x: 45, y: 66))
            path.addQuadCurve(to: CGPoint(x: 55, y: 66), control: CGPoint(x: 50, y: 61.5))
            ctx.stroke(path, with: .color(color), style: line)
        }
    }

    private func drawBlush(_ ctx: inout GraphicsContext, opacity: Double = 0.45) {
        for x: CGFloat in [33, 67] {
            ctx.fill(Path(ellipseIn: CGRect(x: x - 4, y: 59, width: 8, height: 4.5)),
                     with: .color(RGBA(hex: 0xFF6F8E).color.opacity(opacity)))
        }
    }

    // MARK: Décor selon le stade et l'humeur

    private func drawBackdrop(_ ctx: inout GraphicsContext) {
        let glow: Color?
        switch stage {
        case .seed, .awake: glow = mood == .radiant ? RGBA(hex: 0xFFE2B0).color : nil
        case .bright: glow = RGBA(hex: 0xFFD7A0).color
        case .sage: glow = RGBA(hex: 0xF3D7FF).color
        case .cosmic: glow = RGBA(hex: 0x8C6CFF).color
        }
        if let glow {
            ctx.fill(Path(ellipseIn: CGRect(x: 2, y: 4, width: 96, height: 96)),
                     with: .radialGradient(Gradient(colors: [glow.opacity(0.7), glow.opacity(0)]),
                                           center: CGPoint(x: 50, y: 52), startRadius: 10, endRadius: 50))
        }
        if stage == .cosmic {
            let stars: [(CGFloat, CGFloat, CGFloat)] = [(9, 14, 1.2), (90, 10, 1), (6, 78, 1), (95, 84, 1.3), (18, 95, 0.9), (84, 96, 1), (94, 34, 0.8)]
            for (x, y, r) in stars {
                ctx.fill(Path(ellipseIn: CGRect(x: x - r, y: y - r, width: 2 * r, height: 2 * r)), with: .color(.white.opacity(0.9)))
            }
        }
    }

    private func drawAccessories(_ ctx: inout GraphicsContext, _ brain: inout GraphicsContext) {
        let gold = RGBA(hex: 0xF2C75C).color
        switch stage {
        case .seed:
            // Petite pousse
            var stem = Path()
            stem.move(to: CGPoint(x: 50, y: 18))
            stem.addQuadCurve(to: CGPoint(x: 51, y: 8), control: CGPoint(x: 49, y: 12))
            brain.stroke(stem, with: .color(RGBA(hex: 0x5E9A5C).color), style: StrokeStyle(lineWidth: 2, lineCap: .round))
            var leaves = Path()
            leaves.move(to: CGPoint(x: 50.5, y: 11))
            leaves.addQuadCurve(to: CGPoint(x: 38, y: 9), control: CGPoint(x: 43, y: 3))
            leaves.addQuadCurve(to: CGPoint(x: 50.5, y: 11), control: CGPoint(x: 44, y: 15))
            leaves.move(to: CGPoint(x: 51, y: 9))
            leaves.addQuadCurve(to: CGPoint(x: 63, y: 5), control: CGPoint(x: 58, y: 0))
            leaves.addQuadCurve(to: CGPoint(x: 51, y: 9), control: CGPoint(x: 58, y: 11))
            brain.fill(leaves, with: .color(RGBA(hex: 0x7FBF7C).color))
        case .awake:
            sparkle(&ctx, at: CGPoint(x: 86, y: 22), size: 4, color: gold)
        case .bright:
            sparkle(&ctx, at: CGPoint(x: 13, y: 24), size: 5, color: gold)
            sparkle(&ctx, at: CGPoint(x: 88, y: 26), size: 6, color: gold)
            sparkle(&ctx, at: CGPoint(x: 89, y: 74), size: 4, color: gold)
        case .sage:
            ctx.stroke(Path(ellipseIn: CGRect(x: 32, y: 3, width: 36, height: 9)), with: .color(gold), lineWidth: 3)
            sparkle(&ctx, at: CGPoint(x: 12, y: 30), size: 5, color: gold)
            sparkle(&ctx, at: CGPoint(x: 89, y: 70), size: 5, color: gold)
        case .cosmic:
            var orbit = ctx
            orbit.translateBy(x: 50, y: 55)
            orbit.rotate(by: .degrees(-16))
            orbit.stroke(Path(ellipseIn: CGRect(x: -50, y: -13, width: 100, height: 26)),
                         with: .color(.white.opacity(0.55)), lineWidth: 1.6)
            orbit.fill(Path(ellipseIn: CGRect(x: 41, y: -9, width: 9, height: 9)), with: .color(RGBA(hex: 0xFFD36E).color))
            sparkle(&ctx, at: CGPoint(x: 14, y: 26), size: 5, color: .white)
            sparkle(&ctx, at: CGPoint(x: 86, y: 18), size: 4, color: .white)
        }

        if mood == .radiant && stage < .bright {
            sparkle(&ctx, at: CGPoint(x: 14, y: 30), size: 4.5, color: gold)
            sparkle(&ctx, at: CGPoint(x: 88, y: 66), size: 4, color: gold)
        }
        if mood == .exhausted {
            // Petit nuage gris
            var cloud = Path()
            for (x, y, r) in [(78.0, 14.0, 6.0), (85.0, 11.0, 7.0), (92.0, 15.0, 5.0)] as [(CGFloat, CGFloat, CGFloat)] {
                cloud.addEllipse(in: CGRect(x: x - r, y: y - r, width: 2 * r, height: 2 * r))
            }
            cloud.addRect(CGRect(x: 78, y: 14, width: 14, height: 6))
            ctx.fill(cloud, with: .color(RGBA(hex: 0x9EA3AD).color))
            var rain = Path()
            for x: CGFloat in [80, 86, 92] {
                rain.move(to: CGPoint(x: x, y: 23))
                rain.addLine(to: CGPoint(x: x - 1.5, y: 28))
            }
            ctx.stroke(rain, with: .color(RGBA(hex: 0x7FA0C9).color), style: StrokeStyle(lineWidth: 1.4, lineCap: .round))
        }
    }

    /// Étincelle à 4 branches.
    private func sparkle(_ ctx: inout GraphicsContext, at c: CGPoint, size r: CGFloat, color: Color) {
        var path = Path()
        path.move(to: CGPoint(x: c.x, y: c.y - r))
        path.addQuadCurve(to: CGPoint(x: c.x + r, y: c.y), control: c)
        path.addQuadCurve(to: CGPoint(x: c.x, y: c.y + r), control: c)
        path.addQuadCurve(to: CGPoint(x: c.x - r, y: c.y), control: c)
        path.addQuadCurve(to: CGPoint(x: c.x, y: c.y - r), control: c)
        ctx.fill(path, with: .color(color))
    }
}
