import SwiftUI
import AppKit
import AuscultKit

// The app's colour palette, shared in values with the iOS agent so the two
// apps read as one product. Every view takes its colours from here.
//
// The brand colours are the exact hex values from the app icon's SVG
// (Scripts/generate-icons.sh): a navy-to-teal field with a mint pulse trace.
// The roles below pick from them, with a light and a dark value each, plus
// stronger values for Increase Contrast.
enum Palette {

    // MARK: Brand colours, straight from the icon

    /// Deepest navy: the dark icon's background.
    static let navy = Color(hex: 0x0B2038)
    /// Blue-teal, the middle of the dark icon's gradient.
    static let deepTeal = Color(hex: 0x0D5C74)
    /// Teal, the bright end of the dark icon's gradient.
    static let teal = Color(hex: 0x0FA3A8)
    /// Darker teal, the shaded end of the light icon's gradient.
    static let lagoon = Color(hex: 0x0D7C8C)
    /// Sea green, the middle of the light icon's gradient.
    static let sea = Color(hex: 0x1FBFA8)
    /// Mint, the pulse trace.
    static let mint = Color(hex: 0x5EF2C4)
    /// Pale mint, the trace's highlight.
    static let paleMint = Color(hex: 0x8FF5DC)

    // MARK: Roles

    /// Buttons, links, selection and progress. A deep lagoon on light
    /// backgrounds (the icon's own lagoon is 4.0:1 on glass under the glow);
    /// mint on dark, where it glows like the icon.
    static let accent = Color(light: Color(hex: 0x0A6472), dark: mint,
                              lightHigh: Color(hex: 0x064B55), darkHigh: paleMint)

    /// Text and symbols on an accent fill, like a prominent button's label.
    /// White on the deep lagoon; navy on mint, where white is 1.4:1.
    static let onAccent = Color(light: .white, dark: navy)

    /// Window background: the system's in light mode, the icon's navy in dark.
    static let background = Color(light: Color(nsColor: .windowBackgroundColor), dark: navy)

    /// Panels sitting on the background.
    static let surface = Color(light: Color(hex: 0xF2F2F7), dark: Color(hex: 0x10304F))

    // MARK: Verdicts

    /// The colour each outcome is drawn in. Teal and mint already mean "in
    /// progress" (the pulse while a run is going), so a pass is green, not
    /// mint. Every case is spelled out, so a new verdict must be given one.
    static func tint(for verdict: Verdict) -> Color {
        switch verdict {
        case .pass: pass
        case .warn: warn
        case .fail: fail
        // Auscult's own failure (a probe that threw), kept apart from a device fault.
        case .error: error
        // Not good or bad, so no colour that suggests either.
        case .info, .unsupported, .skipped: .secondary
        }
    }

    // The status hues, spelled out rather than taken from the system: the
    // system's light orange and green are about 2:1 on the glass panels. Each
    // is at least 4.5:1 on glass in the worst spot (under the top glow), and
    // the Increase Contrast values at least 6.5:1.
    static let pass = Color(light: Color(hex: 0x1A7030), dark: Color(hex: 0x30D158),
                            lightHigh: Color(hex: 0x0F4E20), darkHigh: Color(hex: 0x5BE07A))
    /// Also the colour of a warning that needs a person's attention.
    static let warn = Color(light: Color(hex: 0x9A4C00), dark: Color(hex: 0xFF9F0A),
                            lightHigh: Color(hex: 0x7A3A00), darkHigh: Color(hex: 0xFFB340))
    static let fail = Color(light: Color(hex: 0xC40012), dark: Color(hex: 0xFF7A73),
                            lightHigh: Color(hex: 0x8E000E), darkHigh: Color(hex: 0xFF9F99))
    static let error = Color(light: Color(hex: 0x7A3A9C), dark: Color(hex: 0xBF5AF2),
                             lightHigh: Color(hex: 0x5E2B7A), darkHigh: Color(hex: 0xDA8FFF))
}

extension Verdict {
    /// Comes from the palette, so verdict colours are chosen in one place.
    var tint: Color { Palette.tint(for: self) }
}

extension Color {
    /// A colour from a 0xRRGGBB literal, as written in the icon's SVG.
    init(hex: UInt32) {
        self.init(red: Double((hex >> 16) & 0xFF) / 255,
                  green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255)
    }

    /// One colour for light mode and another for dark, with optional stronger
    /// versions for Increase Contrast, resolved by AppKit for whatever
    /// appearance the view is drawn in.
    ///
    /// Light or dark comes from the appearance. Increase Contrast is read from
    /// the system setting instead: asking the appearance for the
    /// high-contrast names doesn't work, because `bestMatch` maps both of them
    /// back to plain aqua and dark aqua. The system redraws every window when
    /// the setting changes, so this provider runs again with the new value.
    init(light: Color, dark: Color, lightHigh: Color? = nil, darkHigh: Color? = nil) {
        self.init(nsColor: NSColor(name: nil) { appearance in
            let isDark = appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
            let high = NSWorkspace.shared.accessibilityDisplayShouldIncreaseContrast
            if isDark { return NSColor(high ? darkHigh ?? dark : dark) }
            return NSColor(high ? lightHigh ?? light : light)
        })
    }
}
