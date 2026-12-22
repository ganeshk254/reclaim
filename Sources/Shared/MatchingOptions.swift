import SwiftUI

/// One preset for a matching setting, with a real-life example of what it catches.
struct MatchingOption: Identifiable {
    let level: Int
    let value: Double
    let title: String
    let example: String
    var id: Int { level }
}

enum MatchingSetting: Int, CaseIterable, Identifiable {
    case similarity, time, distance
    var id: Int { rawValue }

    var recommendedLevel: Int { self == .time ? 0 : 1 }

    var question: String {
        switch self {
        case .similarity: "How alike should photos look?"
        case .time: "How close together were they taken?"
        case .distance: "How near each other were they taken?"
        }
    }

    var detail: String {
        switch self {
        case .similarity: "Reclaim compares what’s in each picture and groups the ones that match."
        case .time: "Only photos taken within this time of each other are compared."
        case .distance: "Photos taken farther apart than this are never grouped. Photos without a location skip this check."
        }
    }

    var options: [MatchingOption] {
        switch self {
        case .similarity: [
            .init(level: 0, value: 0.15, title: "Near identical",
                  example: "The same shot twice, with barely a difference."),
            .init(level: 1, value: 0.30, title: "Very similar",
                  example: "Same scene, but someone waved or moved."),
            .init(level: 2, value: 0.45, title: "Loosely alike",
                  example: "Same place, framed differently or with someone new."),
        ]
        case .time: [
            .init(level: 0, value: 20, title: "Within 20 seconds",
                  example: "Tapping the shutter a few times in a row."),
            .init(level: 1, value: 120, title: "Within 2 minutes",
                  example: "Retaking a group photo until everyone looks good."),
            .init(level: 2, value: 600, title: "Within 10 minutes",
                  example: "Coming back to the same view as the sun sets."),
        ]
        case .distance: [
            .init(level: 0, value: 25, title: "Same spot",
                  example: "Around one table at a restaurant."),
            .init(level: 1, value: 75, title: "Same place",
                  example: "Around a house and its garden."),
            .init(level: 2, value: 300, title: "Same area",
                  example: "Along a beach or across a park."),
        ]
        }
    }

    var recommended: MatchingOption { options[recommendedLevel] }

    /// The preset nearest to a slider value, compared by ratio since the scales span orders of magnitude.
    func nearestOption(to value: Double) -> MatchingOption {
        options.min { abs(log($0.value / value)) < abs(log($1.value / value)) }!
    }
}

/// Illustration for one level of a setting.
struct MatchingExample: View {
    let setting: MatchingSetting
    let level: Int

    var body: some View {
        switch setting {
        case .similarity:
            HStack(spacing: 8) {
                SamplePrint(variation: 0)
                SamplePrint(variation: level + 1)
            }
        case .time:
            HStack(spacing: 8) {
                stamped("2:14:05", variation: 0)
                stamped(["2:14:20", "2:15:50", "2:23:40"][level], variation: 2)
            }
        case .distance:
            SampleMap(level: level)
        }
    }

    private func stamped(_ time: String, variation: Int) -> some View {
        SamplePrint(variation: variation)
            .overlay(alignment: .bottom) {
                Text(time)
                    .font(.caption.weight(.semibold))
                    .monospacedDigit()
                    .foregroundStyle(.white)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(.black.opacity(0.65), in: Capsule())
                    .padding(.bottom, 9)
            }
    }
}

/// A drawn snapshot of someone in front of hills. Variation 0 is the original; 1 is nearly
/// the same, 2 has them waving a step to the side, 3 is reframed with a second person.
private struct SamplePrint: View {
    let variation: Int

    var body: some View {
        Canvas { context, size in
            let w = size.width, h = size.height
            let reframed = variation == 3
            context.fill(Path(CGRect(origin: .zero, size: size)), with: .linearGradient(
                Gradient(colors: [Color(red: 0.62, green: 0.82, blue: 0.93), Color(red: 0.95, green: 0.91, blue: 0.80)]),
                startPoint: .zero, endPoint: CGPoint(x: 0, y: h)))
            circle(context, x: reframed ? 0.2 : 0.8, y: 0.2, r: 0.08, size, Color(red: 0.99, green: 0.80, blue: 0.36))

            func hills(_ points: [(Double, Double)], _ color: Color) {
                var path = Path()
                path.move(to: CGPoint(x: 0, y: h))
                for (x, y) in points { path.addLine(to: CGPoint(x: x * w, y: y * h)) }
                path.addLine(to: CGPoint(x: w, y: h))
                path.closeSubpath()
                context.fill(path, with: .color(color))
            }
            hills(reframed ? [(0, 0.42), (0.3, 0.6), (0.72, 0.26), (1, 0.5)] : [(0, 0.6), (0.3, 0.32), (0.58, 0.58), (0.78, 0.44), (1, 0.6)],
                  Color(red: 0.42, green: 0.60, blue: 0.56))
            hills(reframed ? [(0, 0.76), (1, 0.68)] : [(0, 0.70), (0.5, 0.75), (1, 0.70)],
                  Color(red: 0.33, green: 0.49, blue: 0.34))

            let x = [0.42, 0.44, 0.58, 0.36][variation]
            person(context, x: x, waving: variation == 2, shirt: Color(red: 0.93, green: 0.58, blue: 0.25), size)
            if reframed {
                person(context, x: 0.68, waving: false, shirt: Color(red: 0.30, green: 0.40, blue: 0.68), size)
            }
        }
        .aspectRatio(0.88, contentMode: .fit)
        .clipShape(RoundedRectangle(cornerRadius: 3, style: .continuous))
        .padding(5)
        .background(.white, in: RoundedRectangle(cornerRadius: 6, style: .continuous))
        .shadow(color: .black.opacity(0.2), radius: 2, y: 1)
    }

    private func circle(_ context: GraphicsContext, x: Double, y: Double, r: Double, _ size: CGSize, _ color: Color) {
        let radius = r * size.width
        context.fill(Path(ellipseIn: CGRect(x: x * size.width - radius, y: y * size.height - radius,
                                            width: radius * 2, height: radius * 2)), with: .color(color))
    }

    private func person(_ context: GraphicsContext, x: Double, waving: Bool, shirt: Color, _ size: CGSize) {
        let w = size.width, h = size.height
        let skin = Color(red: 0.55, green: 0.36, blue: 0.26)
        let body = CGRect(x: (x - 0.13) * w, y: 0.63 * h, width: 0.26 * w, height: 0.6 * h)
        if waving {
            var arm = Path()
            arm.move(to: CGPoint(x: (x + 0.09) * w, y: 0.71 * h))
            arm.addLine(to: CGPoint(x: (x + 0.25) * w, y: 0.42 * h))
            context.stroke(arm, with: .color(shirt), style: StrokeStyle(lineWidth: 0.08 * w, lineCap: .round))
            circle(context, x: x + 0.265, y: 0.38, r: 0.045, size, skin)
        }
        context.fill(Path(roundedRect: body, cornerRadius: 0.1 * w), with: .color(shirt))
        circle(context, x: x, y: 0.52, r: 0.1, size, skin)
    }
}

/// Two pins on a little map, moving apart as the level goes up.
private struct SampleMap: View {
    let level: Int

    var body: some View {
        let spread = [0.13, 0.24, 0.36][level]
        let meters = Int(MatchingSetting.distance.options[level].value)
        GeometryReader { geo in
            let w = geo.size.width, h = geo.size.height
            let a = CGPoint(x: (0.5 - spread) * w, y: 0.42 * h)
            let b = CGPoint(x: (0.5 + spread) * w, y: 0.42 * h)
            ZStack {
                Color(red: 0.91, green: 0.92, blue: 0.86)
                Ellipse().fill(Color(red: 0.76, green: 0.86, blue: 0.70))
                    .frame(width: w * 0.55, height: h * 0.6).position(x: w * 0.15, y: h * 0.2)
                Ellipse().fill(Color(red: 0.70, green: 0.84, blue: 0.91))
                    .frame(width: w * 0.5, height: h * 0.55).position(x: w * 0.95, y: h * 0.98)
                Path { p in
                    p.move(to: CGPoint(x: 0, y: 0.9 * h))
                    p.addLine(to: CGPoint(x: w, y: 0.3 * h))
                    p.move(to: CGPoint(x: 0.6 * w, y: 0))
                    p.addLine(to: CGPoint(x: 0.42 * w, y: h))
                }
                .stroke(.white, lineWidth: 7)
                Path { p in p.move(to: a); p.addLine(to: b) }
                    .stroke(.black.opacity(0.7), style: StrokeStyle(lineWidth: 2, dash: [4, 3]))
                pin(at: a)
                pin(at: b)
                Text("\(meters) m")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(.black.opacity(0.65), in: Capsule())
                    .position(x: w / 2, y: 0.82 * h)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
    }

    private func pin(at point: CGPoint) -> some View {
        Image(systemName: "mappin.circle.fill")
            .font(.system(size: 22))
            .symbolRenderingMode(.palette)
            .foregroundStyle(.white, Theme.accentFill)
            .position(point)
    }
}
