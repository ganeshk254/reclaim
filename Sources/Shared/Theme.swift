import SwiftUI

/// Reclaim's palette. Red is the single accent: it marks the primary action and anything
/// about to be removed. Photos being kept stay neutral, so red always means the same thing.
enum Theme {
    static let accent = dynamic(light: 0xCF3A29, dark: 0xF0604E)
    /// Fill behind white text; dark enough for contrast in both appearances.
    static let accentFill = dynamic(light: 0xCF3A29, dark: 0xCB3E2E)
    static let canvas = dynamic(light: 0xFCF9F5, dark: 0x1E1B1A)
    static let surface = dynamic(light: 0xFFFFFF, dark: 0x2A2625)
    static let hairline = Color.primary.opacity(0.09)
    static let paper = Color(rgb(0xFBF5EE))

    private static func dynamic(light: UInt32, dark: UInt32) -> Color {
        #if os(macOS)
        Color(NSColor(name: nil) { appearance in
            appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? rgb(dark) : rgb(light)
        })
        #else
        Color(UIColor { $0.userInterfaceStyle == .dark ? rgb(dark) : rgb(light) })
        #endif
    }

    private static func rgb(_ hex: UInt32) -> PlatformColor {
        PlatformColor(
            red: CGFloat((hex >> 16) & 0xFF) / 255,
            green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255,
            alpha: 1
        )
    }
}

extension View {
    // The system focus ring is a square box in the system color around custom-styled buttons,
    // so it's swapped for one that follows the button's shape.
    func primaryButton(large: Bool = false) -> some View {
        buttonStyle(PrimaryButtonStyle(large: large)).focusEffectDisabled()
    }

    func secondaryButton() -> some View {
        buttonStyle(SecondaryButtonStyle()).focusEffectDisabled()
    }

    /// A button that draws its own background, such as a card, row or photo.
    func bareButton(cornerRadius: CGFloat) -> some View {
        buttonStyle(BareButtonStyle(cornerRadius: cornerRadius)).focusEffectDisabled()
    }
}

#if os(macOS)
/// Tracks whether the user is getting around with Tab. macOS focuses the first control of every
/// new window and popover, so without this a ring would appear before anyone touched the keyboard.
@MainActor
final class KeyboardNavigation: ObservableObject {
    static let shared = KeyboardNavigation()
    @Published private(set) var isActive = false

    private init() {
        NSEvent.addLocalMonitorForEvents(matching: [.keyDown, .leftMouseDown]) { [weak self] event in
            let tabKey: UInt16 = 48
            if event.type == .leftMouseDown {
                self?.isActive = false
            } else if event.keyCode == tabKey {
                self?.isActive = true
            }
            return event
        }
    }
}

#endif

/// Rounded ring shown when a button is reached with the keyboard.
private struct FocusRing: View {
    let cornerRadius: CGFloat
    #if os(macOS)
    @Environment(\.isFocused) private var isFocused
    @ObservedObject private var keyboard = KeyboardNavigation.shared
    private var isVisible: Bool { isFocused && keyboard.isActive }
    #else
    private let isVisible = false
    #endif

    var body: some View {
        RoundedRectangle(cornerRadius: cornerRadius + 3, style: .continuous)
            .strokeBorder(Theme.accent.opacity(isVisible ? 0.8 : 0), lineWidth: 2)
            .padding(-4)
    }
}

/// Filled red button used for the one main action on a screen.
struct PrimaryButtonStyle: ButtonStyle {
    var large = false
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(large ? .title3.weight(.semibold) : .body.weight(.semibold))
            .foregroundStyle(isEnabled ? AnyShapeStyle(.white) : AnyShapeStyle(.secondary))
            .padding(.horizontal, large ? 24 : 16)
            .padding(.vertical, large ? 11 : 7)
            .background(
                isEnabled ? AnyShapeStyle(Theme.accentFill) : AnyShapeStyle(Color.primary.opacity(0.08)),
                in: RoundedRectangle(cornerRadius: large ? 11 : 8, style: .continuous)
            )
            .brightness(configuration.isPressed ? -0.08 : 0)
            .overlay(FocusRing(cornerRadius: large ? 11 : 8))
            .contentShape(Rectangle())
    }
}

private struct BareButtonStyle: ButtonStyle {
    let cornerRadius: CGFloat

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .opacity(configuration.isPressed ? 0.85 : 1)
            .overlay(FocusRing(cornerRadius: cornerRadius))
    }
}

struct SecondaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.body.weight(.medium))
            .padding(.horizontal, 14)
            .padding(.vertical, 7)
            .background(
                Color.primary.opacity(configuration.isPressed ? 0.14 : 0.07),
                in: RoundedRectangle(cornerRadius: 8, style: .continuous)
            )
            .overlay(FocusRing(cornerRadius: 8))
            .contentShape(Rectangle())
    }
}
