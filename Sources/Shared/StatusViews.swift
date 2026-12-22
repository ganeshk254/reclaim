import SwiftUI

/// Full-window layout shared by every state that has no photos to show.
struct StatusLayout<Actions: View>: View {
    let title: String
    let message: String
    @ViewBuilder let actions: Actions

    var body: some View {
        VStack(spacing: 0) {
            AppMark(size: 148)
                .accessibilityHidden(true)
            Text(title)
                .font(.system(size: 30, weight: .bold))
                .multilineTextAlignment(.center)
                .padding(.top, 18)
            Text(message)
                .font(.title3)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .lineSpacing(3)
                .frame(maxWidth: 440)
                .padding(.top, 8)
            actions
                .padding(.top, 28)
        }
        .padding(40)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Theme.canvas)
    }
}

struct WelcomeView: View {
    @EnvironmentObject private var model: AppModel
    @EnvironmentObject private var scanner: PhotoLibraryScanner

    var body: some View {
        StatusLayout(
            title: "Keep the best shot",
            message: "Reclaim finds bursts and near-identical photos in your library, so you can keep one and let the rest go."
        ) {
            VStack(spacing: 14) {
                Button(model.hasCompletedSetup ? "Scan Photo Library" : "Get Started") { model.begin() }
                .primaryButton(large: true)
                .keyboardShortcut(.defaultAction)
                Text("Photos are compared on \(DeviceText.thisDevice). Nothing is removed until you confirm.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
        }
        .toolbar {
            if scanner.hasAccess && model.hasCompletedSetup { MatchingButton() }
        }
    }
}

struct AccessDeniedView: View {
    @Environment(\.openURL) private var openURL

    var body: some View {
        StatusLayout(
            title: "Reclaim can’t see your photos",
            message: DeviceText.accessHelp
        ) {
            Button("Open \(DeviceText.settingsName)") { openURL(DeviceText.settingsURL) }
            .primaryButton(large: true)
        }
    }
}

struct ScanningView: View {
    @EnvironmentObject private var scanner: PhotoLibraryScanner

    var body: some View {
        StatusLayout(
            title: "Looking for look-alikes",
            message: scanner.photosScanned == 0
                ? "Reading your photo library…"
                : "Comparing \(photoCount(scanner.photosScanned)). Groups appear as soon as they’re found."
        ) {
            VStack(spacing: 8) {
                ProgressView(value: scanner.scanProgress)
                    .frame(width: 280)
                Text(scanner.scanProgress.formatted(.percent.precision(.fractionLength(0))))
                    .font(.callout)
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
            }
        }
    }
}

/// Removes everything marked so far. Shown in the sidebar during review and at the end.
struct RemoveMarkedButton: View {
    @EnvironmentObject private var model: AppModel
    var large = false

    var body: some View {
        Button { model.removeMarked() } label: {
            Text(model.isRemoving ? "Removing…" : "Remove \(photoCount(model.markedPhotoCount).capitalized)")
                .frame(maxWidth: large ? nil : .infinity)
        }
        .primaryButton(large: large)
        .disabled(model.isRemoving)
    }
}

struct FinishedView: View {
    @EnvironmentObject private var model: AppModel
    @EnvironmentObject private var scanner: PhotoLibraryScanner

    var body: some View {
        StatusLayout(title: title, message: message) {
            if model.marked.isEmpty {
                Button("Scan Again") { model.startScan() }
                    .primaryButton(large: true)
            } else {
                VStack(spacing: 14) {
                    RemoveMarkedButton(large: true)
                    if let error = model.removalError {
                        Text(error).foregroundStyle(Theme.accent)
                    }
                }
            }
        }
    }

    private var title: String {
        if !model.marked.isEmpty { return "Ready to remove \(photoCount(model.markedPhotoCount))" }
        if model.removedCount > 0 { return "\(photoCount(model.removedCount)) removed" }
        if scanner.groupsFound > 0 { return "All groups reviewed" }
        return scanner.ignoredGroups.isEmpty ? "No look-alikes found" : "Nothing new to review"
    }

    private var message: String {
        if !model.marked.isEmpty {
            return "From \(model.markedSummary). \(DeviceText.system) will ask you to confirm, then they stay in Recently Deleted for 30 days."
        }
        if model.removedCount > 0 {
            return "To free the space right away, empty Recently Deleted in Photos."
        }
        if scanner.groupsFound == 0 && !scanner.ignoredGroups.isEmpty {
            return "The only look-alikes found are in \(groupCount(scanner.ignoredGroups.count)) you’re ignoring."
        }
        if scanner.groupsFound == 0 {
            return "None of your \(photoCount(scanner.photosScanned)) matched. Loosen the matching settings to cast a wider net."
        }
        return "You went through \(groupCount(scanner.groupsFound)) and removed nothing."
    }
}
