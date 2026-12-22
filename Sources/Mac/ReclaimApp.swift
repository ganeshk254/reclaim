import SwiftUI

@main
struct ReclaimApp: App {
    @StateObject private var model = AppModel()

    var body: some Scene {
        Window("Reclaim", id: "main") {
            ContentView()
                .environmentObject(model)
                .environmentObject(model.scanner)
                .frame(minWidth: 960, minHeight: 640)
                .tint(Theme.accent)
        }
        .defaultSize(width: 1180, height: 780)
        .windowToolbarStyle(.unified)
        .commands {
            CommandGroup(replacing: .undoRedo) {
                Button("Undo Mark") { model.undoLastMark() }
                    .keyboardShortcut("z")
                    .disabled(model.marked.isEmpty || model.isRemoving)
            }
            CommandMenu("Review") {
                Button("Scan Library") { model.startScan() }
                    .keyboardShortcut("r")
                    .disabled(!model.canScan)
                Divider()
                Button("Next Group") { model.moveSelection(by: 1) }
                    .keyboardShortcut(.downArrow)
                    .disabled(model.selectedGroupID == nil)
                Button("Previous Group") { model.moveSelection(by: -1) }
                    .keyboardShortcut(.upArrow)
                    .disabled(model.selectedGroupID == nil)
            }
        }
    }
}
