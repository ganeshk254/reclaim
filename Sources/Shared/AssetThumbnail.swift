import SwiftUI
import Photos

struct AssetThumbnail: View {
    let asset: PHAsset
    var targetSize: CGSize = CGSize(width: 300, height: 300)
    var contentMode: ContentMode = .fill

    @Environment(\.displayScale) private var displayScale
    @State private var image: PlatformImage?

    var body: some View {
        // The overlay keeps the image from influencing layout, whatever its aspect ratio.
        Rectangle()
            .fill(Color.primary.opacity(contentMode == .fill ? 0.06 : 0))
            .overlay {
                if let image {
                    Image(platformImage: image)
                        .resizable()
                        .aspectRatio(contentMode: contentMode)
                }
            }
            .clipped()
            .task(id: asset.localIdentifier) {
                #if DEBUG
                if let sample = asset as? SampleAsset {
                    image = sample.image
                    return
                }
                #endif
                let options = PHImageRequestOptions()
                options.deliveryMode = .opportunistic
                options.isNetworkAccessAllowed = true
                options.resizeMode = .fast
                let pixelSize = CGSize(width: targetSize.width * displayScale, height: targetSize.height * displayScale)
                PHImageManager.default().requestImage(
                    for: asset,
                    targetSize: pixelSize,
                    contentMode: contentMode == .fill ? .aspectFill : .aspectFit,
                    options: options
                ) { img, _ in
                    if let img {
                        self.image = img
                    }
                }
            }
    }
}
