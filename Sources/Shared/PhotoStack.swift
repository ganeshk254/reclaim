import SwiftUI

/// Two tilted prints from a group.
struct PhotoStack: View {
    let group: SimilarGroup

    var body: some View {
        ZStack {
            print(group.photos.last!).rotationEffect(.degrees(8)).offset(x: 4)
            print(group.photos[0]).rotationEffect(.degrees(-3))
        }
        .frame(width: 50, height: 46)
    }

    private func print(_ photo: PhotoRecord) -> some View {
        AssetThumbnail(asset: photo.asset, targetSize: CGSize(width: 60, height: 60))
            .frame(width: 38, height: 38)
            .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
            .padding(2)
            .background(Theme.paper, in: RoundedRectangle(cornerRadius: 6, style: .continuous))
            .shadow(color: .black.opacity(0.22), radius: 1.5, y: 1)
    }
}
