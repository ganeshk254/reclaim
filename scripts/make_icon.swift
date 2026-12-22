#!/usr/bin/env swift
// Draws the Reclaim app icon for macOS (Resources/AppIcon.icns) and iOS (iOS/Assets.xcassets).
// Usage: swift scripts/make_icon.swift [preview-output-dir]
//
// The mark: two copies of the same photo. One is kept, out in front; its tinted
// duplicate goes in the trash can, tipping the lid open.
import AppKit
import SwiftUI

// MARK: Palette

func rgb(_ hex: UInt32, _ alpha: CGFloat = 1) -> CGColor {
    CGColor(srgbRed: CGFloat(hex >> 16 & 255) / 255, green: CGFloat(hex >> 8 & 255) / 255,
            blue: CGFloat(hex & 255) / 255, alpha: alpha)
}
let tileTop = rgb(0xE2503F), tileBottom = rgb(0xC9301F), paper = rgb(0xFBF5EE), tint = rgb(0xF4B3A6)

// MARK: Deterministic randomness

struct SeededRandom {
    var state: UInt64
    mutating func next() -> CGFloat { // 0..<1, splitmix64
        state &+= 0x9E3779B97F4A7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
        z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
        return CGFloat((z ^ (z >> 31)) >> 11) / CGFloat(1 << 53)
    }
    mutating func signed() -> CGFloat { next() * 2 - 1 }
}

// MARK: Geometry (1024 canvas, y down)

func P(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x, y: y) }

/// One hand-cut print, centred on the origin. The hills run into the bottom border.
let printOuter = [P(-176, -214), P(-160, -228), P(0, -222), P(162, -230), P(178, -212), P(172, 0),
                  P(180, 212), P(162, 230), P(0, 224), P(-164, 228), P(-180, 210), P(-173, 0)]
let printSky = [P(-138, -186), P(0, -182), P(140, -188), P(136, 0), P(137, 76), P(72, -13), P(54, -14),
                P(16, 30), P(-42, -54), P(-62, -52), P(-137, 60), P(-136, 0)]
let printSun = [P(89, -102), P(73, -80), P(46, -79), P(24, -97), P(23, -124), P(41, -145),
                P(68, -146), P(88, -128)]

struct Placement { var x, y, degrees, scale: CGFloat }

struct Mark {
    var binned: Placement
    var kept: Placement
    var lid: Placement
    var bin: [CGPoint]
    var ribs: [[CGPoint]]
    var ribWidth: CGFloat
    var gap: CGFloat          // red breathing room between layers
}

/// Lid bar and its handle loop, centred on the bar.
let lidBar = [P(-262, -14), P(-246, -30), P(0, -34), P(248, -29), P(262, -13), P(258, 18), P(244, 30),
              P(0, 27), P(-246, 31), P(-259, 17)]
let lidHandle = [P(-92, -20), P(-84, -76), P(-68, -92), P(0, -95), P(70, -91), P(86, -75), P(92, -20),
                 P(48, -20), P(44, -54), P(0, -57), P(-43, -54), P(-48, -20)]

/// The can is drawn full size around x = 512, then shrunk and moved right to leave room for the keeper.
let canScale: CGFloat = 0.82
func inCan(_ p: CGPoint) -> CGPoint { P(668 + (p.x - 512) * canScale, 206 + (p.y - 130) * canScale) }
func inCan(_ at: Placement) -> Placement {
    let p = inCan(P(at.x, at.y))
    return Placement(x: p.x, y: p.y, degrees: at.degrees, scale: at.scale * canScale)
}

func makeMark(ribs: [[CGPoint]], ribWidth: CGFloat, gap: CGFloat) -> Mark {
    Mark(
        binned: inCan(Placement(x: 528, y: 480, degrees: 7, scale: 0.88)),
        kept: Placement(x: 322, y: 606, degrees: -7, scale: 0.88),
        lid: inCan(Placement(x: 512, y: 218, degrees: 9, scale: 0.96)),
        bin: [P(296, 540), P(512, 535), P(730, 541), P(714, 700), P(690, 846), P(668, 868),
              P(512, 863), P(382, 869), P(360, 847), P(328, 700)].map(inCan),
        ribs: ribs.map { $0.map(inCan) }, ribWidth: ribWidth, gap: gap)
}

let threeRibs = [[P(426, 606), P(446, 800)], [P(523, 602), P(521, 798)], [P(620, 606), P(600, 800)]]
let fullMark = makeMark(ribs: threeRibs, ribWidth: 28, gap: 22)
let mediumMark = makeMark(ribs: threeRibs, ribWidth: 34, gap: 26)
/// 32 px: two ribs instead of three, and a wider gap, so nothing blurs together.
let compactMark = makeMark(ribs: [[P(486, 620), P(488, 790)], [P(606, 620), P(600, 790)]], ribWidth: 42, gap: 32)

func place(_ pts: [CGPoint], _ at: Placement) -> CGPath {
    let a = at.degrees * .pi / 180, c = cos(a) * at.scale, s = sin(a) * at.scale
    return polygon(pts.map { P(at.x + $0.x * c - $0.y * s, at.y + $0.x * s + $0.y * c) })
}

func polygon(_ pts: [CGPoint]) -> CGPath {
    let p = CGMutablePath()
    p.addLines(between: pts)
    p.closeSubpath()
    return p
}

/// One filled path for a marker-like stroke whose width drifts and whose ends are faceted.
func marker(_ pts: [CGPoint], width: CGFloat, wobble: CGFloat, seed: UInt64) -> CGPath {
    var rng = SeededRandom(state: seed)
    let phase = rng.next() * 6, phase2 = rng.next() * 6
    var samples: [(CGPoint, CGFloat)] = []
    var travelled: CGFloat = 0
    for (a, b) in zip(pts, pts.dropFirst()) {
        let length = hypot(b.x - a.x, b.y - a.y)
        let steps = max(1, Int(length / 24))
        for i in 0..<steps {
            let t = CGFloat(i) / CGFloat(steps), d = travelled + length * t
            let w = width * (1 + wobble * (0.6 * sin(d / 71 + phase) + 0.4 * sin(d / 29 + phase2)))
            samples.append((P(a.x + (b.x - a.x) * t, a.y + (b.y - a.y) * t), w / 2))
        }
        travelled += length
    }
    samples.append((pts.last!, width * 0.42))

    let path = CGMutablePath()
    func add(_ poly: [CGPoint]) { // consistent winding so overlaps union under nonzero fill
        var area: CGFloat = 0
        for i in poly.indices {
            let q = poly[(i + 1) % poly.count]
            area += poly[i].x * q.y - q.x * poly[i].y
        }
        path.addPath(polygon(area < 0 ? poly.reversed() : poly))
    }
    for (i, (c, r)) in samples.enumerated() {
        let sides = i == 0 || i == samples.count - 1 ? 7 : 20 // facet only the ends
        add((0..<sides).map { let a = CGFloat($0) / CGFloat(sides) * 2 * .pi + 0.35; return P(c.x + cos(a) * r, c.y + sin(a) * r) })
    }
    for (s, e) in zip(samples, samples.dropFirst()) {
        let dx = e.0.x - s.0.x, dy = e.0.y - s.0.y, l = max(hypot(dx, dy), 0.001)
        let n = P(-dy / l, dx / l)
        add([P(s.0.x + n.x * s.1, s.0.y + n.y * s.1), P(e.0.x + n.x * e.1, e.0.y + n.y * e.1),
             P(e.0.x - n.x * e.1, e.0.y - n.y * e.1), P(s.0.x - n.x * s.1, s.0.y - n.y * s.1)])
    }
    return path
}

// MARK: Rendering

/// `fullBleed` fills the whole square, for iOS, which rounds the corners itself.
func render(pixels: Int, fullBleed: Bool = false) -> CGImage {
    let ctx = CGContext(data: nil, width: pixels, height: pixels, bitsPerComponent: 8, bytesPerRow: 0,
                        space: CGColorSpace(name: CGColorSpace.sRGB)!,
                        bitmapInfo: (fullBleed ? CGImageAlphaInfo.noneSkipLast : .premultipliedLast).rawValue)!
    let scale = CGFloat(pixels) / 1024
    ctx.scaleBy(x: scale, y: scale)
    ctx.translateBy(x: 0, y: 1024)
    ctx.scaleBy(x: 1, y: -1)
    ctx.interpolationQuality = .high
    if fullBleed {
        let zoom: CGFloat = 1024 / 824
        ctx.scaleBy(x: zoom, y: zoom)
        ctx.translateBy(x: -100, y: -100)
    }

    let mark = pixels <= 32 ? compactMark : pixels <= 64 ? mediumMark : fullMark
    let tileRect = CGRect(x: 100, y: 100, width: 824, height: 824)
    let tile = RoundedRectangle(cornerRadius: fullBleed ? 0 : 186, style: .continuous).path(in: tileRect).cgPath

    // Tile with a soft drop shadow (shadow offsets ignore the CTM, so scale and flip by hand).
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -10 * scale), blur: 24 * scale, color: rgb(0x000000, 0.3))
    ctx.addPath(tile); ctx.setFillColor(tileBottom); ctx.fillPath()
    ctx.restoreGState()

    ctx.saveGState()
    ctx.addPath(tile); ctx.clip()
    let gradient = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB)!,
                              colors: [tileTop, tileBottom] as CFArray, locations: [0, 1])!
    func fillTile() {
        ctx.drawLinearGradient(gradient, start: P(512, 100), end: P(512, 924), options: [])
    }
    fillTile()

    // Paper grain, drawn last so it speckles both the tile and the marks.
    func drawGrain() {
        guard pixels >= 256 else { return }
        var rng = SeededRandom(state: 7)
        for i in 0..<2600 {
            let r = 0.7 + rng.next() * 1.3
            let c = P(100 + rng.next() * 824, 100 + rng.next() * 824)
            ctx.setFillColor(i % 3 == 0 ? rgb(0x7A1408, 0.20) : rgb(0xFFE3D2, 0.10 + rng.next() * 0.2))
            ctx.fillEllipse(in: CGRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2))
        }
    }

    // 16 px: placed pixel by pixel ("#" paper, "+" tint), since scaled-down shapes only blur.
    if pixels <= 24 {
        let rows = ["       ###", "      #####", "", "       +++", "##### + +", "#   #",
                    "#  ## #####", "# ### # # #", "##### # # #", "##### #####"]
        for (y, row) in rows.enumerated() {
            for (x, cell) in row.enumerated() where cell != " " {
                ctx.setFillColor(cell == "#" ? paper : tint)
                ctx.fill(CGRect(x: (x + 2) * 64, y: (y + 3) * 64, width: 64, height: 64))
            }
        }
        ctx.restoreGState()
        return ctx.makeImage()!
    }

    // Repaints the tile around a shape, so each layer is cleanly separated from the one behind.
    func clearAround(_ shape: CGPath, below limit: CGFloat? = nil) {
        ctx.saveGState()
        ctx.addPath(shape.union(shape.copy(strokingWithWidth: mark.gap * 2, lineCap: .round, lineJoin: .round, miterLimit: 4)))
        if let limit { ctx.addRect(CGRect(x: 0, y: limit, width: 1024, height: 1024 - limit)) }
        ctx.clip()
        fillTile()
        ctx.restoreGState()
    }
    func fill(_ path: CGPath, _ color: CGColor) {
        ctx.setFillColor(color); ctx.addPath(path); ctx.fillPath()
    }
    func drawPrint(_ placement: Placement, _ color: CGColor) {
        let outer = place(printOuter, placement)
        clearAround(outer)
        ctx.setFillColor(color)
        ctx.addPath(outer)
        ctx.addPath(place(printSky, placement))
        ctx.addPath(place(printSun, placement))
        ctx.fillPath(using: .evenOdd)
    }
    drawPrint(mark.binned, tint)
    // Everything below the can's mouth is inside it, so hide the print there.
    let bin = polygon(mark.bin)
    clearAround(bin, below: inCan(P(0, 560)).y)
    fill(bin, paper)
    let lid = place(lidBar, mark.lid).union(place(lidHandle, mark.lid))
    clearAround(lid)
    fill(lid, paper)
    for (i, rib) in mark.ribs.enumerated() {
        ctx.saveGState()
        ctx.addPath(marker(rib, width: mark.ribWidth, wobble: 0.14, seed: UInt64(31 + i)))
        ctx.clip()
        fillTile()
        ctx.restoreGState()
    }
    drawPrint(mark.kept, paper)
    drawGrain()
    ctx.restoreGState()
    return ctx.makeImage()!
}

func writePNG(_ image: CGImage, to url: URL) throws {
    try NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:])!.write(to: url)
}

// MARK: Output

let fm = FileManager.default
let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
let work = fm.temporaryDirectory.appendingPathComponent("reclaim-icon-\(UUID().uuidString)")
let iconset = work.appendingPathComponent("AppIcon.iconset")
try fm.createDirectory(at: iconset, withIntermediateDirectories: true)
defer { try? fm.removeItem(at: work) }

for size in [16, 32, 128, 256, 512] {
    try writePNG(render(pixels: size), to: iconset.appendingPathComponent("icon_\(size)x\(size).png"))
    try writePNG(render(pixels: size * 2), to: iconset.appendingPathComponent("icon_\(size)x\(size)@2x.png"))
}
let assets = root.appendingPathComponent("iOS/Assets.xcassets")
try writePNG(render(pixels: 1024, fullBleed: true), to: assets.appendingPathComponent("AppIcon.appiconset/icon.png"))
try writePNG(render(pixels: 512, fullBleed: true), to: assets.appendingPathComponent("AppMark.imageset/mark.png"))
if CommandLine.arguments.count > 1 {
    let out = URL(fileURLWithPath: CommandLine.arguments[1])
    try fm.createDirectory(at: out, withIntermediateDirectories: true)
    for size in [1024, 256, 128, 64, 32, 16] {
        try writePNG(render(pixels: size), to: out.appendingPathComponent("icon-\(size).png"))
    }
}

let iconutil = Process()
iconutil.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
iconutil.arguments = ["-c", "icns", iconset.path, "-o", root.appendingPathComponent("Resources/AppIcon.icns").path]
try iconutil.run()
iconutil.waitUntilExit()
guard iconutil.terminationStatus == 0 else { fatalError("iconutil failed") }
print("Wrote Resources/AppIcon.icns")
