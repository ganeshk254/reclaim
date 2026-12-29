#if DEBUG
import SwiftUI
import Photos

/// Debug-only stand-in for the photo library, so the UI can be run and screenshotted without
/// touching real photos: `RECLAIM_SAMPLE=results|welcome|denied|scanning|clean|done`.
enum SampleLibrary {
    static let state = ProcessInfo.processInfo.environment["RECLAIM_SAMPLE"]
    static var isEnabled: Bool { state != nil }

    /// Tuned so the 'likely extras' total lands near 5.6 GB.
    static let sampleGroupCount = 400

    static func makeGroups() -> [SimilarGroup] {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        // A big, believable library: a few years of burst-happy shooting, so the totals read like real life.
        let reasons = ["Burst", "Similar sequence", "Similar sequence"]
        let specs: [(daysAgo: Int, hour: Double, count: Int, reason: String)] = (0..<sampleGroupCount).map { index in
            (daysAgo: index == 0 ? 0 : 1 + index * 3 % 700 / 2,
             hour: 7.5 + Double(index * 37 % 130) / 10,
             count: 2 + index * 7 % 5,
             reason: reasons[index % 3])
        }
        return specs.enumerated().map { index, spec in
            let start = calendar.date(byAdding: .day, value: -spec.daysAgo, to: today)!
                .addingTimeInterval(spec.hour * 3600)
            let photos = (0..<spec.count).map { shot in
                PhotoRecord(asset: SampleAsset(scene: index, shot: shot, date: start.addingTimeInterval(Double(shot) * 2)))
            }
            return SimilarGroup(photos: photos, reason: spec.reason)
        }
    }
}

final class SampleAsset: PHAsset, @unchecked Sendable {
    private let scene: Int
    private let shot: Int
    private let date: Date

    init(scene: Int, shot: Int, date: Date) {
        self.scene = scene
        self.shot = shot
        self.date = date
        super.init()
    }

    override var localIdentifier: String { "sample-\(scene)-\(shot)" }
    override var creationDate: Date? { date }
    override var location: CLLocation? { nil }
    override var pixelWidth: Int { shot == 1 ? 4032 : 3024 }
    override var pixelHeight: Int { shot == 1 ? 3024 : 2268 }
    override var representsBurst: Bool { false }
    override var burstIdentifier: String? { nil }

    var byteCount: Int64 { Int64(3_010_000 + (scene * 7 % 9) * 330_000 + shot * 170_000) }

    var image: PlatformImage {
        let width = 800, height = 600
        let context = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
                                space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        let base = CGFloat((scene * 37 + 12) % 100) / 100
        let drift = CGFloat(shot) * 14
        func color(_ hueShift: CGFloat, _ saturation: CGFloat, _ brightness: CGFloat) -> CGColor {
            PlatformColor(hue: (base + hueShift).truncatingRemainder(dividingBy: 1), saturation: saturation,
                          brightness: brightness, alpha: 1).cgColor
        }
        let sky = CGGradient(colorsSpace: nil, colors: [color(0.08, 0.5, 0.75), color(0, 0.35, 0.95)] as CFArray, locations: nil)!
        context.drawLinearGradient(sky, start: .zero, end: CGPoint(x: 0, y: height), options: [])
        context.setFillColor(CGColor(srgbRed: 1, green: 1, blue: 1, alpha: 0.85))
        context.fillEllipse(in: CGRect(x: 520 + drift, y: 390, width: 90, height: 90))
        for layer in 0..<3 {
            context.move(to: .zero)
            for x in stride(from: CGFloat(0), through: 800, by: 20) {
                let phase = (x + drift) / CGFloat(90 + layer * 30) + CGFloat(scene + layer * 2)
                context.addLine(to: CGPoint(x: x, y: CGFloat(300 - layer * 90) + sin(phase) * CGFloat(50 - layer * 10)))
            }
            context.addLine(to: CGPoint(x: 800, y: 0))
            context.closePath()
            context.setFillColor(color(0.1, 0.45, 0.55 - CGFloat(layer) * 0.14))
            context.fillPath()
        }
        let result = context.makeImage()!
        #if os(macOS)
        return NSImage(cgImage: result, size: .zero)
        #else
        return UIImage(cgImage: result)
        #endif
    }
}
#endif
