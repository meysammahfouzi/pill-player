import SwiftUI

/// What each theme draws on top of the player: reflections and rims.
/// Drawn above the controls, and never takes clicks.
struct GlassShine: View {
    let theme: Theme

    var body: some View {
        ZStack(alignment: .top) {
            switch theme {
            case .gloss: gloss
            case .softSheen: softSheen
            case .crystal: crystal
            case .light: outline.strokeBorder(Color(hex: 0xc4c7cc), lineWidth: 1)
            case .classic, .amber: EmptyView()
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private var outline: RoundedRectangle { RoundedRectangle(cornerRadius: 18) }

    /// A curved reflection over the top half and a lit rim.
    @ViewBuilder private var gloss: some View {
        GeometryReader { geometry in
            GlossShape()
                .fill(LinearGradient(colors: [.white.opacity(0.26), .white.opacity(0.05)],
                                     startPoint: .top, endPoint: .bottom))
                .frame(height: geometry.size.height * 0.46)
                .padding(.horizontal, 2)
                .padding(.top, 1)
        }
        rim(top: 0.55, sides: 0.14)
    }

    private var softSheen: some View {
        rim(top: 0.35, sides: 0.08)
    }

    /// A bright rim, a blue glow along the bottom and a diagonal glint.
    @ViewBuilder private var crystal: some View {
        LinearGradient(stops: [
            .init(color: .white.opacity(0.20), location: 0),
            .init(color: .white.opacity(0.07), location: 0.30),
            .init(color: .clear, location: 0.305),
            .init(color: .clear, location: 0.62),
            .init(color: .white.opacity(0.07), location: 0.63),
            .init(color: .clear, location: 0.76),
        ], startPoint: UnitPoint(x: 0.01, y: -0.07), endPoint: UnitPoint(x: 0.99, y: 1.07))
            .clipShape(outline)
        outline.stroke(Color.white.opacity(0.10), lineWidth: 8)
            .blur(radius: 6)
            .clipShape(outline)
        outline.strokeBorder(LinearGradient(stops: [
            .init(color: .white.opacity(0.75), location: 0),
            .init(color: .white.opacity(0.22), location: 0.2),
            .init(color: .white.opacity(0.22), location: 0.8),
            .init(color: Color(hex: 0x7cc4ff).opacity(0.6), location: 1),
        ], startPoint: .top, endPoint: .bottom), lineWidth: 1)
    }

    private func rim(top: Double, sides: Double) -> some View {
        outline.strokeBorder(LinearGradient(stops: [
            .init(color: .white.opacity(top), location: 0),
            .init(color: .white.opacity(sides), location: 0.25),
            .init(color: .white.opacity(sides), location: 1),
        ], startPoint: .top, endPoint: .bottom), lineWidth: 1)
    }
}

/// Rounded at the top, with one wide curve along the bottom.
private struct GlossShape: Shape {
    func path(in rect: CGRect) -> Path {
        // Shrink the corners together when the shape is too low for them (small pill).
        let fit = min(1, rect.height / 31)
        let top = 17 * fit
        let depth = 14 * fit
        let reach = rect.width / 2 * fit
        let k: CGFloat = 0.5523 // Bézier handle length for a quarter ellipse

        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.minY + top))
        path.addQuadCurve(to: CGPoint(x: rect.minX + top, y: rect.minY),
                          control: CGPoint(x: rect.minX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX - top, y: rect.minY))
        path.addQuadCurve(to: CGPoint(x: rect.maxX, y: rect.minY + top),
                          control: CGPoint(x: rect.maxX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY - depth))
        path.addCurve(to: CGPoint(x: rect.maxX - reach, y: rect.maxY),
                      control1: CGPoint(x: rect.maxX, y: rect.maxY - depth + depth * k),
                      control2: CGPoint(x: rect.maxX - reach + reach * k, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.minX + reach, y: rect.maxY))
        path.addCurve(to: CGPoint(x: rect.minX, y: rect.maxY - depth),
                      control1: CGPoint(x: rect.minX + reach - reach * k, y: rect.maxY),
                      control2: CGPoint(x: rect.minX, y: rect.maxY - depth + depth * k))
        path.closeSubpath()
        return path
    }
}
