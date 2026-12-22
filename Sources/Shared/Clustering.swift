import Photos
import Vision
import CoreLocation
import os

struct SimilarGroup: Identifiable {
    let id = UUID()
    var photos: [PhotoRecord]
    var reason: String

    var photoIDs: Set<String> { Set(photos.map(\.id)) }
}

enum FeaturePrinting {
    enum Source { case local, preview, download, unavailable }

    struct Output {
        var print: VNFeaturePrintObservation?
        var source: Source
        var loadTime: TimeInterval
        var analysisTime: TimeInterval
    }

    /// Vision scales its input down to about this size, so anything larger is wasted loading.
    private static let imageSide: CGFloat = 360
    /// A photo stored only in iCloud usually still has a preview on the device. Below this it's too coarse to compare.
    private static let smallestUsablePreview = 300

    /// PhotoKit answers on the main thread, so analysis gets its own queue to run in parallel.
    private static let analysisQueue: OperationQueue = {
        let queue = OperationQueue()
        queue.maxConcurrentOperationCount = 4
        queue.qualityOfService = .userInitiated
        return queue
    }()

    static func compute(for asset: PHAsset) async -> Output {
        let start = Date()
        let (image, source) = await loadImage(for: asset)
        let loaded = Date()
        guard let image else {
            return Output(print: nil, source: source, loadTime: loaded.timeIntervalSince(start), analysisTime: 0)
        }
        return await withCheckedContinuation { continuation in
            analysisQueue.addOperation {
                let analysisStart = Date()
                let print = autoreleasepool { analyze(image) }
                continuation.resume(returning: Output(
                    print: print, source: source,
                    loadTime: loaded.timeIntervalSince(start),
                    analysisTime: Date().timeIntervalSince(analysisStart)
                ))
            }
        }
    }

    /// Prefers what's already on the device, and downloads from iCloud only when there's nothing usable.
    private static func loadImage(for asset: PHAsset) async -> (CGImage?, Source) {
        if let image = await request(asset, .highQualityFormat, network: false) { return (image, .local) }
        if let image = await request(asset, .fastFormat, network: false),
           max(image.width, image.height) >= smallestUsablePreview { return (image, .preview) }
        if let image = await request(asset, .highQualityFormat, network: true) { return (image, .download) }
        return (nil, .unavailable)
    }

    /// Both delivery modes used here call back exactly once.
    private static func request(
        _ asset: PHAsset, _ mode: PHImageRequestOptionsDeliveryMode, network: Bool
    ) async -> CGImage? {
        await withCheckedContinuation { continuation in
            let options = PHImageRequestOptions()
            options.deliveryMode = mode
            options.isNetworkAccessAllowed = network
            options.resizeMode = .fast
            PHImageManager.default().requestImage(
                for: asset,
                targetSize: CGSize(width: imageSide, height: imageSide),
                contentMode: .aspectFit,
                options: options
            ) { image, _ in
                continuation.resume(returning: image?.asCGImage)
            }
        }
    }

    private static func analyze(_ image: CGImage) -> VNFeaturePrintObservation? {
        let request = VNGenerateImageFeaturePrintRequest()
        #if targetEnvironment(simulator)
        // The simulator has no GPU or Neural Engine for Vision, and fails unless told to use the CPU.
        if let cpu = try? request.supportedComputeStageDevices[.main]?.first(where: {
            if case .cpu = $0 { true } else { false }
        }) {
            request.setComputeDevice(cpu, for: .main)
        }
        #endif
        try? VNImageRequestHandler(cgImage: image, options: [:]).perform([request])
        return request.results?.first as? VNFeaturePrintObservation
    }

    static func distance(_ a: VNFeaturePrintObservation, _ b: VNFeaturePrintObservation) -> Float {
        var d: Float = 0
        try? a.computeDistance(&d, to: b)
        return d
    }
}

/// Where scan time goes. Counts and timings only, nothing about the photos themselves.
private struct ScanTimings {
    private static let log = Logger(subsystem: Bundle.main.bundleIdentifier ?? "Reclaim", category: "scan")
    private let start = Date()
    private var counts: [FeaturePrinting.Source: Int] = [:]
    private var load: TimeInterval = 0
    private var analysis: TimeInterval = 0
    private var total = 0

    mutating func add(_ output: FeaturePrinting.Output) {
        counts[output.source, default: 0] += 1
        load += output.loadTime
        analysis += output.analysisTime
        total += 1
        if total.isMultiple(of: 250) { report() }
    }

    func report() {
        guard total > 0 else { return }
        let n = Double(total)
        let line = String(
            format: "%d photos in %.1fs (%.1f/s); local %d, preview %d, downloaded %d, unavailable %d; avg load %.0fms, analysis %.0fms",
            total, Date().timeIntervalSince(start), n / max(Date().timeIntervalSince(start), 0.001),
            counts[.local] ?? 0, counts[.preview] ?? 0, counts[.download] ?? 0, counts[.unavailable] ?? 0,
            load / n * 1000, analysis / n * 1000)
        Self.log.notice("\(line, privacy: .public)")
    }
}

enum SimilarityClusterer {
    /// Builds review groups from a flat, time-sorted list of photos.
    ///
    /// Two-stage approach:
    /// 1. Exact camera bursts (`PHAsset.burstIdentifier`) are grouped directly — no image analysis needed.
    /// 2. Everything else is chain-clustered by a tight time+location window, then confirmed with
    ///    Vision feature-print distance so quick-but-unrelated shots don't get lumped together.
    static func buildGroups(
        from photos: [PhotoRecord],
        timeWindow: TimeInterval,
        locationRadius: CLLocationDistance,
        similarityThreshold: Float,
        cache: DistanceCache,
        progress: @escaping (Double) -> Void,
        onGroupFound: @escaping (SimilarGroup) -> Void
    ) async {
        var handled = Set<String>()

        let burstDict = Dictionary(grouping: photos.filter { $0.burstIdentifier != nil }) { $0.burstIdentifier! }
        for (_, group) in burstDict where group.count > 1 {
            let sorted = group.sorted { $0.creationDate < $1.creationDate }
            onGroupFound(SimilarGroup(photos: sorted, reason: "Burst"))
            sorted.forEach { handled.insert($0.id) }
        }

        let remaining = photos.filter { !handled.contains($0.id) }.sorted { $0.creationDate < $1.creationDate }

        var candidateChains: [[PhotoRecord]] = []
        var current: [PhotoRecord] = []
        for photo in remaining {
            if let last = current.last {
                let timeDiff = photo.creationDate.timeIntervalSince(last.creationDate)
                let closeInTime = timeDiff <= timeWindow
                let closeInLocation: Bool = {
                    guard let l1 = last.location, let l2 = photo.location else { return true }
                    return l1.distance(from: l2) <= locationRadius
                }()
                if closeInTime && closeInLocation {
                    current.append(photo)
                    continue
                }
            }
            if current.count > 1 { candidateChains.append(current) }
            current = [photo]
        }
        if current.count > 1 { candidateChains.append(current) }

        guard !candidateChains.isEmpty else {
            progress(1)
            return
        }

        var cache = cache

        // Only photos next to a pair that hasn't been compared before need a feature print.
        // A chain is emitted the moment its last one lands, instead of after the whole library.
        var positions: [String: (chain: Int, index: Int)] = [:]
        var remainingInChain: [Int: Int] = [:]
        var needed: [PhotoRecord] = []
        for (chainIndex, chain) in candidateChains.enumerated() {
            var indices = Set<Int>()
            for i in 1..<chain.count where cache[chain[i - 1], chain[i]] == nil {
                indices.formUnion([i - 1, i])
            }
            remainingInChain[chainIndex] = indices.count
            for i in indices.sorted() {
                positions[chain[i].id] = (chainIndex, i)
                needed.append(chain[i])
            }
        }

        func emitIfSimilar(_ chain: [PhotoRecord]) {
            var subgroup: [PhotoRecord] = [chain[0]]
            for i in 1..<chain.count {
                if let distance = cache[chain[i - 1], chain[i]], distance <= similarityThreshold {
                    subgroup.append(chain[i])
                    continue
                }
                if subgroup.count > 1 {
                    onGroupFound(SimilarGroup(photos: subgroup, reason: "Similar sequence"))
                }
                subgroup = [chain[i]]
            }
            if subgroup.count > 1 {
                onGroupFound(SimilarGroup(photos: subgroup, reason: "Similar sequence"))
            }
        }

        for (chainIndex, chain) in candidateChains.enumerated() where remainingInChain[chainIndex] == 0 {
            emitIfSimilar(chain)
        }

        let total = candidateChains.reduce(0) { $0 + $1.count }
        var completed = total - needed.count
        progress(Double(completed) / Double(total))

        var prints: [String: VNFeaturePrintObservation] = [:]
        // More than the analysis queue runs at once, so slow downloads don't leave it idle.
        let maxConcurrent = 12
        var timings = ScanTimings()
        var reported = completed * 200 / total

        await withTaskGroup(of: (String, FeaturePrinting.Output).self) { group in
            var iterator = needed.makeIterator()
            for _ in 0..<maxConcurrent {
                guard let photo = iterator.next() else { break }
                group.addTask { (photo.id, await FeaturePrinting.compute(for: photo.asset)) }
            }
            while let (id, output) = await group.next() {
                completed += 1
                timings.add(output)
                // Redrawing for every photo would compete with the scan itself.
                if completed * 200 / total != reported {
                    reported = completed * 200 / total
                    progress(Double(completed) / Double(total))
                }

                if let (chainIndex, index) = positions[id] {
                    let chain = candidateChains[chainIndex]
                    if let print = output.print {
                        prints[id] = print
                        for (a, b) in [(index - 1, index), (index, index + 1)]
                        where a >= 0 && b < chain.count && cache[chain[a], chain[b]] == nil {
                            if let first = prints[chain[a].id], let second = prints[chain[b].id] {
                                cache.store(FeaturePrinting.distance(first, second), chain[a], chain[b])
                            }
                        }
                    }
                    remainingInChain[chainIndex]! -= 1
                    if remainingInChain[chainIndex] == 0 {
                        emitIfSimilar(chain)
                        chain.forEach { prints[$0.id] = nil }
                    }
                }

                if let photo = iterator.next() {
                    group.addTask { (photo.id, await FeaturePrinting.compute(for: photo.asset)) }
                }
            }
        }
        timings.report()
        cache.save()
        progress(1)
    }
}
