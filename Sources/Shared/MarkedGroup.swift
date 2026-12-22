import Foundation
import Photos

/// A reviewed group whose unwanted photos are waiting to be removed with the rest.
struct MarkedGroup: Identifiable {
    let group: SimilarGroup
    let removing: Set<String>
    /// `nil` until the sizes have been read.
    var byteCount: Int64?
    var id: SimilarGroup.ID { group.id }
}

/// Keeps marks between launches, since iOS can close the app at any moment.
struct MarkStore {
    private struct Saved: Codable {
        let photoIDs: [String]
        let removing: Set<String>
        let reason: String
    }

    private static let key = "markedGroups"
    let defaults: UserDefaults?

    func save(_ marks: [MarkedGroup]) {
        let saved = marks.map {
            Saved(photoIDs: $0.group.photos.map(\.id), removing: $0.removing, reason: $0.group.reason)
        }
        defaults?.set(try? JSONEncoder().encode(saved), forKey: Self.key)
    }

    /// Rebuilds the marks from the library, leaving out photos that have since been deleted.
    func load() -> [MarkedGroup] {
        guard let data = defaults?.data(forKey: Self.key),
              let saved = try? JSONDecoder().decode([Saved].self, from: data), !saved.isEmpty else { return [] }
        var records: [String: PhotoRecord] = [:]
        PHAsset.fetchAssets(withLocalIdentifiers: saved.flatMap(\.photoIDs), options: nil)
            .enumerateObjects { asset, _, _ in records[asset.localIdentifier] = PhotoRecord(asset: asset) }
        return saved.compactMap { mark in
            let photos = mark.photoIDs.compactMap { records[$0] }
            let removing = mark.removing.intersection(photos.map(\.id))
            guard !removing.isEmpty else { return nil }
            return MarkedGroup(group: SimilarGroup(photos: photos, reason: mark.reason), removing: removing)
        }
    }
}

enum PhotoFileSize {
    /// Total size of every resource behind each asset (original, edits, Live Photo video).
    /// PhotoKit has no public size API, so sizes are simply omitted if the key ever goes away.
    static func byteCounts(for assets: [PHAsset]) -> [String: Int64] {
        var result: [String: Int64] = [:]
        for asset in assets {
            #if DEBUG
            if let sample = asset as? SampleAsset {
                result[sample.localIdentifier] = sample.byteCount
                continue
            }
            #endif
            let total = PHAssetResource.assetResources(for: asset).reduce(Int64(0)) { sum, resource in
                guard resource.responds(to: NSSelectorFromString("fileSize")),
                      let size = resource.value(forKey: "fileSize") as? NSNumber else { return sum }
                return sum + size.int64Value
            }
            if total > 0 { result[asset.localIdentifier] = total }
        }
        return result
    }
}
