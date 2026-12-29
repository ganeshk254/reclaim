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
        var specs: [(daysAgo: Int, hour: Double, count: Int, reason: String)] = []
        for index in 0..<sampleGroupCount {
            if index == 0 {
                specs.append((daysAgo: 0, hour: 18.4, count: 4, reason: "Burst"))
                continue
            }
            let daysAgo: Int = 1 + (index * 3 % 700) / 2
            let hour: Double = 7.5 + Double(index * 37 % 130) / 10
            let count: Int = 2 + index * 7 % 5
            specs.append((daysAgo: daysAgo, hour: hour, count: count, reason: reasons[index % 3]))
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

    var byteCount: Int64 { Int64(3_003_000 + (scene * 7 % 9) * 330_000 + shot * 170_000) }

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
        if scene == 0 {
            SampleAsset.drawFriends(in: context, width: width, height: height, shot: shot)
            return SampleAsset.platformImage(from: context)
        }
        let sky = CGGradient(colorsSpace: nil, colors: [color(0.08, 0.5, 0.75), color(0, 0.35, 0.95)] as CFArray, locations: nil)!
        context.drawLinearGradient(sky, start: .zero, end: CGPoint(x: 0, y: height), options: [])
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
        return SampleAsset.platformImage(from: context)
    }

    private static func platformImage(from context: CGContext) -> PlatformImage {
        let result = context.makeImage()!
        #if os(macOS)
        return NSImage(cgImage: result, size: .zero)
        #else
        return UIImage(cgImage: result)
        #endif
    }

    /// Four takes of three friends at sunset. The second is the keeper: everyone's eyes are open and everyone is
    /// smiling. In the others someone blinks, looks away, or has turned to laugh.
    private static func drawFriends(in context: CGContext, width: Int, height: Int, shot: Int) {
        func rgb(_ hex: UInt32, _ alpha: CGFloat = 1) -> CGColor {
            CGColor(srgbRed: CGFloat(hex >> 16 & 255) / 255, green: CGFloat(hex >> 8 & 255) / 255,
                    blue: CGFloat(hex & 255) / 255, alpha: alpha)
        }
        let w = CGFloat(width), h = CGFloat(height)

        // Golden-hour sky, a soft sun glow and rolling hills behind everyone.
        let sky = CGGradient(colorsSpace: nil, colors: [rgb(0xF7C59F), rgb(0xF4A6A0), rgb(0xB48EAD)] as CFArray, locations: [0, 0.55, 1])!
        context.drawLinearGradient(sky, start: .zero, end: CGPoint(x: 0, y: h), options: [])
        let glow = CGGradient(colorsSpace: nil, colors: [rgb(0xFFF1C9, 0.95), rgb(0xFFF1C9, 0)] as CFArray, locations: [0, 1])!
        context.drawRadialGradient(glow, startCenter: CGPoint(x: 560, y: 330), startRadius: 0,
                                   endCenter: CGPoint(x: 560, y: 330), endRadius: 260, options: [])
        for (layer, base) in [(0, CGFloat(250)), (1, CGFloat(190))] {
            context.move(to: .zero)
            for x in stride(from: CGFloat(0), through: w, by: 20) {
                context.addLine(to: CGPoint(x: x, y: base + sin(x / (110 + CGFloat(layer) * 40) + CGFloat(layer) * 2) * 28))
            }
            context.addLine(to: CGPoint(x: w, y: 0))
            context.closePath()
            context.setFillColor(layer == 0 ? rgb(0x8E6C88, 0.9) : rgb(0x5B4568))
            context.fillPath()
        }

        enum Eyes { case open, closed, away }
        enum Mouth { case smile, laugh, flat }
        enum Hand { case down, up, mouth }
        struct Person { var x: CGFloat; var skin: UInt32; var hair: UInt32; var shirt: UInt32; var eyes: Eyes; var mouth: Mouth; var tilt: CGFloat; var left = Hand.down; var right = Hand.down }
        var people = [
            Person(x: 215, skin: 0xF1C7A5, hair: 0x3B2A24, shirt: 0xCF3626, eyes: .open, mouth: .smile, tilt: 0),
            Person(x: 400, skin: 0xC98E69, hair: 0x1F1715, shirt: 0x3E6FA8, eyes: .open, mouth: .smile, tilt: 0),
            Person(x: 585, skin: 0xE8B48F, hair: 0xB5793D, shirt: 0xE8B84A, eyes: .open, mouth: .smile, tilt: 0),
        ]
        switch shot {
        case 0:                                                              // a blink, arms going up
            people[1].eyes = .closed
            people[0].right = .up; people[2].left = .up
        case 2:                                                              // looking off, someone cracks up
            people[0].eyes = .away; people[2].mouth = .laugh
            people[0].left = .up; people[2].right = .mouth
        case 3:
            people[2].eyes = .closed; people[2].mouth = .laugh; people[1].mouth = .flat
            people[2].left = .mouth; people[0].right = .up
        default:                                                             // the keeper: everyone cheering
            for i in people.indices { people[i].left = .up; people[i].right = .up }
        }
        // A little movement between takes, so they're near-duplicates and not clones.
        let sway: [[CGFloat]] = [[-6, 4, 8], [0, 0, 0], [8, -5, -3], [3, 6, -9]]

        for (i, person) in people.enumerated() {
            let x = person.x + sway[shot][i]
            let headY: CGFloat = i == 1 ? 345 : 322
            // Shoulders
            context.setFillColor(rgb(person.shirt))
            context.fillEllipse(in: CGRect(x: x - 105, y: -120, width: 210, height: headY - 40 + 120))
            // Neck, hair behind, head
            context.setFillColor(rgb(person.skin))
            context.fill(CGRect(x: x - 16, y: headY - 62, width: 32, height: 40))
            context.setFillColor(rgb(person.hair))
            context.fillEllipse(in: CGRect(x: x - 60, y: headY - 52, width: 120, height: 124))
            context.setFillColor(rgb(person.skin))
            context.fillEllipse(in: CGRect(x: x - 52, y: headY - 56, width: 104, height: 112))
            // Fringe
            context.setFillColor(rgb(person.hair))
            context.fillEllipse(in: CGRect(x: x - 56, y: headY + 22, width: 112, height: 46))

            // Eyes
            context.setStrokeColor(rgb(0x2B1E1A))
            context.setFillColor(rgb(0x2B1E1A))
            context.setLineWidth(4.5)
            context.setLineCap(.round)
            for side in [CGFloat(-1), 1] {
                let ex = x + side * 20, ey = headY + 8
                switch person.eyes {
                case .open: context.fillEllipse(in: CGRect(x: ex - 6, y: ey - 7, width: 12, height: 14))
                case .away: context.fillEllipse(in: CGRect(x: ex - 6 + 9, y: ey - 7, width: 12, height: 14))
                case .closed:
                    context.move(to: CGPoint(x: ex - 9, y: ey))
                    context.addQuadCurve(to: CGPoint(x: ex + 9, y: ey), control: CGPoint(x: ex, y: ey - 9))
                    context.strokePath()
                }
            }
            // Cheeks
            context.setFillColor(rgb(0xE9776A, 0.35))
            context.fillEllipse(in: CGRect(x: x - 42, y: headY - 24, width: 22, height: 14))
            context.fillEllipse(in: CGRect(x: x + 20, y: headY - 24, width: 22, height: 14))
            // Mouth
            context.setStrokeColor(rgb(0x7A2E2A))
            context.setLineWidth(4.5)
            switch person.mouth {
            case .smile:
                context.move(to: CGPoint(x: x - 18, y: headY - 20))
                context.addQuadCurve(to: CGPoint(x: x + 18, y: headY - 20), control: CGPoint(x: x, y: headY - 46))
                context.strokePath()
            case .laugh:
                context.setFillColor(rgb(0x7A2E2A))
                context.move(to: CGPoint(x: x - 22, y: headY - 20))
                context.addQuadCurve(to: CGPoint(x: x + 22, y: headY - 20), control: CGPoint(x: x, y: headY - 62))
                context.closePath()
                context.fillPath()
            case .flat:
                context.move(to: CGPoint(x: x - 12, y: headY - 28))
                context.addLine(to: CGPoint(x: x + 12, y: headY - 28))
                context.strokePath()
            }

            // Hands: arms thrown up in a cheer, or a hand over the mouth when someone's cracking up.
            for (side, pose) in [(CGFloat(-1), person.left), (CGFloat(1), person.right)] where pose != .down {
                let shoulder = CGPoint(x: x + side * 82, y: headY - 78)
                let hand = pose == .up ? CGPoint(x: x + side * 128, y: headY + 92)
                                       : CGPoint(x: x + side * 26, y: headY - 30)
                context.setStrokeColor(rgb(person.shirt))
                context.setLineWidth(34)
                context.setLineCap(.round)
                context.move(to: shoulder)
                context.addLine(to: pose == .up ? CGPoint(x: hand.x, y: hand.y - 30) : hand)
                context.strokePath()
                context.setFillColor(rgb(person.skin))
                context.fillEllipse(in: CGRect(x: hand.x - 22, y: hand.y - 22, width: 44, height: 44))
                if pose == .up {
                    for f in -2...2 {                                   // fingers fanned out
                        let angle = CGFloat(f) * 0.32
                        context.saveGState()
                        context.translateBy(x: hand.x, y: hand.y + 12)
                        context.rotate(by: -angle)
                        context.fillEllipse(in: CGRect(x: -6, y: 6, width: 12, height: 32))
                        context.restoreGState()
                    }
                }
            }
        }
    }
}
#endif
