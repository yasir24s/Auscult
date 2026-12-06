import SwiftUI

/// The app icon's pulse trace, alive: a heartbeat line that scrolls across a
/// monitor-style panel, quickens while a test runs, and settles into the
/// latest result's verdict colour when it finishes.
///
/// The beat's shape is the icon's own path (Auscult's Scripts/generate-icons.sh,
/// `M 128 512 H 318 l 46 -40 l 40 80 l 58 -224 l 74 372 l 54 -188 l 40 0 H 896`):
/// a small dip, a tall spike, a deep trough and a recovery.
struct PulseTrace: View {
    enum Mode: Equatable {
        /// Nothing running and nothing to report: a slow, calm beat.
        case idle
        /// A test is running: a faster, taller beat.
        case running
        /// The last test finished: a small beat in its verdict colour.
        case settled(Color)
    }

    var mode: Mode

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var clock = PhaseClock()

    var body: some View {
        TimelineView(.animation(paused: reduceMotion)) { timeline in
            Canvas { context, size in
                let style = clock.advance(to: timeline.date, mode: mode)
                drawGrid(in: &context, size: size)
                drawTrace(in: &context, size: size, phase: reduceMotion ? 0.3 : style.phase,
                          amplitude: style.amplitude, colour: style.colour)
            }
        }
        // Older trace fades out to the left, as on a bedside monitor.
        .mask(LinearGradient(colors: [.clear, .black, .black],
                             startPoint: .leading, endPoint: .trailing))
        .accessibilityElement()
        .accessibilityLabel("Pulse trace")
        .accessibilityValue(accessibilityValue)
    }

    private var accessibilityValue: String {
        switch mode {
        case .idle: "Waiting"
        case .running: "Test running"
        case .settled: "Test finished"
        }
    }

    // MARK: Drawing

    private func drawGrid(in context: inout GraphicsContext, size: CGSize) {
        var grid = Path()
        let step: CGFloat = 16
        for x in stride(from: 0, through: size.width, by: step) {
            grid.move(to: CGPoint(x: x, y: 0)); grid.addLine(to: CGPoint(x: x, y: size.height))
        }
        for y in stride(from: 0, through: size.height, by: step) {
            grid.move(to: CGPoint(x: 0, y: y)); grid.addLine(to: CGPoint(x: size.width, y: y))
        }
        context.stroke(grid, with: .color(Palette.paleMint.opacity(0.07)), lineWidth: 0.5)
    }

    private func drawTrace(in context: inout GraphicsContext, size: CGSize,
                           phase: Double, amplitude: Double, colour: GraphicsContext.Shading) {
        let midY = size.height / 2
        let halfHeight = size.height * 0.42
        // Roughly two and a bit beats across the panel.
        let cycleWidth = max(size.width / 2.2, 1)

        func y(at x: CGFloat) -> CGFloat {
            // Content moves left: what is at x now was at x + distance earlier.
            let u = (Double(x / cycleWidth) + phase).truncatingRemainder(dividingBy: 1)
            return midY + CGFloat(Self.beat(at: u) * amplitude) * halfHeight
        }

        var trace = Path()
        trace.move(to: CGPoint(x: 0, y: y(at: 0)))
        for x in stride(from: CGFloat(1.5), through: size.width, by: 1.5) {
            trace.addLine(to: CGPoint(x: x, y: y(at: x)))
        }

        // A soft glow under a crisp line, like the icon's mint on navy.
        context.drawLayer { glow in
            glow.addFilter(.blur(radius: 6))
            glow.stroke(trace, with: colour, style: StrokeStyle(lineWidth: 6, lineCap: .round, lineJoin: .round))
        }
        context.stroke(trace, with: colour, style: StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round))

        // The bright head where the newest signal arrives.
        let head = CGPoint(x: size.width - 4, y: y(at: size.width - 4))
        context.fill(Path(ellipseIn: CGRect(x: head.x - 3.5, y: head.y - 3.5, width: 7, height: 7)),
                     with: .color(.white))
    }

    // MARK: The beat

    /// The icon's beat as (x, y) points: x across the beat from 0 to 1, y as a
    /// share of the deepest excursion (positive is down, as on screen).
    /// From the path's relative moves: dx 46 40 58 74 54 40 over 312 units,
    /// dy -40 +80 -224 +372 -188 0, normalised by the 188-unit trough.
    private static let beatPoints: [(x: Double, y: Double)] = [
        (0 / 312, 0), (46 / 312, -40 / 188), (86 / 312, 40 / 188),
        (144 / 312, -184 / 188), (218 / 312, 188 / 188), (272 / 312, 0), (1, 0),
    ]

    /// Share of each cycle the beat takes; the rest is flat baseline. In the
    /// icon the beat spans 312 of the trace's 768 units.
    private static let beatShare = 312.0 / 768.0

    /// The trace's height at position `u` (0..<1) through one cycle.
    static func beat(at u: Double) -> Double {
        guard u < beatShare else { return 0 }
        let bx = u / beatShare
        for (a, b) in zip(beatPoints, beatPoints.dropFirst()) where bx <= b.x {
            let t = (bx - a.x) / max(b.x - a.x, .ulpOfOne)
            return a.y + (b.y - a.y) * t
        }
        return 0
    }
}

/// Keeps the trace moving smoothly as its pace and colour change.
///
/// A class, not view state: it is advanced from inside the Canvas closure on
/// every frame, and writing @State there would invalidate the view each frame.
private final class PhaseClock {
    private var phase = 0.0
    private var lastDate: Date?
    private var amplitude = 0.45
    private var colourMix = 0.0          // 0 = brand pulse gradient, 1 = verdict colour
    private var verdictColour = Color.clear

    struct Style {
        var phase: Double
        var amplitude: Double
        var colour: GraphicsContext.Shading
    }

    func advance(to date: Date, mode: PulseTrace.Mode) -> Style {
        let dt = min(lastDate.map { date.timeIntervalSince($0) } ?? 0, 0.1)
        lastDate = date

        // Seconds per beat, beat height, and how far to blend into the verdict colour.
        let period, targetAmplitude, targetMix: Double
        switch mode {
        case .idle:
            (period, targetAmplitude, targetMix) = (2.4, 0.45, 0)
        case .running:
            (period, targetAmplitude, targetMix) = (0.9, 1.0, 0)
        case .settled(let colour):
            verdictColour = colour
            (period, targetAmplitude, targetMix) = (3.0, 0.3, 1)
        }
        // Phase is integrated, never recomputed from time, so a change of pace
        // never makes the waveform jump.
        phase = (phase + dt / period).truncatingRemainder(dividingBy: 1)
        // Ease height and colour towards the mode's targets over about half a second.
        let ease = 1 - exp(-dt * 6)
        amplitude += (targetAmplitude - amplitude) * ease
        colourMix += (targetMix - colourMix) * ease

        let brand = Gradient(colors: [Color(hex: 0x7BF7D0), Palette.mint, Color(hex: 0xA8FBE4)])
        let shading: GraphicsContext.Shading = colourMix > 0.5
            ? .color(verdictColour)
            : .linearGradient(brand, startPoint: .zero, endPoint: CGPoint(x: 400, y: 0))
        return Style(phase: phase, amplitude: amplitude, colour: shading)
    }
}
