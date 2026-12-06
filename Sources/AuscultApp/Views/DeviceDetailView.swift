import SwiftUI
import UniformTypeIdentifiers
import AuscultKit

struct DeviceDetailView: View {
    let device: DeviceSnapshot
    @Environment(AppModel.self) private var model
    @State private var exportFormat: AppModel.ExportFormat = .text
    @State private var isExporting = false

    var body: some View {
        VStack(spacing: 0) {
            DeviceHeader(
                device: device, report: model.selectedReport,
                isReachable: model.isReachable(device),
                isRunning: model.runState.isRunning,
                capabilityCount: model.capabilityCount(device)
            )
            .padding([.horizontal, .top], 16)
            .padding(.bottom, 10)

            if model.runState.isRunning {
                RunProgressView()
            } else if let report = model.selectedReport {
                ReportView(report: report)
            } else {
                ReadyToRunView(device: device)
            }
        }
        .background(InstrumentBackdrop())
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                if model.runState.isRunning {
                    Button("Cancel", systemImage: "stop.fill") { model.cancelRun() }
                } else {
                    Button("Run Diagnostics", systemImage: "stethoscope") {
                        model.runDiagnostics(on: device)
                    }
                    .keyboardShortcut("d")
                }
            }
            ToolbarItem(placement: .automatic) {
                Menu {
                    ForEach(AppModel.ExportFormat.allCases) { f in
                        Button(f.rawValue) { exportFormat = f; isExporting = true }
                    }
                } label: {
                    Label("Export", systemImage: "square.and.arrow.up")
                }
                .disabled(model.selectedReport == nil)
            }
        }
        .fileExporter(
            isPresented: $isExporting,
            document: model.selectedReport.flatMap {
                model.exportData($0, as: exportFormat).map(ReportDocument.init)
            },
            contentType: exportFormat == .json ? .json : (exportFormat == .csv ? .commaSeparatedText : .plainText),
            defaultFilename: model.selectedReport.map { model.suggestedFilename($0, exportFormat) }
        ) { _ in }
    }
}

// MARK: - Header

/// The device on a navy monitor, as on the iOS agent: its symbol in a glowing
/// ring, the facts as chips, the verdict, and the pulse trace underneath in
/// the verdict's colour (or racing while a run is going).
struct DeviceHeader: View {
    let device: DeviceSnapshot
    let report: DiagnosticReport?
    let isReachable: Bool
    let isRunning: Bool
    let capabilityCount: Int

    private var tint: Color {
        if isRunning { return Palette.mint }
        return report?.overallVerdict.tint ?? Palette.mint
    }

    private var pulse: PulseTrace.Mode {
        if isRunning { return .running }
        if let report { return .settled(report.overallVerdict.tint) }
        return .idle
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .center, spacing: 14) {
                Image(systemName: device.symbolName)
                    .font(.system(size: 24, weight: .semibold))
                    .foregroundStyle(isReachable ? tint : Palette.paleMint.opacity(0.5))
                    .frame(width: 52, height: 52)
                    .background(Circle().fill(tint.opacity(0.14)))
                    .overlay(Circle().strokeBorder(tint.opacity(0.5), lineWidth: 1))
                    .shadow(color: tint.opacity(isReachable ? 0.5 : 0), radius: 10)

                VStack(alignment: .leading, spacing: 4) {
                    Text(device.displayName)
                        .font(.title2.weight(.semibold))
                        .foregroundStyle(.white)
                    Text([device.marketingName, device.osDescription]
                            .compactMap { $0 }.joined(separator: "  ·  "))
                        .font(.callout)
                        .foregroundStyle(Palette.paleMint.opacity(0.85))
                    HStack(spacing: 6) {
                        if device.isSimulator { MonitorChip(label: "Kind", value: "simulator") }
                        if device.isPrereleaseOS { MonitorChip(label: "OS", value: "prerelease") }
                        MonitorChip(label: "Link", value: device.link.chipLabel)
                        MonitorChip(label: isReachable ? "Capabilities" : "Status",
                                    value: isReachable ? "\(capabilityCount)" : "offline")
                        if let s = device.serialNumber {
                            MonitorChip(label: "Serial", value: Redaction.identifier(s))
                        }
                    }
                    .padding(.top, 2)
                }

                Spacer(minLength: 0)

                if let report, !isRunning {
                    VerdictBadge(report: report)
                }
            }

            PulseTrace(mode: pulse)
                .frame(height: 40)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .monitorPanel(edge: tint.opacity(0.4))
        .accessibilityElement(children: .combine)
    }
}

extension LinkKind {
    /// Short enough for a chip; the raw value ("localNetwork") is not.
    var chipLabel: String {
        switch self {
        case .usb: "usb"
        case .localNetwork: "wi-fi"
        case .sameMachine: "this mac"
        case .unknown: "unknown"
        }
    }
}

struct VerdictBadge: View {
    let report: DiagnosticReport

    var body: some View {
        VStack(alignment: .trailing, spacing: 5) {
            HStack(spacing: 6) {
                Text(report.overallVerdict.symbol).font(.title2.weight(.bold))
                Text(report.overallVerdict.rawValue.uppercased())
                    .font(.caption.weight(.bold))
                    .tracking(1.2)
            }
            .foregroundStyle(report.overallVerdict.tint)

            HStack(spacing: 8) {
                ForEach([Verdict.fail, .error, .warn, .pass], id: \.self) { v in
                    if let n = report.tally[v], n > 0 {
                        HStack(spacing: 3) {
                            Circle().fill(v.tint).frame(width: 6, height: 6)
                            Text("\(n)").font(.caption2.monospacedDigit())
                        }
                    }
                }
            }
            .foregroundStyle(Palette.paleMint.opacity(0.85))

            Text(report.startedAt.formatted(date: .omitted, time: .shortened))
                .font(.caption2.monospacedDigit())
                .foregroundStyle(Palette.paleMint.opacity(0.6))
        }
    }
}

// MARK: - States

/// The run in progress, on a navy monitor under the racing pulse.
struct RunProgressView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        VStack {
            if case .running(let progress, let label) = model.runState {
                VStack(alignment: .leading, spacing: 12) {
                    PanelLabel(title: "Running", symbol: "waveform.path.ecg", accent: Palette.mint)
                    Text(label)
                        .font(.callout)
                        .foregroundStyle(.white)
                        .lineLimit(2)
                    ProgressView(value: progress)
                        .tint(Palette.mint)
                    HStack {
                        Spacer()
                        Text("\(Int(progress * 100))%")
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(Palette.paleMint)
                    }
                }
                .padding(16)
                .frame(maxWidth: 460)
                .monitorPanel()
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

struct ReadyToRunView: View {
    let device: DeviceSnapshot
    @Environment(AppModel.self) private var model

    var body: some View {
        VStack {
            VStack(spacing: 14) {
                Image(systemName: "stethoscope")
                    .font(.system(size: 30, weight: .semibold))
                    .foregroundStyle(Palette.accent)
                    .frame(width: 64, height: 64)
                    .background(Circle().fill(Palette.accent.opacity(0.12)))
                    .overlay(Circle().strokeBorder(Palette.accent.opacity(0.4), lineWidth: 1))

                Text("Ready to diagnose").font(.title3.weight(.semibold))

                if !model.isReachable(device) {
                    Text("This device isn't answering. Auscult will report what it can from "
                         + "cached identity. Unlock it and make sure it is on this network, "
                         + "or connect it over USB.")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: 420)
                }

                Button { model.runDiagnostics(on: device) } label: {
                    Label("Run Diagnostics", systemImage: "play.fill")
                        .font(.body.weight(.semibold))
                        .foregroundStyle(Palette.onAccent)
                        .padding(.horizontal, 8)
                }
                .buttonStyle(.borderedProminent)
                .buttonBorderShape(.capsule)
                .tint(Palette.accent)
                .controlSize(.large)
            }
            .padding(28)
            .frame(maxWidth: 520)
            .glassPanel()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

// MARK: - Export document

struct ReportDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.plainText, .json, .commaSeparatedText] }
    let data: Data

    init(_ data: Data) { self.data = data }
    init(configuration: ReadConfiguration) throws {
        data = configuration.file.regularFileContents ?? Data()
    }
    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: data)
    }
}
