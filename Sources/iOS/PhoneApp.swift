import SwiftUI

@main
struct PhoneApp: App {
    @StateObject private var model = AppModel()

    var body: some Scene {
        WindowGroup {
            PhoneRootView()
                .environmentObject(model)
                .environmentObject(model.scanner)
                .tint(Theme.accent)
        }
    }
}

private struct PhoneRootView: View {
    @EnvironmentObject private var model: AppModel
    @EnvironmentObject private var scanner: PhotoLibraryScanner
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        content
            .onAppear { model.didBecomeActive() }
            .onChange(of: scenePhase) { _, phase in
                if phase == .active { model.didBecomeActive() }
            }
            // iOS suspends the app when the screen locks, which would stall a long scan.
            .onChange(of: scanner.isScanning) { _, isScanning in
                UIApplication.shared.isIdleTimerDisabled = isScanning
            }
    }

    @ViewBuilder
    private var content: some View {
        if model.isSettingUp {
            PhoneSetupView()
        } else if scanner.authState == .denied {
            AccessDeniedView()
        } else if !scanner.hasAccess {
            WelcomeView()
        } else if !scanner.groups.isEmpty || !scanner.ignoredGroups.isEmpty || !model.marked.isEmpty {
            GroupListView()
        } else if scanner.isScanning {
            ScanningView()
        } else {
            NavigationStack {
                if scanner.hasScanned || model.removedCount > 0 {
                    FinishedView().toolbar { MatchingButton() }
                } else {
                    WelcomeView()
                }
            }
        }
    }
}
