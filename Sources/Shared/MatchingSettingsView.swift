import SwiftUI

struct MatchingButton: View {
    @State private var isPresented = false

    var body: some View {
        Button { isPresented.toggle() } label: {
            Label("Matching", systemImage: "slider.horizontal.3")
        }
        .help("Adjust how photos are matched")
        .popover(isPresented: $isPresented, arrowEdge: .bottom) {
            MatchingSettingsView { isPresented = false }
                .tint(Theme.accent)
                #if os(iOS)
                .presentationDetents([.medium, .large])
                #endif
        }
    }
}

private struct MatchingSettingsView: View {
    @EnvironmentObject private var model: AppModel
    let dismiss: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            VStack(alignment: .leading, spacing: 3) {
                Text("Matching").font(.headline)
                Text("Changes apply to the next scan.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }

            setting(.similarity, title: "Visual difference allowed",
                    value: String(format: "%.2f", model.similarityThreshold), step: 0.01, range: 0.05...0.6)
            setting(.time, title: "Taken within", value: formattedTimeWindow, step: 5, range: 5...1800)
            setting(.distance, title: "Taken nearby", value: "\(Int(model.locationRadius)) m", step: 5, range: 10...500)

            HStack {
                Button("Restore Defaults") { model.resetMatching() }
                    .secondaryButton()
                Spacer()
                Button("Scan") {
                    dismiss()
                    model.startScan()
                }
                .primaryButton()
                .disabled(!model.canScan)
            }
        }
        .padding(20)
        #if os(macOS)
        .frame(width: 380)
        #else
        .frame(maxHeight: .infinity, alignment: .top)
        #endif
    }

    private func setting(
        _ setting: MatchingSetting, title: String, value: String, step: Double, range: ClosedRange<Double>
    ) -> some View {
        let nearest = setting.nearestOption(to: model.value(of: setting))
        // Rounds in the binding instead of using `step:`, which draws a tick mark per step on macOS.
        let binding = Binding(
            get: { model.value(of: setting) },
            set: { model.setValue(($0 / step).rounded() * step, of: setting) }
        )
        return VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(title).fontWeight(.medium)
                Spacer()
                Text(value).monospacedDigit().foregroundStyle(.secondary)
            }
            Slider(value: binding, in: range).accessibilityLabel(title)
            HStack(spacing: 12) {
                if setting == .similarity {
                    MatchingExample(setting: setting, level: nearest.level).frame(height: 64)
                }
                Text("For example: \(nearest.example)")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .lineLimit(3, reservesSpace: setting == .similarity)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var formattedTimeWindow: String {
        Duration.seconds(Int(model.timeWindow))
            .formatted(.units(allowed: [.minutes, .seconds], width: .abbreviated))
    }
}
