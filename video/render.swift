// Renders the Reclaim launch video (kinetic typography, 1080x1920, 30 fps, 120 BPM) with Core Graphics.
// Usage: swift render.swift out.mp4 [still-time-seconds out.png]
import AppKit
import AVFoundation
import CoreText

let W = 1080, H = 1920, FPS = 30, DURATION = 19.0
let paper = NSColor(srgbRed: 0.984, green: 0.953, blue: 0.937, alpha: 1).cgColor
let ink = NSColor(srgbRed: 0.169, green: 0.118, blue: 0.102, alpha: 1).cgColor
let red = NSColor(srgbRed: 0.812, green: 0.212, blue: 0.149, alpha: 1).cgColor
let gold = NSColor(srgbRed: 0.91, green: 0.72, blue: 0.29, alpha: 1).cgColor
let FONT = "HelveticaNeue-CondensedBlack"

func clamp(_ x: Double) -> Double { min(1, max(0, x)) }
func eo(_ t: Double) -> Double { 1 - pow(1 - clamp(t), 4) }
func back(_ t: Double) -> Double { let c1 = 1.70158, c3 = c1 + 1, x = clamp(t) - 1; return 1 + c3 * x * x * x + c1 * x * x }
func lerp(_ a: Double, _ b: Double, _ t: Double) -> Double { a + (b - a) * t }

struct Canvas {
    let c: CGContext
    func fit(_ s: String, _ width: Double, font: String = FONT, tracking: Double = 0) -> Double {
        let f = CTFontCreateWithName(font as CFString, 100, nil)
        let a = NSAttributedString(string: s, attributes: [.font: f, .kern: tracking])
        let w = CTLineGetTypographicBounds(CTLineCreateWithAttributedString(a), nil, nil, nil)
        return 100 * width / w
    }
    func text(_ s: String, size: Double, x: Double, y: Double, color: CGColor, font: String = FONT, tracking: Double = 0,
              scale: Double = 1, sy: Double? = nil, rot: Double = 0, alpha: Double = 1,
              outline: Double = 0, anchorLeft: Bool = false) {
        guard alpha > 0.001 else { return }
        let f = CTFontCreateWithName(font as CFString, size, nil)
        let a = NSAttributedString(string: s, attributes: [.font: f, .kern: tracking,
                                                            kCTForegroundColorFromContextAttributeName as NSAttributedString.Key: true])
        let line = CTLineCreateWithAttributedString(a)
        let w = CTLineGetTypographicBounds(line, nil, nil, nil)
        let cap = CTFontGetCapHeight(f)
        c.saveGState()
        c.translateBy(x: x, y: y)
        c.rotate(by: rot)
        c.scaleBy(x: scale, y: sy ?? scale)
        c.setAlpha(alpha)
        c.textMatrix = CGAffineTransform(scaleX: 1, y: -1)
        c.textPosition = CGPoint(x: anchorLeft ? 0 : -w / 2, y: cap / 2)
        if outline > 0 {
            c.setTextDrawingMode(.stroke); c.setStrokeColor(color); c.setLineWidth(outline); c.setLineJoin(.round)
        } else {
            c.setTextDrawingMode(.fill); c.setFillColor(color)
        }
        CTLineDraw(line, c)
        c.restoreGState()
    }
    func rect(_ r: CGRect, _ color: CGColor, alpha: Double = 1) { c.saveGState(); c.setAlpha(alpha); c.setFillColor(color); c.fill(r); c.restoreGState() }
}

func commas(_ n: Int) -> String { let f = NumberFormatter(); f.numberStyle = .decimal; f.groupingSeparator = ","; return f.string(from: NSNumber(value: n))! }

// ---- Launch video v2: pain hook -> real app footage with captions -> payoff -> CTA ----
let footageDir = FileManager.default.currentDirectoryPath + "/footage"   // run from video/
var cache: [Int: CGImage] = [:]
func footage(_ i: Int) -> CGImage? {
    let idx = max(0, min(524, i))
    if let c = cache[idx] { return c }
    let url = URL(fileURLWithPath: String(format: "\(footageDir)/k%04d.png", idx)) as CFURL
    guard let src = CGImageSourceCreateWithURL(url, nil), let img = CGImageSourceCreateImageAtIndex(src, 0, nil) else { return nil }
    if cache.count > 60 { cache.removeAll() }
    cache[idx] = img
    return img
}

let beat = 0.5
let starts: [Double] = [0, 2, 4.5, 9, 11, 13, 16, 19]
let bgs: [CGColor] = [ink, gold, paper, ink, red, ink, paper]

extension Canvas {
    /// TikTok-style caption block that pops in.
    func pill(_ s: String, x: Double, y: Double, lt: Double, at: Double, fill: CGColor, textColor: CGColor, rot: Double = -0.05, size: Double = 78, until: Double = .infinity) {
        guard lt >= at, lt < until else { return }
        let p = back((lt - at) / 0.22)
        let f = CTFontCreateWithName(FONT as CFString, size, nil)
        let l = CTLineCreateWithAttributedString(NSAttributedString(string: s, attributes: [.font: f]))
        let w = CTLineGetTypographicBounds(l, nil, nil, nil) + 70, h = size * 1.5
        c.saveGState()
        c.translateBy(x: x, y: y); c.rotate(by: rot); c.scaleBy(x: p, y: p)
        c.setShadow(offset: CGSize(width: 0, height: 10), blur: 24, color: NSColor.black.withAlphaComponent(0.3).cgColor)
        c.setFillColor(fill)
        c.addPath(CGPath(roundedRect: CGRect(x: -w / 2, y: -h / 2, width: w, height: h), cornerWidth: h / 2, cornerHeight: h / 2, transform: nil))
        c.fillPath()
        c.restoreGState()
        text(s, size: size, x: x, y: y + 4, color: textColor, scale: p, rot: rot)
    }
    /// The simulator footage in a phone frame that bleeds off the bottom.
    func phone(_ idx: Int, lt: Double, top: Double = 330, width: Double = 800) {
        guard let img = footage(idx) else { return }
        let h = width * Double(img.height) / Double(img.width)
        let rise = (1 - eo(lt / 0.35)) * 500
        let r = CGRect(x: (Double(W) - width) / 2, y: top + rise, width: width, height: h)
        c.saveGState()
        c.setShadow(offset: CGSize(width: 0, height: 24), blur: 50, color: NSColor.black.withAlphaComponent(0.45).cgColor)
        c.setFillColor(ink)
        c.addPath(CGPath(roundedRect: r.insetBy(dx: -14, dy: -14), cornerWidth: 90, cornerHeight: 90, transform: nil)); c.fillPath()
        c.restoreGState()
        c.saveGState()
        c.addPath(CGPath(roundedRect: r, cornerWidth: 76, cornerHeight: 76, transform: nil)); c.clip()
        c.translateBy(x: r.minX, y: r.maxY); c.scaleBy(x: 1, y: -1)      // CGImage draws bottom-up
        c.draw(img, in: CGRect(x: 0, y: 0, width: width, height: h))
        c.restoreGState()
    }
}

func headline(_ cv: Canvas, _ lines: [String], lt: Double, color: CGColor, accent: CGColor? = nil, y: Double = 150, size: Double = 150) {
    for (i, s) in lines.enumerated() {
        let at = Double(i) * 0.12
        let p = back((lt - at) / 0.28)
        let fs = min(size, cv.fit(s, Double(W) * 0.93))
        cv.text(s, size: fs, x: Double(W) / 2, y: y + Double(i) * size * 0.92, color: (i == lines.count - 1 ? accent : nil) ?? color,
                scale: 0.6 + 0.4 * p, alpha: clamp((lt - at) / 0.08))
    }
}

func draw(_ cv: Canvas, t: Double) {
    let c = cv.c
    let scene = (0..<7).last(where: { t >= starts[$0] })!
    let lt = t - starts[scene]
    let cx = Double(W) / 2, cy = Double(H) / 2

    cv.rect(CGRect(x: 0, y: 0, width: W, height: H), scene > 0 ? bgs[scene - 1] : bgs[0])
    let wipe = scene == 0 ? 1 : eo(lt / 0.2)
    cv.rect(CGRect(x: Double(W) * (1 - wipe), y: 0, width: Double(W) * wipe, height: Double(H)), bgs[scene])

    let phase = t.truncatingRemainder(dividingBy: beat)
    let punch = 1 + 0.015 * exp(-9 * phase)
    c.saveGState()
    c.translateBy(x: cx, y: cy); c.scaleBy(x: punch, y: punch); c.translateBy(x: -cx, y: -cy)

    switch scene {
    case 0: // Hook: the notification everyone hates
        cv.text("POV:", size: 120, x: cx, y: 250, color: gold, alpha: clamp(lt / 0.1), outline: 0)
        let shake = sin(lt * 70) * 0.025 * exp(-lt * 1.2)
        let pop = back(lt / 0.25)
        c.saveGState()
        c.translateBy(x: cx, y: 780); c.rotate(by: shake); c.scaleBy(x: pop, y: pop)
        c.setShadow(offset: CGSize(width: 0, height: 20), blur: 50, color: NSColor.black.withAlphaComponent(0.5).cgColor)
        c.setFillColor(paper)
        c.addPath(CGPath(roundedRect: CGRect(x: -430, y: -230, width: 860, height: 460), cornerWidth: 56, cornerHeight: 56, transform: nil)); c.fillPath()
        c.restoreGState()
        c.saveGState(); c.translateBy(x: cx, y: 780); c.rotate(by: shake); c.scaleBy(x: pop, y: pop)
        cv.text("iPhone Storage Full", size: 62, x: 0, y: -120, color: ink, font: "HelveticaNeue-Bold")
        cv.text("You can’t take photos or videos", size: 42, x: 0, y: -30, color: ink, font: "HelveticaNeue")
        cv.text("because your storage is full.", size: 42, x: 0, y: 25, color: ink, font: "HelveticaNeue")
        cv.rect(CGRect(x: -380, y: 90, width: 760, height: 90), NSColor(white: 0.9, alpha: 1).cgColor)
        cv.text("Manage Storage", size: 48, x: 0, y: 136, color: NSColor(srgbRed: 0, green: 0.48, blue: 1, alpha: 1).cgColor, font: "HelveticaNeue-Medium")
        c.restoreGState()
        cv.text("AGAIN.", size: cv.fit("AGAIN.", Double(W) * 0.9), x: cx, y: 1330, color: red, scale: 0.5 + 0.5 * back((lt - 0.7) / 0.3), alpha: clamp((lt - 0.7) / 0.05))
        cv.text("and you have 38,214 photos 🫠", size: 54, x: cx, y: 1640, color: paper, font: "HelveticaNeue-Medium", alpha: eo((lt - 1.2) / 0.3))
    case 1: // The scan
        headline(cv, ["400 GROUPS OF", "THE SAME PHOTO."], lt: lt, color: ink, accent: red, size: 140)
        cv.phone(60 + Int(lt * 40), lt: lt, top: 420)
        cv.pill("1,202 extras 😳", x: cx, y: 1280, lt: lt, at: 1.2, fill: ink, textColor: paper)
    case 2: // The burst
        headline(cv, ["4 SHOTS.", "1 KEEPER."], lt: lt, color: ink, accent: red)
        cv.phone(165 + Int(lt * 26), lt: lt, top: 480)
        cv.pill("the good one ✅", x: 540, y: 850, lt: lt, at: 0.7, fill: red, textColor: paper, rot: -0.04, size: 90, until: 3.1)
        cv.pill("someone blinked 😑", x: 540, y: 850, lt: lt, at: 3.2, fill: gold, textColor: ink, rot: -0.05, until: 3.85)
        cv.pill("someone looked away 🙄", x: 540, y: 850, lt: lt, at: 3.9, fill: gold, textColor: ink, rot: 0.04, size: 70)
    case 3: // Swipe, done
        headline(cv, ["SWIPE.", "SWIPE. DONE."], lt: lt, color: paper, accent: gold)
        cv.phone(300 + Int(lt * 60), lt: lt, top: 480)
    case 4: // Safety
        headline(cv, ["NOTHING’S DELETED", "UNTIL YOU SAY SO."], lt: lt, color: paper, accent: ink, size: 130)
        cv.phone(440 + Int(lt * 34), lt: lt, top: 480)
        cv.pill("full control 🔒", x: cx, y: 1500, lt: lt, at: 0.8, fill: paper, textColor: red)
    case 5: // Payoff
        let gb = 5.6 * eo(lt / 1.4)
        cv.text("I GOT", size: 150, x: cx, y: 360, color: paper, alpha: clamp(lt / 0.1))
        cv.text(String(format: "%.1f", gb), size: cv.fit("5.6", Double(W) * 0.74), x: cx - 100, y: 800, color: gold, scale: 0.7 + 0.3 * back(lt / 0.3))
        cv.text("GB", size: cv.fit("GB", Double(W) * 0.26), x: cx + 380, y: 950, color: paper, alpha: eo((lt - 0.3) / 0.25))
        cv.text("BACK.", size: cv.fit("BACK.", Double(W) * 0.9), x: cx, y: 1280, color: red, scale: 0.5 + 0.5 * back((lt - 1.2) / 0.35), alpha: clamp((lt - 1.2) / 0.05))
        cv.text("in about 4 minutes 😮‍💨", size: 62, x: cx, y: 1560, color: paper, font: "HelveticaNeue-Medium", alpha: eo((lt - 1.9) / 0.4))
        // Confetti once the number lands.
        if lt > 1.2 {
            var g = SystemRandomNumberGenerator(); _ = g
            for i in 0..<70 {
                let seed = Double(i) * 12.9898
                func r(_ k: Double) -> Double { let v = sin(seed * k) * 43758.5453; return v - floor(v) }
                let ct = lt - 1.2
                let x = cx + (r(1.3) - 0.5) * 1200 * min(1, ct * 1.6) 
                let y = 1280 - 700 * ct * (0.6 + r(2.1)) + 1500 * ct * ct * (0.5 + r(3.7) * 0.5)
                c.saveGState(); c.translateBy(x: x, y: y); c.rotate(by: ct * (3 + r(4.4) * 8) * (r(5.1) > 0.5 ? 1 : -1))
                c.setFillColor([red, gold, paper][i % 3]); c.fill(CGRect(x: -9, y: -5, width: 18, height: 10)); c.restoreGState()
            }
        }
    default: // CTA
        let items: [(String, CGColor, Double)] = [("FREE.", ink, 0), ("OPEN SOURCE.", red, 0.25), ("100% ON-DEVICE.", ink, 0.5)]
        for (i, (s, col, at)) in items.enumerated() {
            let p = back((lt - at) / 0.3)
            cv.text(s, size: min(210, cv.fit(s, Double(W) * 0.92)), x: cx + (1 - p) * (i % 2 == 0 ? -800 : 800), y: 330 + Double(i) * 220, color: col)
        }
        cv.text("iPhone + Mac.", size: 70, x: cx, y: 1030, color: ink, font: "HelveticaNeue-Medium", alpha: eo((lt - 0.9) / 0.3))
        cv.rect(CGRect(x: 90, y: 1130, width: (Double(W) - 180) * eo((lt - 1.0) / 0.4), height: 6), ink)
        cv.text("RECLAIM", size: cv.fit("RECLAIM", Double(W) * 0.9), x: cx, y: 1380, color: red, scale: 0.6 + 0.4 * back((lt - 1.2) / 0.35), alpha: clamp((lt - 1.2) / 0.05))
        cv.text("github.com/ganeshk254/reclaim", size: cv.fit("github.com/ganeshk254/reclaim", Double(W) * 0.9, font: "HelveticaNeue-Bold"), x: cx, y: 1640, color: ink, font: "HelveticaNeue-Bold", alpha: eo((lt - 1.6) / 0.3))
        cv.text("⭐ star it so more people find it", size: 48, x: cx, y: 1740, color: ink, font: "HelveticaNeue-Medium", alpha: 0.75 * eo((lt - 2.0) / 0.3))
    }
    c.restoreGState()
    if t > DURATION - 0.3 { cv.rect(CGRect(x: 0, y: 0, width: W, height: H), paper, alpha: clamp((t - (DURATION - 0.3)) / 0.3)) }
}

func makeContext(_ buf: UnsafeMutableRawPointer, bytesPerRow: Int) -> CGContext {
    let ctx = CGContext(data: buf, width: W, height: H, bitsPerComponent: 8, bytesPerRow: bytesPerRow,
                        space: CGColorSpace(name: CGColorSpace.sRGB)!,
                        bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue)!
    ctx.translateBy(x: 0, y: Double(H)); ctx.scaleBy(x: 1, y: -1)   // top-left origin
    ctx.setShouldAntialias(true); ctx.setAllowsFontSmoothing(true)
    return ctx
}

let args = CommandLine.arguments
if args.count >= 4, let t = Double(args[2]) {   // single still, for quick checks
    var pixels = [UInt8](repeating: 0, count: W * H * 4)
    pixels.withUnsafeMutableBytes { raw in
        let ctx = makeContext(raw.baseAddress!, bytesPerRow: W * 4)
        draw(Canvas(c: ctx), t: t)
        let img = ctx.makeImage()!
        try! NSBitmapImageRep(cgImage: img).representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: args[3]))
    }
    exit(0)
}

let out = URL(fileURLWithPath: args[1])
try? FileManager.default.removeItem(at: out)
let writer = try! AVAssetWriter(outputURL: out, fileType: .mp4)
let input = AVAssetWriterInput(mediaType: .video, outputSettings: [
    AVVideoCodecKey: AVVideoCodecType.h264, AVVideoWidthKey: W, AVVideoHeightKey: H,
    AVVideoCompressionPropertiesKey: [AVVideoAverageBitRateKey: 14_000_000, AVVideoProfileLevelKey: AVVideoProfileLevelH264HighAutoLevel]])
let adaptor = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: input, sourcePixelBufferAttributes: [
    kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA, kCVPixelBufferWidthKey as String: W, kCVPixelBufferHeightKey as String: H])
writer.add(input)
writer.startWriting(); writer.startSession(atSourceTime: .zero)
let frames = Int(DURATION * Double(FPS))
for i in 0..<frames {
    while !input.isReadyForMoreMediaData { usleep(2000) }
    var pb: CVPixelBuffer?
    CVPixelBufferPoolCreatePixelBuffer(nil, adaptor.pixelBufferPool!, &pb)
    CVPixelBufferLockBaseAddress(pb!, [])
    let ctx = makeContext(CVPixelBufferGetBaseAddress(pb!)!, bytesPerRow: CVPixelBufferGetBytesPerRow(pb!))
    draw(Canvas(c: ctx), t: Double(i) / Double(FPS))
    CVPixelBufferUnlockBaseAddress(pb!, [])
    adaptor.append(pb!, withPresentationTime: CMTime(value: CMTimeValue(i), timescale: CMTimeScale(FPS)))
}
input.markAsFinished()
let sem = DispatchSemaphore(value: 0)
writer.finishWriting { sem.signal() }
sem.wait()
print("wrote \(out.path)")
