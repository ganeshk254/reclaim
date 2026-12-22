import SwiftUI

#if os(macOS)
import AppKit
typealias PlatformImage = NSImage
typealias PlatformColor = NSColor
#else
import UIKit
typealias PlatformImage = UIImage
typealias PlatformColor = UIColor
#endif

extension PlatformImage {
    var asCGImage: CGImage? {
        #if os(macOS)
        cgImage(forProposedRect: nil, context: nil, hints: nil)
        #else
        cgImage
        #endif
    }
}

extension Image {
    init(platformImage: PlatformImage) {
        #if os(macOS)
        self.init(nsImage: platformImage)
        #else
        self.init(uiImage: platformImage)
        #endif
    }
}

/// The app's own icon, for use inside the interface.
struct AppMark: View {
    let size: CGFloat

    var body: some View {
        #if os(macOS)
        // Read from the bundle: applicationIconImage can be a stale copy from the system's icon cache.
        Image(nsImage: Bundle.main.image(forResource: "AppIcon") ?? NSApp.applicationIconImage)
            .resizable()
            .frame(width: size, height: size)
        #else
        Image("AppMark")
            .resizable()
            .frame(width: size, height: size)
            .clipShape(RoundedRectangle(cornerRadius: size * 0.225, style: .continuous))
            .shadow(color: .black.opacity(0.18), radius: 8, y: 4)
        #endif
    }
}

enum DeviceText {
    #if os(macOS)
    static let thisDevice = "this Mac"
    static let system = "macOS"
    static let settingsName = "System Settings"
    static let accessHelp = "Turn on Reclaim under Privacy & Security, Photos in System Settings, then come back here."
    static let settingsURL = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Photos")!
    #else
    static let thisDevice = "this iPhone"
    static let system = "iOS"
    static let settingsName = "Settings"
    static let accessHelp = "Open Settings, tap Photos, and choose Full Access. Then come back here."
    static let settingsURL = URL(string: UIApplication.openSettingsURLString)!
    #endif
}
