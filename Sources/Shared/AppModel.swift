import SwiftUI
import Combine
import Photos

enum GroupSortOrder: String, CaseIterable, Identifiable {
    case date = "Date"
    case count = "Most Photos"
    var id: String { rawValue }
}

/// App-level state shared by every screen on both platforms.
@MainActor
final class AppModel: ObservableObject {
    let scanner = PhotoLibraryScanner()

    @Published var selectedGroupID: SimilarGroup.ID?
    @Published var sortOrder: GroupSortOrder = .date
    @Published private(set) var removedCount = 0
    @Published private(set) var marked: [MarkedGroup] = [] {
        didSet { markStore.save(marked) }
    }
    @Published private(set) var isRemoving = false
    @Published private(set) var savings = PotentialSavings()
    /// Sizes read so far, by photo id. Zero means the size couldn't be read.
    private var knownSizes: [String: Int64] = [:]
    private var isMeasuring = false
    @Published private(set) var removalError: String?
    /// Keep choices of groups whose mark was undone, so reopening one doesn't start over.
    private var keepChoices: [SimilarGroup.ID: Set<String>] = [:]

    @AppStorage("timeWindow") var timeWindow = MatchingSetting.time.recommended.value
    @AppStorage("locationRadius") var locationRadius = MatchingSetting.distance.recommended.value
    @AppStorage("similarityThreshold") var similarityThreshold = MatchingSetting.similarity.recommended.value

    /// First-run questions: nothing is scanned until they've been answered once.
    @AppStorage("hasCompletedSetup") private(set) var hasCompletedSetup = false
    @Published var isSettingUp = false

    private let markStore: MarkStore
    private var hasRestoredMarks = false

    private var cancellables = Set<AnyCancellable>()

    init() {
        #if DEBUG
        markStore = MarkStore(defaults: SampleLibrary.isEnabled ? nil : .standard)
        #else
        markStore = MarkStore(defaults: .standard)
        #endif
        scanner.isHandled = { [weak self] in self?.reconcileWithMarks($0) ?? false }
        // Menu commands observe only this object, so forward scanner changes.
        scanner.objectWillChange
            .sink { [weak self] in self?.objectWillChange.send() }
            .store(in: &cancellables)
        // Jump to the first result the moment one appears, but never steal focus
        // from a group already being reviewed.
        scanner.$groups
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                // Delivered a beat late, so read the current list rather than the published one.
                guard let self, self.selectedGroup == nil else { return }
                self.selectedGroupID = self.sortedGroups.first?.id
            }
            .store(in: &cancellables)
        // A scan can add many groups a second, so the total is refreshed at a calmer pace.
        scanner.$groups
            .receive(on: DispatchQueue.main)
            .throttle(for: .milliseconds(500), scheduler: DispatchQueue.main, latest: true)
            .sink { [weak self] _ in self?.updateSavings() }
            .store(in: &cancellables)
        #if DEBUG
        if ["marked", "allmarked"].contains(SampleLibrary.state) {
            for group in SampleLibrary.state == "marked" ? Array(scanner.groups.prefix(2)) : scanner.groups {
                mark(group, removing: Set(group.photos.dropFirst().map(\.id)))
            }
        }
        #endif
    }

    var canScan: Bool { scanner.hasAccess && !scanner.isScanning && !isSettingUp && !isRemoving }

    var sortedGroups: [SimilarGroup] {
        switch sortOrder {
        case .date: return scanner.groups
        case .count: return scanner.groups.sorted { $0.photos.count > $1.photos.count }
        }
    }

    var selectedGroup: SimilarGroup? {
        scanner.groups.first { $0.id == selectedGroupID }
    }

    func startScan() {
        guard canScan else { return }
        guard hasCompletedSetup else {
            isSettingUp = true
            return
        }
        selectedGroupID = nil
        removedCount = 0
        keepChoices = [:]
        knownSizes = [:]
        removalError = nil
        Task {
            await scanner.scan(
                timeWindow: timeWindow,
                locationRadius: locationRadius,
                similarityThreshold: Float(similarityThreshold)
            )
            updateSavings()
        }
    }

    /// The welcome screen's button: setup the first time, straight to scanning after that.
    func begin() {
        if hasCompletedSetup { requestAccessAndScan() } else { isSettingUp = true }
    }

    func finishSetup() {
        hasCompletedSetup = true
        isSettingUp = false
        requestAccessAndScan()
    }

    func value(of setting: MatchingSetting) -> Double {
        switch setting {
        case .similarity: similarityThreshold
        case .time: timeWindow
        case .distance: locationRadius
        }
    }

    func setValue(_ value: Double, of setting: MatchingSetting) {
        switch setting {
        case .similarity: similarityThreshold = value
        case .time: timeWindow = value
        case .distance: locationRadius = value
        }
    }

    private func requestAccessAndScan() {
        Task {
            if !scanner.hasAccess { await scanner.requestAuthorization() }
            startScan()
        }
    }

    func resetMatching() {
        for setting in MatchingSetting.allCases {
            setValue(setting.recommended.value, of: setting)
        }
    }

    func moveSelection(by delta: Int) {
        let groups = sortedGroups
        guard let index = groups.firstIndex(where: { $0.id == selectedGroupID }),
              groups.indices.contains(index + delta) else { return }
        selectedGroupID = groups[index + delta].id
    }

    // MARK: Potential savings

    /// Totals what would go if every group waiting for review kept only its suggested photo.
    private func updateSavings() {
        var total = PotentialSavings()
        var unmeasured: [PHAsset] = []
        for group in scanner.groups {
            let keep = initialKeep(for: group)
            for photo in group.photos where !keep.contains(photo.id) {
                total.photoCount += 1
                if let size = knownSizes[photo.id] { total.byteCount += size } else { unmeasured.append(photo.asset) }
            }
        }
        total.isComplete = unmeasured.isEmpty && !scanner.isScanning
        if total != savings { savings = total }
        guard !isMeasuring, !unmeasured.isEmpty else { return }

        // In batches, so the total grows as it goes instead of appearing at the end.
        isMeasuring = true
        let batch = Array(unmeasured.prefix(200))
        Task {
            let sizes = await Task.detached(priority: .utility) { PhotoFileSize.byteCounts(for: batch) }.value
            for asset in batch { knownSizes[asset.localIdentifier] = sizes[asset.localIdentifier] ?? 0 }
            isMeasuring = false
            updateSavings()
        }
    }

    // MARK: Reviewing

    var markedPhotoCount: Int { marked.reduce(0) { $0 + $1.removing.count } }

    /// "3 groups, 24 MB", leaving the size out until every group's is known.
    var markedSummary: String {
        let sizes = marked.compactMap(\.byteCount)
        let total = sizes.reduce(0, +)
        guard sizes.count == marked.count, total > 0 else { return groupCount(marked.count) }
        return "\(groupCount(marked.count)), \(total.formatted(.byteCount(style: .file)))"
    }

    func skip(_ group: SimilarGroup) {
        selectNeighbour(of: group)
        scanner.removeGroup(group)
    }

    /// Sets the group aside; nothing is removed until `removeMarked()`.
    func mark(_ group: SimilarGroup, removing: Set<String>) {
        selectNeighbour(of: group)
        scanner.removeGroup(group)
        let mark = MarkedGroup(group: group, removing: removing)
        marked.append(mark)
        removalError = nil
        measure(mark)
    }

    private func measure(_ mark: MarkedGroup) {
        let assets = mark.group.photos.filter { mark.removing.contains($0.id) }.map(\.asset)
        Task {
            let sizes = await Task.detached { PhotoFileSize.byteCounts(for: assets) }.value
            guard let index = marked.firstIndex(where: { $0.id == mark.id }) else { return }
            marked[index].byteCount = sizes.values.reduce(0, +)
        }
    }

    /// Call whenever the app comes to the front.
    func didBecomeActive() {
        scanner.refreshAuthorization()
        scanner.returnUnignoredGroups()
        restoreMarks()
    }

    /// Brings back marks from the last launch, once the library can be read.
    private func restoreMarks() {
        guard !hasRestoredMarks, scanner.hasAccess else { return }
        hasRestoredMarks = true
        let restored = markStore.load()
        guard !restored.isEmpty else { return }
        marked = restored + marked
        restored.forEach(measure)
    }

    /// Decides what a scan does with a group that shares photos with a marked one. The same photos
    /// stay marked; if new ones have joined, the mark is lifted so the whole group gets another look.
    private func reconcileWithMarks(_ group: SimilarGroup) -> Bool {
        let ids = group.photoIDs
        let overlapping = marked.filter { !$0.group.photoIDs.isDisjoint(with: ids) }
        if overlapping.isEmpty { return false }
        if isRemoving || overlapping.contains(where: { ids.isSubset(of: $0.group.photoIDs) }) { return true }
        let lifted = Set(overlapping.map(\.id))
        marked.removeAll { lifted.contains($0.id) }
        keepChoices[group.id] = overlapping.reduce(ids) { $0.subtracting($1.removing) }
        return false
    }

    /// Returns a marked group to the review list, with its choices as they were.
    func undoMark(_ mark: MarkedGroup) {
        guard !isRemoving else { return }
        marked.removeAll { $0.id == mark.id }
        keepChoices[mark.id] = mark.group.photoIDs.subtracting(mark.removing)
        scanner.restore(mark.group)
        selectedGroupID = mark.id
    }

    func undoLastMark() {
        if let last = marked.last { undoMark(last) }
    }

    func initialKeep(for group: SimilarGroup) -> Set<String> { keepChoices[group.id] ?? group.suggestedKeep }

    /// Removes every marked photo in one change, so the system asks for confirmation only once.
    func removeMarked() {
        guard !marked.isEmpty, !isRemoving else { return }
        isRemoving = true
        removalError = nil
        // Groups marked while the system is asking belong to the next batch.
        let batch = marked
        let photoIDs = batch.flatMap(\.removing)
        Task {
            defer { isRemoving = false }
            do {
                try await Self.delete(photoIDs)
                let done = Set(batch.map(\.id))
                marked.removeAll { done.contains($0.id) }
                removedCount += photoIDs.count
            } catch let error as PHPhotosError where error.code == .userCancelled {
                // They chose Don't Allow: keep the marks so nothing has to be redone.
            } catch {
                removalError = error.localizedDescription
            }
        }
    }

    private static func delete(_ photoIDs: [String]) async throws {
        #if DEBUG
        if SampleLibrary.isEnabled { return }
        #endif
        // Fetched afresh, so photos already deleted elsewhere are left out.
        let assets = PHAsset.fetchAssets(withLocalIdentifiers: photoIDs, options: nil)
        guard assets.count > 0 else { return }
        try await PHPhotoLibrary.shared().performChanges {
            PHAssetChangeRequest.deleteAssets(assets)
        }
    }

    func ignore(_ group: SimilarGroup, for duration: IgnoreDuration) {
        selectNeighbour(of: group)
        scanner.ignore(group, for: duration)
    }

    private func selectNeighbour(of group: SimilarGroup) {
        let groups = sortedGroups
        if selectedGroupID == group.id, let index = groups.firstIndex(where: { $0.id == group.id }) {
            let next = index + 1 < groups.count ? index + 1 : index - 1
            selectedGroupID = groups.indices.contains(next) ? groups[next].id : nil
        }
    }
}
