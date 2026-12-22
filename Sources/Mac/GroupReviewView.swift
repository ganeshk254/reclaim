import SwiftUI
import Photos

struct GroupReviewView: View {
    let group: SimilarGroup
    let thumbnailSize: Double
    let onIgnore: (IgnoreDuration) -> Void
    let onSkip: () -> Void
    /// Called with the photos to remove once the choices for this group are final.
    let onMark: (Set<String>) -> Void

    @State private var keep: Set<String>
    @State private var hoveredPhotoID: String?
    @State private var previewPhoto: PhotoRecord?
    @State private var byteCounts: [String: Int64] = [:]
    @FocusState private var isFocused: Bool

    init(
        group: SimilarGroup,
        thumbnailSize: Double,
        initialKeep: Set<String>,
        onIgnore: @escaping (IgnoreDuration) -> Void,
        onSkip: @escaping () -> Void,
        onMark: @escaping (Set<String>) -> Void
    ) {
        self.group = group
        self.thumbnailSize = thumbnailSize
        self.onIgnore = onIgnore
        self.onSkip = onSkip
        self.onMark = onMark
        _keep = State(initialValue: initialKeep)
    }

    private var toDelete: [PhotoRecord] {
        group.photos.filter { !keep.contains($0.id) }
    }

    private var bytesToDelete: Int64 {
        toDelete.reduce(0) { $0 + (byteCounts[$1.id] ?? 0) }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                header
                LazyVGrid(
                    columns: [GridItem(.adaptive(minimum: thumbnailSize), spacing: 18)],
                    spacing: 20
                ) {
                    ForEach(group.photos) { photo in
                        PhotoTile(
                            photo: photo,
                            byteCount: byteCounts[photo.id],
                            isKept: keep.contains(photo.id),
                            size: thumbnailSize,
                            toggle: { toggle(photo) },
                            preview: { previewPhoto = photo },
                            onHover: { hovering in
                                if hovering {
                                    hoveredPhotoID = photo.id
                                } else if hoveredPhotoID == photo.id {
                                    hoveredPhotoID = nil
                                }
                            }
                        )
                    }
                }
            }
            .padding(24)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) { actionBar }
        .focusable()
        .focusEffectDisabled()
        .focused($isFocused)
        .onAppear { isFocused = true }
        .onKeyPress(.space) {
            if previewPhoto != nil {
                previewPhoto = nil
                return .handled
            }
            guard let hoveredPhotoID, let photo = group.photos.first(where: { $0.id == hoveredPhotoID }) else {
                return .ignored
            }
            previewPhoto = photo
            return .handled
        }
        .onKeyPress(.escape) {
            guard previewPhoto != nil else { return .ignored }
            previewPhoto = nil
            return .handled
        }
        .onKeyPress(.leftArrow) { step(by: -1) }
        .onKeyPress(.rightArrow) { step(by: 1) }
        .overlay {
            if let previewPhoto, let index = group.photos.firstIndex(of: previewPhoto) {
                FullSizePreviewView(
                    photo: previewPhoto,
                    index: index,
                    total: group.photos.count,
                    isKept: keep.contains(previewPhoto.id),
                    toggle: { toggle(previewPhoto) },
                    onPrevious: index > 0 ? { step(by: -1) } : nil,
                    onNext: index < group.photos.count - 1 ? { step(by: 1) } : nil,
                    dismiss: { self.previewPhoto = nil }
                )
            }
        }
        .task {
            let assets = group.photos.map(\.asset)
            byteCounts = await Task.detached { PhotoFileSize.byteCounts(for: assets) }.value
        }
    }

    private var header: some View {
        HStack(alignment: .firstTextBaseline) {
            VStack(alignment: .leading, spacing: 4) {
                Text(group.photos[0].creationDate.formatted(.dateTime.weekday(.wide).day().month(.wide).year()))
                    .font(.title2.weight(.bold))
                Text("\(photoCount(group.photos.count)) \(group.isBurst ? "from one burst" : "that look alike"). Click a photo to keep or remove it.")
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Button("Keep All") { keep = Set(group.photos.map(\.id)) }
                .secondaryButton()
                .disabled(toDelete.isEmpty)
        }
    }

    private var actionBar: some View {
        VStack(spacing: 0) {
            Divider()
            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(summary)
                        .fontWeight(.semibold)
                        .monospacedDigit()
                    if keep.isEmpty {
                        Text("You aren’t keeping any photo from this group.")
                            .foregroundStyle(Theme.accent)
                    } else {
                        Text("Marked photos stay in your library until you click Remove.")
                            .foregroundStyle(.secondary)
                    }
                }
                .font(.callout)
                Spacer()
                Menu {
                    ForEach(IgnoreDuration.allCases) { duration in
                        Button(duration.title) { onIgnore(duration) }
                    }
                } label: {
                    HStack(spacing: 5) {
                        Text("Ignore")
                        Image(systemName: "chevron.down").font(.caption.weight(.semibold))
                    }
                }
                .menuStyle(.button)
                .menuIndicator(.hidden)
                .secondaryButton()
                .fixedSize()
                .help("Hide this group from future scans")
                Button("Skip") { onSkip() }
                    .secondaryButton()
                    .help("Leave this group for the next scan")
                Button(toDelete.isEmpty ? "Nothing to Remove" : "Mark \(toDelete.count) for Removal") {
                    onMark(Set(toDelete.map(\.id)))
                }
                .primaryButton()
                .disabled(toDelete.isEmpty)
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 14)
        }
        .background(Theme.surface)
    }

    private var summary: String {
        var text = "Keeping \(keep.count), removing \(toDelete.count)"
        if bytesToDelete > 0 {
            text += " (\(bytesToDelete.formatted(.byteCount(style: .file))))"
        }
        return text
    }

    private func toggle(_ photo: PhotoRecord) {
        if keep.contains(photo.id) {
            keep.remove(photo.id)
        } else {
            keep.insert(photo.id)
        }
    }

    @discardableResult
    private func step(by delta: Int) -> KeyPress.Result {
        guard let previewPhoto, let idx = group.photos.firstIndex(of: previewPhoto) else {
            return .ignored
        }
        let newIndex = idx + delta
        guard group.photos.indices.contains(newIndex) else { return .handled }
        self.previewPhoto = group.photos[newIndex]
        hoveredPhotoID = group.photos[newIndex].id
        return .handled
    }
}

private struct PhotoTile: View {
    let photo: PhotoRecord
    let byteCount: Int64?
    let isKept: Bool
    let size: CGFloat
    let toggle: () -> Void
    let preview: () -> Void
    let onHover: (Bool) -> Void

    @State private var isHovered = false
    private let shape = RoundedRectangle(cornerRadius: 10, style: .continuous)

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            Button(action: toggle) {
                AssetThumbnail(asset: photo.asset, targetSize: CGSize(width: size, height: size))
                    .aspectRatio(1, contentMode: .fit)
                    .saturation(isKept ? 1 : 0.15)
                    .opacity(isKept ? 1 : 0.45)
                    .clipShape(shape)
                    .overlay(shape.strokeBorder(isKept ? Color.primary.opacity(0.75) : Theme.hairline,
                                                lineWidth: isKept ? 2.5 : 1))
                    .overlay(alignment: .topLeading) { badge.padding(10) }
                    .contentShape(shape)
            }
            .bareButton(cornerRadius: 10)
            .overlay(alignment: .topTrailing) {
                Button(action: preview) {
                    Image(systemName: "arrow.up.left.and.arrow.down.right")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(.white)
                        .frame(width: 26, height: 26)
                        .background(.black.opacity(0.6), in: Circle())
                }
                .bareButton(cornerRadius: 13)
                .padding(10)
                .opacity(isHovered ? 1 : 0)
                .help("View full size (Space)")
                .accessibilityLabel("View full size")
            }

            HStack {
                Text(photo.creationDate.formatted(date: .omitted, time: .standard))
                Spacer()
                Text(byteCount?.formatted(.byteCount(style: .file))
                     ?? "\(photo.asset.pixelWidth) × \(photo.asset.pixelHeight)")
            }
            .font(.callout)
            .monospacedDigit()
            .lineLimit(1)
            .foregroundStyle(.secondary)
        }
        .animation(.easeOut(duration: 0.15), value: isKept)
        .help("\(photo.asset.pixelWidth) × \(photo.asset.pixelHeight)")
        .onHover {
            isHovered = $0
            onHover($0)
        }
    }

    private var badge: some View {
        Label(isKept ? "Keep" : "Remove", systemImage: isKept ? "checkmark" : "trash.fill")
            .font(.callout.weight(.semibold))
            .foregroundStyle(isKept ? .black : .white)
            .padding(.horizontal, 9)
            .padding(.vertical, 4)
            .background(isKept ? Theme.paper : Theme.accentFill, in: Capsule())
            .shadow(color: .black.opacity(isKept ? 0.25 : 0), radius: 2, y: 1)
    }
}

private struct FullSizePreviewView: View {
    let photo: PhotoRecord
    let index: Int
    let total: Int
    let isKept: Bool
    let toggle: () -> Void
    let onPrevious: (() -> Void)?
    let onNext: (() -> Void)?
    let dismiss: () -> Void

    @State private var image: NSImage?

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("\(index + 1) of \(total)")
                    .monospacedDigit()
                    .foregroundStyle(.white.opacity(0.8))
                Spacer()
                Button(action: dismiss) {
                    Image(systemName: "xmark")
                        .font(.body.weight(.bold))
                        .frame(width: 32, height: 32)
                        .background(.white.opacity(0.16), in: Circle())
                }
                .bareButton(cornerRadius: 16)
                .help("Close (Esc)")
                .accessibilityLabel("Close")
            }

            HStack(spacing: 16) {
                navButton("chevron.left", label: "Previous photo", action: onPrevious)
                ZStack {
                    if let image {
                        Image(nsImage: image)
                            .resizable()
                            .aspectRatio(contentMode: .fit)
                    } else {
                        ProgressView().controlSize(.large)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                navButton("chevron.right", label: "Next photo", action: onNext)
            }
            .padding(.vertical, 14)

            Button(action: toggle) {
                Label(isKept ? "Keeping" : "Removing", systemImage: isKept ? "checkmark" : "trash.fill")
                    .font(.body.weight(.semibold))
                    .foregroundStyle(isKept ? .black : .white)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 8)
                    .background(isKept ? Theme.paper : Theme.accentFill, in: Capsule())
            }
            .bareButton(cornerRadius: 18)
            .help(isKept ? "Click to remove this photo" : "Click to keep this photo")
        }
        .foregroundStyle(.white)
        .padding(20)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background {
            Color(white: 0.07).onTapGesture(perform: dismiss)
        }
        .environment(\.colorScheme, .dark)
        .task(id: photo.id) {
            // Clear first: showing the previous photo while this one downloads from iCloud
            // would invite removing the wrong one.
            image = nil
            let loaded = await loadFullSize()
            if !Task.isCancelled { image = loaded }
        }
    }

    private func loadFullSize() async -> NSImage? {
        #if DEBUG
        if let sample = photo.asset as? SampleAsset { return sample.image }
        #endif
        let options = PHImageRequestOptions()
        options.deliveryMode = .highQualityFormat
        options.isNetworkAccessAllowed = true
        options.resizeMode = .none
        return await withCheckedContinuation { continuation in
            PHImageManager.default().requestImage(
                for: photo.asset,
                targetSize: PHImageManagerMaximumSize,
                contentMode: .aspectFit,
                options: options
            ) { image, _ in
                continuation.resume(returning: image)
            }
        }
    }

    private func navButton(_ systemImage: String, label: String, action: (() -> Void)?) -> some View {
        Button { action?() } label: {
            Image(systemName: systemImage)
                .font(.title2.weight(.semibold))
                .frame(width: 44, height: 44)
                .background(.white.opacity(0.14), in: Circle())
        }
        .bareButton(cornerRadius: 22)
        .opacity(action == nil ? 0 : 1)
        .disabled(action == nil)
        .accessibilityLabel(label)
    }
}
