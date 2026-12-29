// Usage: swift extract_frames.swift <video> <outDir> <fps>
import AVFoundation
import AppKit

let args = CommandLine.arguments
let asset = AVURLAsset(url: URL(fileURLWithPath: args[1]))
let out = URL(fileURLWithPath: args[2])
let fps = Double(args[3])!
let generator = AVAssetImageGenerator(asset: asset)
generator.requestedTimeToleranceBefore = .zero
generator.requestedTimeToleranceAfter = .zero
generator.appliesPreferredTrackTransform = true
let seconds = CMTimeGetSeconds(asset.duration)
var index = 0
var t = 0.0
while t < seconds {
    if let image = try? generator.copyCGImage(at: CMTime(seconds: t, preferredTimescale: 600), actualTime: nil) {
        let rep = NSBitmapImageRep(cgImage: image)
        let png = rep.representation(using: .png, properties: [:])!
        try! png.write(to: out.appendingPathComponent(String(format: "f%04d.png", index)))
    }
    index += 1
    t += 1 / fps
}
