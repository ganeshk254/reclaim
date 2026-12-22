import SwiftUI

/// Shows the selected group and moves to the next as each one is dealt with, returning to
/// the list after the last.
struct ReviewFlow: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ZStack {
            Theme.canvas.ignoresSafeArea()
            if let group = model.selectedGroup {
                PhoneReviewView(group: group, initialKeep: model.initialKeep(for: group))
                    .id(group.id)
                    .transition(.asymmetric(insertion: .move(edge: .trailing), removal: .move(edge: .leading)))
            }
        }
        .animation(.easeInOut(duration: 0.25), value: model.selectedGroupID)
        .onChange(of: model.selectedGroup == nil) { _, isDone in
            if isDone { dismiss() }
        }
    }
}

private struct PhoneReviewView: View {
    @EnvironmentObject private var model: AppModel
    let group: SimilarGroup

    @State private var keep: Set<String>
    @State private var currentID: String
    @State private var byteCounts: [String: Int64] = [:]

    init(group: SimilarGroup, initialKeep: Set<String>) {
        self.group = group
        _keep = State(initialValue: initialKeep)
        _currentID = State(initialValue: group.photos.first { initialKeep.contains($0.id) }?.id ?? group.photos[0].id)
    }

    private var removing: Set<String> { group.photoIDs.subtracting(keep) }

    var body: some View {
        VStack(spacing: 0) {
            TabView(selection: $currentID) {
                ForEach(group.photos) { photo in
                    PhotoPage(photo: photo, isKept: keep.contains(photo.id)) { toggle(photo) }
                        .tag(photo.id)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .never))
            caption
            strip
            actions
        }
        .navigationTitle(group.photos[0].creationDate.formatted(date: .abbreviated, time: .shortened))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            Menu {
                Button("Keep All", systemImage: "checkmark") { keep = group.photoIDs }
                Menu("Ignore Group", systemImage: "eye.slash") {
                    ForEach(IgnoreDuration.allCases) { duration in
                        Button(duration.title) { model.ignore(group, for: duration) }
                    }
                }
            } label: {
                Label("More", systemImage: "ellipsis")
            }
        }
        .sensoryFeedback(.selection, trigger: keep)
        .task {
            let assets = group.photos.map(\.asset)
            byteCounts = await Task.detached { PhotoFileSize.byteCounts(for: assets) }.value
        }
    }

    private var caption: some View {
        let index = group.photos.firstIndex { $0.id == currentID } ?? 0
        var text = "\(index + 1) of \(group.photos.count)"
        if let bytes = byteCounts[currentID] { text += ", \(bytes.formatted(.byteCount(style: .file)))" }
        return Text(text)
            .font(.subheadline)
            .monospacedDigit()
            .foregroundStyle(.secondary)
            .padding(.vertical, 8)
    }

    private var strip: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(group.photos) { thumbnail($0) }
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 4)
                .frame(minWidth: UIScreen.main.bounds.width)
            }
            .onChange(of: currentID) { _, id in
                withAnimation { proxy.scrollTo(id, anchor: .center) }
            }
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    private func thumbnail(_ photo: PhotoRecord) -> some View {
        let isKept = keep.contains(photo.id)
        let shape = RoundedRectangle(cornerRadius: 8, style: .continuous)
        return Button { withAnimation { currentID = photo.id } } label: {
            AssetThumbnail(asset: photo.asset, targetSize: CGSize(width: 60, height: 60))
                .frame(width: 58, height: 58)
                .saturation(isKept ? 1 : 0.15)
                .opacity(isKept ? 1 : 0.5)
                .clipShape(shape)
                .overlay(alignment: .bottomTrailing) {
                    Image(systemName: isKept ? "checkmark.circle.fill" : "trash.circle.fill")
                        .symbolRenderingMode(.palette)
                        .foregroundStyle(isKept ? .black : .white, isKept ? Theme.paper : Theme.accentFill)
                        .padding(3)
                }
                .overlay(shape.strokeBorder(Color.primary, lineWidth: photo.id == currentID ? 2.5 : 0))
        }
        .buttonStyle(.plain)
        .id(photo.id)
        .accessibilityLabel(isKept ? "Photo, keeping" : "Photo, removing")
    }

    private var actions: some View {
        VStack(spacing: 10) {
            Text(keep.isEmpty ? "You aren’t keeping any photo from this group." : "Tap the photo to keep or remove it.")
                .font(.footnote)
                .foregroundStyle(keep.isEmpty ? AnyShapeStyle(Theme.accent) : AnyShapeStyle(.secondary))
            HStack(spacing: 12) {
                Button { model.skip(group) } label: {
                    Text("Skip").frame(minWidth: 60).padding(.vertical, 5)
                }
                .secondaryButton()
                Button { model.mark(group, removing: removing) } label: {
                    Text(removing.isEmpty ? "Nothing to Remove" : "Mark \(removing.count) for Removal")
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 5)
                }
                .primaryButton()
                .disabled(removing.isEmpty)
            }
        }
        .padding(.horizontal, 20)
        .padding(.top, 10)
        .padding(.bottom, 8)
    }

    private func toggle(_ photo: PhotoRecord) {
        if keep.contains(photo.id) { keep.remove(photo.id) } else { keep.insert(photo.id) }
    }
}

/// One full photo. Pinch to look closer; it springs back on release.
private struct PhotoPage: View {
    let photo: PhotoRecord
    let isKept: Bool
    let toggle: () -> Void

    @GestureState private var zoom: (scale: CGFloat, anchor: UnitPoint) = (1, .center)

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 12, style: .continuous)
        let ratio = CGFloat(max(photo.asset.pixelWidth, 1)) / CGFloat(max(photo.asset.pixelHeight, 1))
        Button(action: toggle) {
            AssetThumbnail(
                asset: photo.asset,
                targetSize: UIScreen.main.bounds.size,
                contentMode: .fit,
                source: .preview,
                allowsDownload: zoom.scale > 1
            )
                .aspectRatio(ratio, contentMode: .fit)
                .saturation(isKept ? 1 : 0.15)
                .opacity(isKept ? 1 : 0.5)
                .clipShape(shape)
                .overlay(alignment: .topLeading) {
                    Label(isKept ? "Keep" : "Remove", systemImage: isKept ? "checkmark" : "trash.fill")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(isKept ? .black : .white)
                        .padding(.horizontal, 11)
                        .padding(.vertical, 6)
                        .background(isKept ? Theme.paper : Theme.accentFill, in: Capsule())
                        .shadow(color: .black.opacity(isKept ? 0.25 : 0), radius: 2, y: 1)
                        .padding(12)
                        .opacity(zoom.scale > 1 ? 0 : 1)
                }
                .scaleEffect(zoom.scale, anchor: zoom.anchor)
                .animation(.easeOut(duration: 0.15), value: isKept)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("photo")
        .simultaneousGesture(
            MagnifyGesture().updating($zoom) { value, state, _ in
                state = (min(max(value.magnification, 1), 6), value.startAnchor)
            }
        )
        .padding(.horizontal, 16)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
