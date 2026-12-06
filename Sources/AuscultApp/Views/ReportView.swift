import SwiftUI
import AuscultKit

struct ReportView: View {
    let report: DiagnosticReport
    @State private var expanded: Set<String> = []
    @State private var hideHealthy = false

    private var sections: [ReportSection] {
        report.populatedSections.filter { s in
            !hideHealthy || report.results(in: s).contains { $0.verdict >= .warn }
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Toggle("Only show findings", isOn: $hideHealthy)
                    .toggleStyle(.switch)
                    .controlSize(.mini)
                    .font(.caption)
                    .tint(Palette.accent)

                Button(expanded.isEmpty ? "Expand all" : "Collapse all") {
                    expanded = expanded.isEmpty
                        ? Set(report.results.map(\.probeID))
                        : []
                }
                .buttonStyle(.plain)
                .foregroundStyle(Palette.accent)
                .font(.caption.weight(.medium))

                Spacer()
                Text("\(report.results.count) checks · \(String(format: "%.1fs", report.duration))")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .glassPanel()
            .padding(.horizontal, 16)

            ScrollView {
                LazyVStack(alignment: .leading, spacing: 18) {
                    ForEach(sections, id: \.self) { section in
                        VStack(alignment: .leading, spacing: 7) {
                            PanelLabel(title: section.rawValue, symbol: section.symbol)
                                .padding(.horizontal, 16)

                            ForEach(report.results(in: section)) { r in
                                if !hideHealthy || r.verdict >= .warn {
                                    ProbeCard(
                                        result: r,
                                        isExpanded: expanded.contains(r.probeID),
                                        toggle: { toggle(r.probeID) }
                                    )
                                    .padding(.horizontal, 16)
                                }
                            }
                        }
                    }

                    if !report.unmeasured.isEmpty {
                        VStack(alignment: .leading, spacing: 5) {
                            PanelLabel(title: "Not measured", symbol: "circle.dashed", accent: .secondary)
                                .padding(.bottom, 2)
                            // Coverage matters as much as findings: a reader
                            // needs to tell healthy hardware from untested.
                            ForEach(report.unmeasured) { result in
                                HStack(alignment: .firstTextBaseline, spacing: 6) {
                                    Text(result.verdict.symbol)
                                        .font(.caption.weight(.bold))
                                        .foregroundStyle(.tertiary)
                                    VStack(alignment: .leading, spacing: 1) {
                                        Text(result.title).font(.caption)
                                        Text(result.summary)
                                            .font(.caption2)
                                            .foregroundStyle(.tertiary)
                                            .fixedSize(horizontal: false, vertical: true)
                                    }
                                }
                            }
                        }
                        .padding(.horizontal, 16)
                        .padding(.top, 4)
                    }

                    HostFooter(host: report.hostInfo, capabilityCount: report.capabilities.count)
                        .padding(.horizontal, 16)
                        .padding(.top, 6)
                }
                .padding(.vertical, 14)
            }
        }
    }

    private func toggle(_ id: String) {
        if expanded.contains(id) { expanded.remove(id) } else { expanded.insert(id) }
    }
}

struct ProbeCard: View {
    let result: ProbeResult
    let isExpanded: Bool
    let toggle: () -> Void

    private var hasDetail: Bool { !result.metrics.isEmpty || result.diagnosticDetail != nil }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Button(action: toggle) {
                HStack(alignment: .top, spacing: 9) {
                    Text(result.verdict.symbol)
                        .font(.body.weight(.bold))
                        .foregroundStyle(result.verdict.tint)
                        .frame(width: 14)

                    VStack(alignment: .leading, spacing: 2) {
                        Text(result.title).font(.callout.weight(.medium))
                        Text(result.summary)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    Spacer(minLength: 6)

                    if hasDetail {
                        Image(systemName: "chevron.right")
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(.tertiary)
                            .rotationEffect(.degrees(isExpanded ? 90 : 0))
                    }
                }
                .padding(10)
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .disabled(!hasDetail)

            if isExpanded, hasDetail {
                Divider().padding(.leading, 33)
                VStack(alignment: .leading, spacing: 0) {
                    if let d = result.diagnosticDetail {
                        // Machine-written, so it reads as a monitor readout:
                        // pale mint on navy, selectable for a bug report.
                        Text(d)
                            .font(.caption.monospaced())
                            .foregroundStyle(Palette.paleMint)
                            .textSelection(.enabled)
                            .padding(10)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .monitorPanel()
                            .padding(.vertical, 6)
                            .padding(.leading, 33)
                            .padding(.trailing, 12)
                    }
                    ForEach(result.metrics) { m in
                        MetricRow(metric: m)
                    }
                    if let served = result.servedBy {
                        Text("via \(served)")
                            .font(.caption2)
                            .foregroundStyle(.tertiary)
                            .padding(.horizontal, 33)
                            .padding(.vertical, 5)
                    }
                }
            }
        }
        .glassPanel()
        // A strip in the verdict colour down the leading edge, for findings.
        .overlay(alignment: .leading) {
            if result.verdict >= .warn {
                Capsule()
                    .fill(result.verdict.tint)
                    .frame(width: 3)
                    .padding(.vertical, 10)
            }
        }
    }
}

struct MetricRow: View {
    let metric: Metric
    @State private var openGroups: Set<String> = []

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            summaryRow
            // Grouped values drill down: owner first, detail on demand.
            if case .grouped(let groups) = metric.value {
                ForEach(groups) { group in
                    GroupRow(
                        group: group,
                        isOpen: openGroups.contains(group.owner),
                        toggle: {
                            if openGroups.contains(group.owner) {
                                openGroups.remove(group.owner)
                            } else {
                                openGroups.insert(group.owner)
                            }
                        }
                    )
                }
            }
        }
    }

    private var summaryRow: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(metric.verdict == .info ? " " : metric.verdict.symbol)
                .font(.caption.weight(.bold))
                .foregroundStyle(metric.verdict.tint)
                .frame(width: 10)

            Text(metric.label)
                .font(.caption)
                .foregroundStyle(.secondary)
                .frame(width: 168, alignment: .leading)

            Text(metric.isGrouped
                 ? "\(metric.groupCount) grouped"
                 : metric.formattedValue)
                .font(.caption.monospaced())
                .textSelection(.enabled)
                .foregroundStyle(metric.value == .absent ? .tertiary : .primary)

            VStack(alignment: .leading, spacing: 1) {
                if let note = metric.note {
                    Text(note)
                        .font(.caption2)
                        .foregroundStyle(.tertiary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                // The threshold this was judged against. Without it a reader
                // sees "91.2%" and has no way to know whether that is good.
                if let expectation = metric.expectation, metric.verdict != .info {
                    Text("expected: \(expectation)")
                        .font(.caption2)
                        .foregroundStyle(.quaternary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 23)
        .padding(.vertical, 3)
    }
}

/// One owner row in a grouped metric, expandable to its entries.
struct GroupRow: View {
    let group: MetricGroup
    let isOpen: Bool
    let toggle: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Button(action: toggle) {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Image(systemName: "chevron.right")
                        .font(.system(size: 8, weight: .semibold))
                        .foregroundStyle(.tertiary)
                        .rotationEffect(.degrees(isOpen ? 90 : 0))
                        .frame(width: 10)
                    Text(group.owner)
                        .font(.caption.weight(.medium))
                    Text(group.summary)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                    Spacer(minLength: 0)
                }
                .padding(.vertical, 2)
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .disabled(group.entries.isEmpty)

            if isOpen {
                ForEach(Array(group.entries.enumerated()), id: \.offset) { _, entry in
                    Text(entry)
                        .font(.caption2.monospaced())
                        .foregroundStyle(.secondary)
                        .textSelection(.enabled)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.leading, 18)
                        .padding(.vertical, 1)
                }
            }
        }
        .padding(.leading, 41)
        .padding(.trailing, 12)
    }
}

struct HostFooter: View {
    let host: HostInfo
    let capabilityCount: Int

    /// Is a newer bundle sitting on disk than the one we are running?
    static func isStale(_ stamp: String) -> Bool {
        guard let executable = Bundle.main.executableURL,
              let built = try? FileManager.default
                .attributesOfItem(atPath: executable.path)[.modificationDate] as? Date
        else { return false }
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd HH:mm"
        guard let stamped = formatter.date(from: stamp) else { return false }
        // A minute of slack: the plist and the binary are written moments apart.
        return built.timeIntervalSince(stamped) > 60
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Divider().padding(.bottom, 5)
            Text("Auscult \(host.auscultVersion) · macOS \(host.macOSVersion)")
            // A rebuilt bundle does not replace a running process, so show
            // which build this window is actually running.
            if let stamp = Bundle.main.object(forInfoDictionaryKey: "AuscultBuildStamp") as? String {
                Text("build \(stamp)\(Self.isStale(stamp) ? " — RELAUNCH FOR A NEWER BUILD" : "")")
                    .foregroundStyle(Self.isStale(stamp) ? Palette.warn : Color.secondary)
            }
            if let d = host.devicectlVersion { Text("devicectl \(d)") }
            if let c = host.cfgutilVersion { Text(c) }
            if let x = host.xcodeVersion { Text(x) }
            Text("\(capabilityCount) capabilities resolved for this device")
        }
        .font(.caption2)
        .foregroundStyle(.tertiary)
    }
}

extension ReportSection {
    /// The symbol beside each section's label, as on the iOS agent's sections.
    var symbol: String {
        switch self {
        case .identity: "person.text.rectangle"
        case .software: "app.badge"
        case .security: "lock.shield"
        case .power: "battery.75percent"
        case .thermal: "thermometer.medium"
        case .storage: "internaldrive"
        case .display: "display"
        case .sensors: "gyroscope"
        case .audio: "speaker.wave.2"
        case .cameras: "camera"
        case .radios: "antenna.radiowaves.left.and.right"
        case .stability: "waveform.path.ecg"
        case .compute: "cpu"
        }
    }
}
