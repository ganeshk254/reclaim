// Usage: swift mux.swift video.mp4 audio.wav out.mp4
import AVFoundation
let a = CommandLine.arguments
let comp = AVMutableComposition()
let v = AVURLAsset(url: URL(fileURLWithPath: a[1])), au = AVURLAsset(url: URL(fileURLWithPath: a[2]))
let sem = DispatchSemaphore(value: 0)
Task {
    let vt = try await v.loadTracks(withMediaType: .video)[0], at = try await au.loadTracks(withMediaType: .audio)[0]
    let dur = try await v.load(.duration)
    try comp.addMutableTrack(withMediaType: .video, preferredTrackID: kCMPersistentTrackID_Invalid)!.insertTimeRange(CMTimeRange(start: .zero, duration: dur), of: vt, at: .zero)
    try comp.addMutableTrack(withMediaType: .audio, preferredTrackID: kCMPersistentTrackID_Invalid)!.insertTimeRange(CMTimeRange(start: .zero, duration: dur), of: at, at: .zero)
    try? FileManager.default.removeItem(atPath: a[3])
    let ex = AVAssetExportSession(asset: comp, presetName: AVAssetExportPresetHighestQuality)!
    try await ex.export(to: URL(fileURLWithPath: a[3]), as: .mp4)
    print("wrote \(a[3])"); sem.signal()
}
sem.wait()
