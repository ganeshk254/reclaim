// Renders the Reclaim launch video (kinetic typography, 1080x1920, 30 fps, 120 BPM) with Core Graphics.
// Usage: swift render.swift out.mp4 [still-time-seconds out.png]
import AppKit
import AVFoundation
import CoreText

let W = 1080, H = 1920, FPS = 30, DURATION = 20.0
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

// Scenes start on the beat (120 BPM = one beat every 0.5 s).
let starts: [Double] = [0, 2.5, 5, 7.5, 10, 12.5, 16.5, 20]
let bgs: [CGColor] = [paper, ink, red, ink, paper, ink, paper]
let beat = 0.5

func draw(_ cv: Canvas, t: Double) {
    let c = cv.c
    let scene = (0..<7).last(where: { t >= starts[$0] })!
    let lt = t - starts[scene]
    let cx = Double(W) / 2, cy = Double(H) / 2
    let tw = Double(W) * 0.9

    // Background, with a quick wipe from the previous scene's colour.
    cv.rect(CGRect(x: 0, y: 0, width: W, height: H), scene > 0 ? bgs[scene - 1] : bgs[0])
    let wipe = scene == 0 ? 1 : eo(lt / 0.22)
    cv.rect(CGRect(x: Double(W) * (1 - wipe), y: 0, width: Double(W) * wipe, height: Double(H)), bgs[scene])

    // Every beat the whole frame punches in a touch.
    let phase = t.truncatingRemainder(dividingBy: beat)
    let punch = 1 + 0.025 * exp(-9 * phase)
    c.saveGState()
    c.translateBy(x: cx, y: cy); c.scaleBy(x: punch, y: punch); c.translateBy(x: -cx, y: -cy)

    switch scene {
    case 0: // The library
        let n = Int(38214 * eo(lt / 1.6))
        let s = cv.fit("38,214", tw)
        let p = back(lt / 0.3)
        cv.text(commas(n), size: s, x: cx, y: cy - 80, color: ink, scale: 0.6 + 0.4 * p, alpha: clamp(lt / 0.1))
        cv.text("PHOTOS", size: cv.fit("PHOTOS", tw * 0.62, tracking: 14), x: cx, y: cy + 330, color: red,
                tracking: 14, alpha: eo((lt - 0.5) / 0.3))
        cv.text("in your library.", size: 64, x: cx, y: cy + 450, color: ink, font: "HelveticaNeue-Medium", alpha: eo((lt - 1.1) / 0.4))
        cv.text("(honestly, how many of them are the same shot?)", size: 36, x: cx, y: cy + 540, color: ink,
                font: "HelveticaNeue-Italic", alpha: 0.6 * eo((lt - 1.7) / 0.4))
    case 1: // Same photo, over and over
        let rows = 8
        let rowH = Double(H) / Double(rows)
        let size = cv.fit("SAME PHOTO.", tw * 1.02)
        for i in 0..<rows {
            let at = Double(i) * 0.25
            let p = back((lt - at) / 0.25)
            guard lt >= at else { continue }
            let y = rowH * (Double(i) + 0.5)
            let last = i == rows - 1
            let slide = (1 - p) * (i % 2 == 0 ? -400 : 400)
            if last {
                cv.text("SAME PHOTO.", size: size, x: cx + slide, y: y, color: red, alpha: min(1, p + 0.2))
            } else {
                cv.text("SAME PHOTO.", size: size, x: cx + slide, y: y, color: paper, alpha: min(1, p + 0.2), outline: 3)
            }
        }
    case 2: // Extras
        let n = Int(1202 * eo(lt / 1.1))
        cv.text(commas(n), size: cv.fit("1,202", tw), x: cx, y: cy - 120, color: paper, scale: 0.7 + 0.3 * back(lt / 0.3))
        cv.text("LIKELY", size: cv.fit("LIKELY", tw * 0.5, tracking: 18), x: cx, y: cy + 280, color: ink, tracking: 18, alpha: eo((lt - 0.4) / 0.2))
        cv.text("EXTRAS.", size: cv.fit("EXTRAS.", tw), x: cx, y: cy + 520, color: ink, scale: 0.5 + 0.5 * back((lt - 0.7) / 0.35), alpha: clamp((lt - 0.7) / 0.1))
    case 3: // The payoff
        let gb = 5.6 * eo(lt / 1.2)
        let label = String(format: "%.1f", gb)
        let size = cv.fit("5.6", tw * 0.78)
        cv.text(label, size: size, x: cx - 120, y: cy - 60, color: paper, scale: 0.7 + 0.3 * back(lt / 0.3))
        cv.text("GB", size: cv.fit("GB", tw * 0.3), x: cx + 340, y: cy + 110, color: gold, alpha: eo((lt - 0.3) / 0.25))
        cv.text("BACK.", size: cv.fit("BACK.", tw), x: cx, y: cy + 480, color: red, scale: 0.5 + 0.5 * back((lt - 1.0) / 0.4), alpha: clamp((lt - 1.0) / 0.1))
        cv.text("on a normal phone. no really.", size: 40, x: cx, y: cy + 650, color: paper, font: "HelveticaNeue-Italic", alpha: 0.7 * eo((lt - 1.7) / 0.4))
    case 4: // The name
        let word = Array("RECLAIM")
        let size = cv.fit("RECLAIM", tw * 1.05)
        // Letters measured individually so they land in place.
        let f = CTFontCreateWithName(FONT as CFString, size, nil)
        var widths: [Double] = []
        for ch in word {
            let l = CTLineCreateWithAttributedString(NSAttributedString(string: String(ch), attributes: [.font: f]))
            widths.append(CTLineGetTypographicBounds(l, nil, nil, nil))
        }
        let total = widths.reduce(0, +)
        var x = cx - total / 2
        for (i, ch) in word.enumerated() {
            let at = Double(i) * 0.06
            let p = back((lt - at) / 0.3)
            let drop = (1 - p) * -900
            cv.text(String(ch), size: size, x: x + widths[i] / 2, y: cy - 60 + drop, color: red, alpha: clamp((lt - at) / 0.05))
            x += widths[i]
        }
        cv.text("THE NEAR-DUPLICATE", size: cv.fit("THE NEAR-DUPLICATE", tw * 0.75, tracking: 8), x: cx, y: cy + 250, color: ink, tracking: 8, alpha: eo((lt - 0.7) / 0.3))
        cv.text("PHOTO CLEANER.", size: cv.fit("THE NEAR-DUPLICATE", tw * 0.75, tracking: 8), x: cx, y: cy + 350, color: ink, tracking: 8, alpha: eo((lt - 0.9) / 0.3))
    case 5: // The pitch
        let lines: [(String, CGColor)] = [("100%", paper), ("ON-DEVICE.", red), ("ZERO", paper), ("UPLOADS.", gold), ("FREE.", paper), ("OPEN SOURCE.", red)]
        // Two lines per beat pair, stacked, each sliding in from alternating sides.
        let rowH = Double(H) / 6.4
        for (i, (s, col)) in lines.enumerated() {
            let at = Double(i) * 0.5 - (i >= 2 ? 0 : 0)
            guard lt >= at else { continue }
            let p = back((lt - at) / 0.3)
            let y = rowH * (Double(i) + 0.9) + 40
            let size = cv.fit(s, s.count < 6 ? tw * 0.55 : tw * 0.98)
            cv.text(s, size: size, x: cx + (1 - p) * (i % 2 == 0 ? -700 : 700), y: y, color: col)
        }
        cv.text("your photos never leave your phone.", size: 40, x: cx, y: Double(H) - 150, color: paper, font: "HelveticaNeue-Italic", alpha: 0.7 * eo((lt - 3.1) / 0.4))
    default: // Call to action
        cv.text("iPHONE + MAC.", size: cv.fit("iPHONE + MAC.", tw * 0.9, tracking: 6), x: cx, y: cy - 520, color: ink, tracking: 6, scale: 0.6 + 0.4 * back(lt / 0.35), alpha: clamp(lt / 0.1))
        cv.text("RECLAIM", size: cv.fit("RECLAIM", tw), x: cx, y: cy - 200, color: red, scale: 0.6 + 0.4 * back((lt - 0.5) / 0.35), alpha: clamp((lt - 0.5) / 0.1))
        // Star it
        let sp = back((lt - 1.0) / 0.4)
        cv.rect(CGRect(x: 90, y: cy + 20, width: (Double(W) - 180) * eo((lt - 0.9) / 0.4), height: 6), ink)
        cv.text("★ STAR IT.", size: cv.fit("★ STAR IT.", tw * 0.8), x: cx, y: cy + 260, color: ink, font: FONT, scale: 0.5 + 0.5 * sp, alpha: clamp((lt - 1.0) / 0.1))
        cv.text("github.com/ganeshk254/reclaim", size: cv.fit("github.com/ganeshk254/reclaim", tw * 0.92, font: "HelveticaNeue-Bold"), x: cx, y: cy + 520, color: red, font: "HelveticaNeue-Bold", alpha: eo((lt - 1.5) / 0.4))
        cv.text("free · open source · MIT", size: 44, x: cx, y: cy + 640, color: ink, font: "HelveticaNeue-Medium", alpha: 0.7 * eo((lt - 1.9) / 0.4))
    }
    c.restoreGState()

    // Fade out at the very end.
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
