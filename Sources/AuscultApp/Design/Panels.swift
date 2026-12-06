import SwiftUI

// Panels shared by the detail screens (the device header, the run state and
// the report): a labelled glass panel for reading, and a navy monitor panel for
// anything live or machine-written, like the pulse trace and the logs.

/// The small caps label that sits above a panel.
struct PanelLabel: View {
    let title: String
    let symbol: String
    var accent: Color = Palette.accent

    var body: some View {
        Label(title, systemImage: symbol)
            .font(.caption.weight(.semibold))
            .textCase(.uppercase)
            .tracking(1.2)
            .foregroundStyle(accent)
    }
}

/// A glass panel with a label above it and a thin strip down its leading
/// edge, like the verdict strip on a tile.
struct DetailPanel<Content: View>: View {
    let title: String
    let symbol: String
    var accent: Color = Palette.accent
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            PanelLabel(title: title, symbol: symbol, accent: accent)
            content
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .glassPanel()
                .overlay(alignment: .leading) {
                    Capsule().fill(accent.opacity(0.7)).frame(width: 3).padding(.vertical, 12)
                }
        }
    }
}

/// A small label-and-value capsule on a monitor panel.
struct MonitorChip: View {
    let label: String
    let value: String

    var body: some View {
        HStack(spacing: 5) {
            Text(label)
                .font(.caption2.weight(.semibold))
                .textCase(.uppercase)
                .tracking(0.8)
                .foregroundStyle(Palette.paleMint.opacity(0.6))
            Text(value)
                .font(.caption.monospacedDigit())
                .foregroundStyle(Palette.paleMint)
        }
        .lineLimit(1)
        .fixedSize()
        .padding(.horizontal, 8)
        .padding(.vertical, 3)
        .overlay(Capsule().strokeBorder(Palette.mint.opacity(0.3), lineWidth: 0.5))
    }
}

extension View {
    /// The navy monitor look: the icon's navy in both light and dark mode,
    /// with a fine mint edge. Text on it should be white or mint.
    ///
    /// The panel is always dark, so its contents are drawn in dark mode too.
    /// Otherwise a verdict colour on it would resolve to its light-mode shade,
    /// which is chosen for white glass and is too dark to read on navy.
    func monitorPanel(edge: Color = Palette.mint.opacity(0.25)) -> some View {
        let shape = RoundedRectangle(cornerRadius: 16, style: .continuous)
        return self
            .environment(\.colorScheme, .dark)
            .background(Palette.navy, in: shape)
            .overlay(shape.strokeBorder(edge, lineWidth: 1).environment(\.colorScheme, .dark))
    }
}
