import SwiftUI

struct GroupListView: View {
    @EnvironmentObject private var model: AppModel
    @EnvironmentObject private var scanner: PhotoLibraryScanner
    @Environment(\.openURL) private var openURL
    @State private var isReviewing = false

    var body: some View {
        NavigationStack {
            List {
                if scanner.groups.isEmpty && !scanner.isScanning { reviewedNote }
                if model.savings.photoCount > 0 && !scanner.groups.isEmpty { savingsNote }
                groupSections
                if !model.marked.isEmpty { markedSection }
                if !scanner.ignoredGroups.isEmpty { ignoredSection }
                if scanner.authState == .limited { limitedNote }
            }
            .listStyle(.insetGrouped)
            .scrollContentBackground(.hidden)
            .background(Theme.canvas)
            .navigationTitle(scanner.groups.isEmpty ? "Reclaim" : "\(groupCount(scanner.groups.count)) to review")
            .toolbar {
                Menu {
                    Picker("Sort by", selection: $model.sortOrder) {
                        ForEach(GroupSortOrder.allCases) { Text($0.rawValue).tag($0) }
                    }
                } label: {
                    Label("Sort", systemImage: "arrow.up.arrow.down")
                }
                MatchingButton()
                Button { model.startScan() } label: { Label("Scan Again", systemImage: "arrow.clockwise") }
                    .disabled(!model.canScan)
            }
            .safeAreaInset(edge: .bottom, spacing: 0) { footer }
            .navigationDestination(isPresented: $isReviewing) { ReviewFlow() }
        }
    }

    @ViewBuilder
    private var groupSections: some View {
        switch model.sortOrder {
        case .date:
            ForEach(DaySection.sections(scanner.groups)) { section in
                Section(section.title) {
                    ForEach(section.groups) { row($0, showsDate: false) }
                }
            }
        case .count:
            Section {
                ForEach(model.sortedGroups) { row($0, showsDate: true) }
            }
        }
    }

    private func row(_ group: SimilarGroup, showsDate: Bool) -> some View {
        Button {
            model.selectedGroupID = group.id
            isReviewing = true
        } label: {
            HStack(spacing: 14) {
                PhotoStack(group: group)
                VStack(alignment: .leading, spacing: 2) {
                    Text(photoCount(group.photos.count)).fontWeight(.medium)
                    Text(group.timeText(showsDate: showsDate))
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.tertiary)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .listRowBackground(Theme.surface)
    }

    private var markedSection: some View {
        Section("Marked") {
            ForEach(model.marked) { mark in
                setAsideRow(mark.group, title: "Removing \(mark.removing.count) of \(mark.group.photos.count)", action: "Undo") {
                    model.undoMark(mark)
                }
                .disabled(model.isRemoving)
            }
        }
    }

    private var ignoredSection: some View {
        Section("Ignored") {
            ForEach(scanner.ignoredGroups) { group in
                setAsideRow(group, title: group.ignoredText(until: scanner.ignoreEnd(of: group)), action: "Stop Ignoring") {
                    scanner.stopIgnoring(group)
                }
            }
        }
    }

    private func setAsideRow(
        _ group: SimilarGroup, title: String, action: String, perform: @escaping () -> Void
    ) -> some View {
        HStack(spacing: 14) {
            PhotoStack(group: group).saturation(0.2).opacity(0.7)
            Text(title).foregroundStyle(.secondary)
            Spacer()
            Button(action, action: perform)
                .font(.subheadline.weight(.medium))
                .foregroundStyle(Theme.accent)
                .buttonStyle(.borderless)
        }
        .listRowBackground(Theme.surface)
    }

    private var savingsNote: some View {
        Section {
            Text(model.savings.text)
                .monospacedDigit()
                .foregroundStyle(.secondary)
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets(top: 0, leading: 4, bottom: 0, trailing: 4))
        }
    }

    private var reviewedNote: some View {
        Section {
            VStack(alignment: .leading, spacing: 4) {
                Text(model.marked.isEmpty ? "Nothing new to review" : "All groups reviewed").font(.headline)
                Text(model.marked.isEmpty
                     ? "The only look-alikes found are in groups you’re ignoring."
                     : "Remove the marked photos below, or undo any you want to look at again.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            .listRowBackground(Theme.surface)
        }
    }

    private var limitedNote: some View {
        Section {
            VStack(alignment: .leading, spacing: 6) {
                Text("Reclaim can only see the photos you selected.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                Button("Allow Full Access in Settings") { openURL(DeviceText.settingsURL) }
                    .font(.subheadline.weight(.medium))
                    .buttonStyle(.borderless)
            }
            .listRowBackground(Theme.surface)
        }
    }

    @ViewBuilder
    private var footer: some View {
        if scanner.isScanning || !model.marked.isEmpty || model.removedCount > 0 {
            VStack(spacing: 10) {
                if scanner.isScanning {
                    ProgressView(value: scanner.scanProgress) {
                        Text("Scanning, \(scanner.scanProgress.formatted(.percent.precision(.fractionLength(0)))). Keep Reclaim open.")
                    }
                }
                if !model.marked.isEmpty {
                    Text("Marked in \(model.markedSummary)")
                    RemoveMarkedButton()
                } else if model.removedCount > 0 {
                    Text("\(photoCount(model.removedCount)) removed so far")
                }
                if let error = model.removalError {
                    Text(error).foregroundStyle(Theme.accent)
                }
            }
            .font(.subheadline)
            .monospacedDigit()
            .foregroundStyle(.secondary)
            .frame(maxWidth: .infinity)
            .padding(.horizontal, 20)
            .padding(.vertical, 12)
            .background(Theme.surface.ignoresSafeArea())
            .overlay(alignment: .top) { Divider() }
        }
    }
}
