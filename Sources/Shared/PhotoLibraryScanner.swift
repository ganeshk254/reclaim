import Photos
import CoreLocation
import SwiftUI
import Vision

struct PhotoRecord: Identifiable, Hashable {
    let asset: PHAsset

    var id: String { asset.localIdentifier }
    var creationDate: Date { asset.creationDate ?? .distantPast }
    var location: CLLocation? { asset.location }
    var burstIdentifier: String? { asset.representsBurst ? asset.burstIdentifier : nil }
    var pixelArea: Int { asset.pixelWidth * asset.pixelHeight }

    static func == (lhs: PhotoRecord, rhs: PhotoRecord) -> Bool { lhs.id == rhs.id }
    func hash(into hasher: inout Hasher) { hasher.combine(id) }
}

enum AuthState {
    case notDetermined, authorized, limited, denied

    init(_ status: PHAuthorizationStatus) {
        switch status {
        case .notDetermined: self = .notDetermined
        case .authorized: self = .authorized
        case .limited: self = .limited
        default: self = .denied
        }
    }
}

@MainActor
final class PhotoLibraryScanner: ObservableObject {
    @Published var authState = AuthState(PHPhotoLibrary.authorizationStatus(for: .readWrite))
    @Published var isScanning = false
    @Published var scanProgress: Double = 0
    @Published var hasScanned = false
    @Published var photosScanned = 0
    @Published var groupsFound = 0
    /// Groups waiting for review, oldest first.
    @Published private(set) var groups: [SimilarGroup] = []
    /// Groups this scan found that the user chose to ignore, oldest first.
    @Published private(set) var ignoredGroups: [SimilarGroup] = []
    private var ignoreStore = IgnoreStore(defaults: .standard)
    /// Asked about every group found; returning true means it's already dealt with elsewhere.
    var isHandled: (SimilarGroup) -> Bool = { _ in false }

    #if DEBUG
    init() {
        guard let state = SampleLibrary.state else { return }
        authState = state == "denied" ? .denied : state == "welcome" ? .notDetermined : .authorized
        photosScanned = 38_214
        isScanning = state == "scanning"
        scanProgress = 0.42
        hasScanned = ["results", "clean", "done", "ignored", "allignored", "marked", "allmarked"].contains(state)
        ignoreStore = IgnoreStore(defaults: nil)
        if ["results", "ignored", "allignored", "marked", "allmarked"].contains(state) { groups = SampleLibrary.makeGroups() }
        if state == "ignored" {
            ignore(groups[1], for: .week)
            ignore(groups[3], for: .forever)
        } else if state == "allignored" {
            groups.forEach { ignore($0, for: .month) }
        }
        groupsFound = state == "done" ? SampleLibrary.sampleGroupCount : groups.count
    }
    #endif

    var hasAccess: Bool { authState == .authorized || authState == .limited }

    /// Re-reads the current permission without prompting (e.g. after a trip to System Settings).
    func refreshAuthorization() {
        #if DEBUG
        if SampleLibrary.isEnabled { return }
        #endif
        authState = AuthState(PHPhotoLibrary.authorizationStatus(for: .readWrite))
    }

    func requestAuthorization() async {
        authState = AuthState(await PHPhotoLibrary.requestAuthorization(for: .readWrite))
    }

    func scan(timeWindow: TimeInterval, locationRadius: CLLocationDistance, similarityThreshold: Float) async {
        isScanning = true
        scanProgress = 0
        groups = []
        ignoredGroups = []
        photosScanned = 0
        groupsFound = 0
        defer {
            isScanning = false
            hasScanned = true
        }

        let options = PHFetchOptions()
        options.sortDescriptors = [NSSortDescriptor(key: "creationDate", ascending: true)]
        let result = PHAsset.fetchAssets(with: .image, options: options)
        var records: [PhotoRecord] = []
        records.reserveCapacity(result.count)
        result.enumerateObjects { asset, _, _ in
            records.append(PhotoRecord(asset: asset))
        }

        photosScanned = records.count
        await SimilarityClusterer.buildGroups(
            from: records,
            timeWindow: timeWindow,
            locationRadius: locationRadius,
            similarityThreshold: similarityThreshold,
            cache: DistanceCache(url: DistanceCache.defaultURL(revision: VNGenerateImageFeaturePrintRequest.defaultRevision)),
            progress: { [weak self] progress in
                Task { @MainActor in
                    self?.scanProgress = progress
                }
            },
            onGroupFound: { [weak self] group in
                Task { @MainActor in
                    self?.insertGroupSorted(group)
                }
            }
        )
    }

    private func insertGroupSorted(_ group: SimilarGroup) {
        if isHandled(group) { return }
        if ignoreStore.entry(covering: group.photoIDs) != nil {
            Self.insert(group, into: &ignoredGroups)
        } else {
            Self.insert(group, into: &groups)
            groupsFound += 1
        }
    }

    private static func insert(_ group: SimilarGroup, into list: inout [SimilarGroup]) {
        let index = list.firstIndex { $0.photos[0].creationDate > group.photos[0].creationDate } ?? list.count
        list.insert(group, at: index)
    }

    /// Puts a group back in the review list after it was set aside.
    func restore(_ group: SimilarGroup) {
        Self.insert(group, into: &groups)
    }

    func ignore(_ group: SimilarGroup, for duration: IgnoreDuration) {
        ignoreStore.ignore(group.photoIDs, until: duration.end(from: Date()))
        removeGroup(group)
        groupsFound -= 1
        Self.insert(group, into: &ignoredGroups)
    }

    func stopIgnoring(_ group: SimilarGroup) {
        ignoreStore.stopIgnoring(group.photoIDs)
        returnUnignoredGroups()
    }

    /// Moves groups whose ignore has ended back into the review list.
    func returnUnignoredGroups() {
        let returning = ignoredGroups.filter { ignoreStore.entry(covering: $0.photoIDs) == nil }
        guard !returning.isEmpty else { return }
        let ids = Set(returning.map(\.id))
        ignoredGroups.removeAll { ids.contains($0.id) }
        returning.forEach(insertGroupSorted)
    }

    /// When the group's ignore ends, or `nil` if it never does.
    func ignoreEnd(of group: SimilarGroup) -> Date? {
        ignoreStore.entry(covering: group.photoIDs)?.until
    }

    func removeGroup(_ group: SimilarGroup) {
        groups.removeAll { $0.id == group.id }
    }
}
