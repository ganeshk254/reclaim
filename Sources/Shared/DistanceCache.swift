import Foundation
import Photos

/// Remembers how different neighbouring photos were, so a repeated or interrupted scan only
/// has to look at photos it hasn't compared yet. Lives in Caches: losing it just costs time.
struct DistanceCache {
    private let url: URL?
    private var distances: [String: Float] = [:]
    private var unsaved = 0

    /// Pass `nil` to keep distances in memory only.
    init(url: URL?) {
        self.url = url
        if let url, let data = try? Data(contentsOf: url),
           let saved = try? PropertyListDecoder().decode([String: Float].self, from: data) {
            distances = saved
        }
    }

    /// The Vision revision is part of the name because distances from different revisions don't compare.
    static func defaultURL(revision: Int) -> URL? {
        FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first?
            .appendingPathComponent(Bundle.main.bundleIdentifier ?? "Reclaim")
            .appendingPathComponent("distances-\(revision).plist")
    }

    subscript(a: PhotoRecord, b: PhotoRecord) -> Float? { distances[Self.key(a, b)] }

    mutating func store(_ distance: Float, _ a: PhotoRecord, _ b: PhotoRecord) {
        distances[Self.key(a, b)] = distance
        unsaved += 1
        if unsaved >= 250 { save() }
    }

    mutating func save() {
        guard unsaved > 0, let url else { return }
        unsaved = 0
        let encoder = PropertyListEncoder()
        encoder.outputFormat = .binary
        guard let data = try? encoder.encode(distances) else { return }
        try? FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? data.write(to: url, options: .atomic)
    }

    /// Includes the modification date, so an edited photo is compared again.
    private static func key(_ a: PhotoRecord, _ b: PhotoRecord) -> String {
        func part(_ p: PhotoRecord) -> String {
            "\(p.id)@\(Int(p.asset.modificationDate?.timeIntervalSince1970 ?? 0))"
        }
        return part(a) + "|" + part(b)
    }
}
