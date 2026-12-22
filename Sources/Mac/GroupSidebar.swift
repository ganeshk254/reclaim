import SwiftUI

struct GroupSidebar: View {
    @EnvironmentObject private var model: AppModel
    @EnvironmentObject private var scanner: PhotoLibraryScanner

    @AppStorage("showsMarkedGroups") private var showsMarked = true
    @AppStorage("showsIgnoredGroups") private var showsIgnored = true

    var body: some View {
        VStack(spacing: 0) {
            header
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 2) {
                        switch model.sortOrder {
                        case .date:
                            ForEach(DaySection.sections(scanner.groups)) { section in
                                Text(section.title)
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(.secondary)
                                    .padding(.horizontal, 8)
                                    .padding(.top, 14)
                                    .padding(.bottom, 4)
                                    .accessibilityAddTraits(.isHeader)
                                ForEach(section.groups) { row($0, showsDate: false) }
                            }
                        case .count:
                            ForEach(model.sortedGroups) { row($0, showsDate: true) }
                                .padding(.top, 4)
                        }
                        if !model.marked.isEmpty { markedSection }
                        if !scanner.ignoredGroups.isEmpty { ignoredSection }
                    }
                    .padding(.horizontal, 10)
                    .padding(.bottom, 12)
                }
                .onChange(of: model.selectedGroupID) { _, id in
                    guard let id else { return }
                    withAnimation(.easeOut(duration: 0.2)) { proxy.scrollTo(id) }
                }
            }
            footer
        }
    }

    private var header: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text("\(groupCount(scanner.groups.count)) to review")
                    .font(.headline)
                if model.savings.photoCount > 0 && !scanner.groups.isEmpty {
                    Text(model.savings.text)
                        .font(.callout)
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                        .help("If you keep one photo from each group. Sizes are of the full originals.")
                }
            }
            Spacer()
            Menu {
                Picker("Sort by", selection: $model.sortOrder) {
                    ForEach(GroupSortOrder.allCases) { Text($0.rawValue).tag($0) }
                }
                .pickerStyle(.inline)
            } label: {
                Image(systemName: "arrow.up.arrow.down")
                    .foregroundStyle(Theme.accent)
                    .padding(4)
                    .contentShape(Rectangle())
            }
            .menuStyle(.button)
            .bareButton(cornerRadius: 5)
            .menuIndicator(.hidden)
            .fixedSize()
            .help("Sort groups")
            .accessibilityLabel("Sort groups")
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 8)
    }

    @ViewBuilder
    private var footer: some View {
        // Once nothing is left to review, the main pane offers the removal instead.
        let offersRemoval = !model.marked.isEmpty && (!scanner.groups.isEmpty || scanner.isScanning)
        if scanner.isScanning || offersRemoval || model.removedCount > 0 {
            VStack(alignment: .leading, spacing: 12) {
                Divider()
                Group {
                    if scanner.isScanning {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("Still scanning, \(scanner.scanProgress.formatted(.percent.precision(.fractionLength(0))))")
                            ProgressView(value: scanner.scanProgress)
                        }
                    }
                    if offersRemoval {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Marked in \(model.markedSummary)")
                            RemoveMarkedButton()
                            if let error = model.removalError {
                                Text(error).foregroundStyle(Theme.accent)
                            }
                        }
                    } else if model.removedCount > 0 {
                        Text("\(photoCount(model.removedCount)) removed so far")
                    }
                }
                .padding(.horizontal, 18)
            }
            .font(.callout)
            .monospacedDigit()
            .foregroundStyle(.secondary)
            .padding(.bottom, 14)
        }
    }

    @ViewBuilder
    private var markedSection: some View {
        sectionToggle("Marked (\(model.marked.count))", isExpanded: $showsMarked)
        if showsMarked {
            ForEach(model.marked) { mark in
                SetAsideRow(
                    group: mark.group,
                    title: "Removing \(mark.removing.count) of \(mark.group.photos.count)",
                    actionTitle: "Undo"
                ) { model.undoMark(mark) }
                .disabled(model.isRemoving)
            }
        }
    }

    @ViewBuilder
    private var ignoredSection: some View {
        sectionToggle("Ignored (\(scanner.ignoredGroups.count))", isExpanded: $showsIgnored)
        if showsIgnored {
            ForEach(scanner.ignoredGroups) { group in
                SetAsideRow(group: group, title: group.ignoredText(until: scanner.ignoreEnd(of: group)), actionTitle: "Stop Ignoring") {
                    scanner.stopIgnoring(group)
                }
            }
        }
    }

    private func sectionToggle(_ title: String, isExpanded: Binding<Bool>) -> some View {
        Button { isExpanded.wrappedValue.toggle() } label: {
            HStack(spacing: 6) {
                Text(title)
                Image(systemName: "chevron.right")
                    .font(.caption.weight(.semibold))
                    .rotationEffect(.degrees(isExpanded.wrappedValue ? 90 : 0))
                Spacer()
            }
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(.secondary)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .contentShape(Rectangle())
        }
        .bareButton(cornerRadius: 6)
        .padding(.top, 16)
    }

    private func row(_ group: SimilarGroup, showsDate: Bool) -> some View {
        GroupRow(group: group, isSelected: group.id == model.selectedGroupID, showsDate: showsDate) {
            model.selectedGroupID = group.id
        }
        .id(group.id)
    }

}

private struct GroupRow: View {
    let group: SimilarGroup
    let isSelected: Bool
    let showsDate: Bool
    let select: () -> Void

    @State private var isHovered = false

    var body: some View {
        Button(action: select) {
            HStack(spacing: 12) {
                PhotoStack(group: group)
                VStack(alignment: .leading, spacing: 2) {
                    Text(photoCount(group.photos.count))
                        .fontWeight(.medium)
                    Text(group.timeText(showsDate: showsDate))
                        .font(.callout)
                        .foregroundStyle(isSelected ? AnyShapeStyle(.white.opacity(0.88)) : AnyShapeStyle(.secondary))
                        .lineLimit(1)
                }
                Spacer(minLength: 0)
            }
            .foregroundStyle(isSelected ? AnyShapeStyle(.white) : AnyShapeStyle(.primary))
            .padding(8)
            .background(background, in: RoundedRectangle(cornerRadius: 9, style: .continuous))
            .contentShape(Rectangle())
        }
        .bareButton(cornerRadius: 9)
        .onHover { isHovered = $0 }
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private var background: Color {
        isSelected ? Theme.accentFill : Color.primary.opacity(isHovered ? 0.06 : 0)
    }

}

/// A group that is out of the review list but can be brought back.
private struct SetAsideRow: View {
    let group: SimilarGroup
    let title: String
    let actionTitle: String
    let action: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            PhotoStack(group: group)
                .saturation(0.2)
                .opacity(0.7)
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                Button(actionTitle, action: action)
                    .font(.callout.weight(.medium))
                    .foregroundStyle(Theme.accent)
                    .bareButton(cornerRadius: 4)
            }
            Spacer(minLength: 0)
        }
        .padding(8)
    }
}

