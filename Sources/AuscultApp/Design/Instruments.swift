import SwiftUI

// The glass panel and the backdrop behind it, from the iOS agent's design.

extension View {
    /// A frosted panel with a fine teal edge. `highlighted` brightens the edge
    /// and adds a glow, for the instrument that is currently running.
    func glassPanel(highlighted: Bool = false) -> some View {
        let shape = RoundedRectangle(cornerRadius: 16, style: .continuous)
        return self
            .background {
                shape.fill(.ultraThinMaterial)
                shape.fill(Palette.surface.opacity(0.55))
            }
            .overlay(shape.strokeBorder(Palette.accent.opacity(highlighted ? 0.9 : 0.16),
                                        lineWidth: highlighted ? 1.5 : 1))
            .shadow(color: highlighted ? Palette.accent.opacity(0.35) : .clear, radius: 10)
            .animation(.easeInOut(duration: 0.3), value: highlighted)
    }
}

/// The surface behind the panels: the background colour with a soft teal
/// glow from the top, echoing the icon's gradient.
struct InstrumentBackdrop: View {
    var body: some View {
        ZStack {
            Palette.background
            RadialGradient(colors: [Palette.teal.opacity(0.28), .clear],
                           center: .top, startRadius: 0, endRadius: 460)
        }
        .ignoresSafeArea()
    }
}
