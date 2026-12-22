import SwiftUI
import Photos

struct ContentView: View {
    @EnvironmentObject private var model: AppModel
    @EnvironmentObject private var scanner: PhotoLibraryScanner
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        content
            .onAppear { model.didBecomeActive() }
            .onChange(of: scenePhase) { _, phase in
                if phase == .active { model.didBecomeActive() }
            }
    }

    @ViewBuilder
    private var content: some View {
        if model.isSettingUp {
            SetupView()
        } else if !scanner.hasAccess {
            if scanner.authState == .denied {
                AccessDeniedView()
            } else {
                WelcomeView()
            }
        } else if !scanner.groups.isEmpty || !scanner.ignoredGroups.isEmpty || !model.marked.isEmpty {
            ReviewWorkspace()
        } else if scanner.isScanning {
            ScanningView()
        } else if scanner.hasScanned || model.removedCount > 0 {
            FinishedView().toolbar { MatchingButton() }
        } else {
            WelcomeView()
        }
    }
}

/// Sidebar of groups plus the photos of the selected one.
private struct ReviewWorkspace: View {
    @EnvironmentObject private var model: AppModel
    @EnvironmentObject private var scanner: PhotoLibraryScanner
    @AppStorage("thumbnailSize") private var thumbnailSize = 210.0

    var body: some View {
        NavigationSplitView {
            GroupSidebar()
                .navigationSplitViewColumnWidth(min: 250, ideal: 280, max: 360)
        } detail: {
            Group {
                if let group = model.selectedGroup {
                    GroupReviewView(
                        group: group,
                        thumbnailSize: thumbnailSize,
                        initialKeep: model.initialKeep(for: group),
                        onIgnore: { model.ignore(group, for: $0) },
                        onSkip: { model.skip(group) },
                        onMark: { model.mark(group, removing: $0) }
                    )
                    .id(group.id)
                } else if scanner.groups.isEmpty {
                    // Only marked or ignored groups are left; the sidebar stays so they can be brought back.
                    if scanner.isScanning { ScanningView() } else { FinishedView() }
                } else {
                    ContentUnavailableView(
                        "No Group Selected",
                        systemImage: "photo.stack",
                        description: Text("Pick a group from the sidebar to review it.")
                    )
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Theme.canvas)
            .toolbar {
                ToolbarItemGroup(placement: .primaryAction) {
                    HStack(spacing: 6) {
                        Image(systemName: "square.grid.3x3").foregroundStyle(.secondary)
                        Slider(value: $thumbnailSize, in: 130...380)
                            .controlSize(.small)
                            .frame(width: 100)
                            .accessibilityLabel("Thumbnail size")
                        Image(systemName: "square").foregroundStyle(.secondary)
                    }
                    .font(.caption)
                    .padding(.horizontal, 8)
                    .help("Thumbnail size")

                    MatchingButton()

                    Button { model.startScan() } label: {
                        Label("Scan Again", systemImage: "arrow.clockwise")
                    }
                    .help("Scan the library again")
                    .disabled(!model.canScan)
                }
            }
        }
    }
}

