import SwiftUI
import Photos

struct AssetThumbnail: View {
    enum Source {
        /// Small images for grids and strips. Falls back to iCloud when needed.
        case thumbnail
        /// Full-screen photo. Tries what's on the device first, and downloads from iCloud when there's nothing local
        /// (or earlier, once `allowsDownload` is set, for more detail).
        case preview
    }

    let asset: PHAsset
    var targetSize: CGSize = CGSize(width: 300, height: 300)
    var contentMode: ContentMode = .fill
    var source: Source = .thumbnail
    /// For `.preview`: set when the user wants more detail (for example, zooming in). Once set, it stays set.
    var allowsDownload = false

    @Environment(\.displayScale) private var displayScale
    @State private var image: PlatformImage?
    @State private var downloadAllowed = false
    @State private var downloadingFromCloud = false
    @State private var downloadFailed = false
    @State private var attempt = 0

    private var mayDownload: Bool { source == .thumbnail || downloadAllowed }

    var body: some View {
        // The overlay keeps the image from influencing layout, whatever its aspect ratio.
        Rectangle()
            .fill(Color.primary.opacity(contentMode == .fill ? 0.06 : 0))
            .overlay {
                if let image {
                    Image(platformImage: image)
                        .resizable()
                        .aspectRatio(contentMode: contentMode)
                } else if downloadFailed {
                    Button {
                        downloadFailed = false
                        attempt += 1
                    } label: {
                        Image(systemName: "icloud.and.arrow.down")
                            .font(.title2)
                            .foregroundStyle(.secondary)
                            .padding(24)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Couldn't download from iCloud. Tap to try again.")
                } else if downloadingFromCloud {
                    ProgressView()
                        .accessibilityLabel("Downloading from iCloud")
                }
            }
            .clipped()
            .onChange(of: allowsDownload) { _, wanted in
                if wanted { downloadAllowed = true }
            }
            .task(id: "\(asset.localIdentifier)|\(mayDownload)|\(attempt)") {
                #if DEBUG
                if let sample = asset as? SampleAsset {
                    image = sample.image
                    return
                }
                #endif
                await load(network: mayDownload)
            }
    }

    /// Asks Photos for the image and waits until the final version arrives or the request is cancelled.
    private func load(network: Bool) async {
        let pixelSize = CGSize(width: targetSize.width * displayScale, height: targetSize.height * displayScale)
        let options = PHImageRequestOptions()
        options.isNetworkAccessAllowed = network
        options.resizeMode = .fast
        // Grids take a quick low-quality pass first. The preview asks only for the final image, so it never looks blurry.
        options.deliveryMode = source == .thumbnail ? .opportunistic : .highQualityFormat
        let request = ImageRequest()
        await withTaskCancellationHandler {
            await withCheckedContinuation { continuation in
                guard request.begin(continuation) else { return }
                let id = PHImageManager.default().requestImage(
                    for: asset,
                    targetSize: pixelSize,
                    contentMode: contentMode == .fill ? .aspectFill : .aspectFit,
                    options: options
                ) { img, info in
                    let degraded = info?[PHImageResultIsDegradedKey] as? Bool ?? false
                    let cancelled = info?[PHImageCancelledKey] as? Bool ?? false
                    DispatchQueue.main.async {
                        if let img {
                            self.image = img
                            self.downloadingFromCloud = false
                            self.downloadFailed = false
                        } else if !network && !cancelled {
                            // Nothing usable on the device. Photos doesn't always flag this as "in iCloud"
                            // (`inCloud` is only informational here), so any empty answer means fetch it.
                            // The user is looking at this photo.
                            self.downloadingFromCloud = true
                            self.downloadAllowed = true
                        } else if network && !cancelled {
                            self.downloadingFromCloud = false
                            self.downloadFailed = true
                        }
                    }
                    if !degraded { request.finish() }
                }
                request.track(id)
            }
        } onCancel: {
            request.cancel()
        }
    }
}

/// Connects a Photos request to its Swift task, so leaving the screen cancels the download.
/// Photos can answer before `requestImage` returns, and cancelling can happen at any moment,
/// so whoever takes the continuation out first is the only one to resume it.
private final class ImageRequest: @unchecked Sendable {
    private let lock = NSLock()
    private var requestID = PHInvalidImageRequestID
    private var continuation: CheckedContinuation<Void, Never>?
    private var isCancelled = false

    /// Call before asking Photos. Returns false, with the task already resumed, if it was cancelled first.
    func begin(_ continuation: CheckedContinuation<Void, Never>) -> Bool {
        let proceed = lock.withLock {
            if !isCancelled { self.continuation = continuation }
            return !isCancelled
        }
        if !proceed { continuation.resume() }
        return proceed
    }

    func track(_ id: PHImageRequestID) {
        let cancelNow = lock.withLock {
            requestID = id
            return isCancelled
        }
        if cancelNow { PHImageManager.default().cancelImageRequest(id) }
    }

    func finish() { takeContinuation()?.resume() }

    func cancel() {
        let id = lock.withLock {
            isCancelled = true
            return requestID
        }
        if id != PHInvalidImageRequestID { PHImageManager.default().cancelImageRequest(id) }
        takeContinuation()?.resume()
    }

    private func takeContinuation() -> CheckedContinuation<Void, Never>? {
        lock.withLock {
            defer { continuation = nil }
            return continuation
        }
    }
}
