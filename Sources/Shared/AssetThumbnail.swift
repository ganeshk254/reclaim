import SwiftUI
import Photos

struct AssetThumbnail: View {
    enum Source {
        /// Small images for grids and strips. Falls back to iCloud when needed.
        case thumbnail
        /// Full-screen photo. Shows what's on the device and only downloads once `allowsDownload` is set.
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
    @State private var unavailableInCloud = false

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
                } else if unavailableInCloud {
                    Image(systemName: "icloud.and.arrow.down")
                        .font(.title2)
                        .foregroundStyle(.secondary)
                        .accessibilityLabel("Only in iCloud. Pinch to download.")
                }
            }
            .clipped()
            .onChange(of: allowsDownload) { _, wanted in
                if wanted { downloadAllowed = true }
            }
            .task(id: "\(asset.localIdentifier)|\(mayDownload)") {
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
                let id = PHImageManager.default().requestImage(
                    for: asset,
                    targetSize: pixelSize,
                    contentMode: contentMode == .fill ? .aspectFill : .aspectFit,
                    options: options
                ) { img, info in
                    let degraded = info?[PHImageResultIsDegradedKey] as? Bool ?? false
                    let inCloud = info?[PHImageResultIsInCloudKey] as? Bool ?? false
                    DispatchQueue.main.async {
                        if let img {
                            self.image = img
                            self.unavailableInCloud = false
                        } else if inCloud && !network {
                            self.unavailableInCloud = true
                        }
                    }
                    if !degraded { request.finish(continuation) }
                }
                request.track(id, continuation: continuation)
            }
        } onCancel: {
            request.cancel()
        }
    }
}

/// Connects a Photos request to its Swift task, so leaving the screen cancels the download.
private final class ImageRequest {
    private let lock = NSLock()
    private var requestID = PHInvalidImageRequestID
    private var continuation: CheckedContinuation<Void, Never>?
    private var finished = false
    private var cancelled = false

    /// Records the request and resumes the waiting task if it was cancelled before Photos returned.
    func track(_ id: PHImageRequestID, continuation: CheckedContinuation<Void, Never>) {
        lock.lock()
        requestID = id
        self.continuation = continuation
        let alreadyCancelled = cancelled
        lock.unlock()
        if alreadyCancelled { cancel() }
    }

    func finish(_ continuation: CheckedContinuation<Void, Never>) {
        lock.lock()
        guard !finished else { lock.unlock(); return }
        finished = true
        self.continuation = nil
        lock.unlock()
        continuation.resume()
    }

    func cancel() {
        lock.lock()
        cancelled = true
        let id = requestID
        let pending = continuation
        continuation = nil
        finished = true
        lock.unlock()
        if id != PHInvalidImageRequestID { PHImageManager.default().cancelImageRequest(id) }
        pending?.resume()
    }
}
