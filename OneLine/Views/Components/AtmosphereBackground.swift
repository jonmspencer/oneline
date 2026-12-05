import SwiftUI
import CoreImage
import CoreImage.CIFilterBuiltins
import UIKit

/// The ground behind every surface: a warped six-colour gradient drawn in code, blurred,
/// with a grain overlay, after Jon's generated reference (navy, pink, blue, periwinkle,
/// deep, lavender). It never moves; the sheet slides over it.
///
/// Performance: the colour field is rendered once to a quarter-resolution bitmap, blurred
/// there with Core Image, and displayed scaled up. Nothing is re-blurred per frame.
struct AtmosphereBackground: View {
    var editing: Bool = false
    /// A moving background holds on its current frame (All Entries, where words sit on it).
    var paused = false
    /// Shows this background whatever is chosen: the previews in Settings.
    var showing: String?

    /// Blur in points at screen scale. Applied to the quarter-size bitmap, so divided by 4.
    static let blurRadius: CGFloat = 70
    private static let renderScale: CGFloat = 0.25

    @State private var field: UIImage?
    /// The chosen background (see `Backgrounds`). A video plays over the drawn gradient,
    /// which shows until its first frame arrives and whenever Reduce Motion is on.
    @AppStorage(Backgrounds.key) private var choice = ""
    /// The theme in use. Classic and Glass sit over the chosen background; the others
    /// bring a ground of their own.
    @AppStorage(Theme.key) private var theme = ""
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        // A preview in Settings always shows the background it was asked for.
        switch showing == nil ? Theme(stored: theme).ground : .chosen {
        case .chosen:
            chosen
        case .flat(let color):
            color
                .ignoresSafeArea()
                .allowsHitTesting(false)
        case .sky:
            Sky()
                .ignoresSafeArea()
                .allowsHitTesting(false)
        }
    }

    /// The background picked in Settings: the drawn gradient, with a video over it or mixed into it.
    private var chosen: some View {
        GeometryReader { geo in
            ZStack {
                if let field {
                    Image(uiImage: field)
                        .resizable()
                        .interpolation(.high)
                } else {
                    ColorField(size: geo.size)
                }
                Grain()
                    .opacity(0.09)
                    .blendMode(.overlay)
                switch reduceMotion ? .still : Backgrounds.look(for: showing ?? choice) {
                case .still:
                    EmptyView()
                case .video(let video):
                    VideoBackground(url: video, paused: paused)
                    if Backgrounds.shaded.contains(video.lastPathComponent) {
                        LinearGradient(colors: [.black, .black.opacity(0)], startPoint: .top, endPoint: .bottom)
                    }
                case .blend(let video):
                    VideoBackground(url: video, mixed: true, paused: paused)
                }
            }
            .frame(width: geo.size.width, height: geo.size.height)
            .clipped()
            .task(id: geo.size) {
                field = await Self.renderField(size: geo.size)
            }
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
    }

    @MainActor
    private static func renderField(size: CGSize) async -> UIImage? {
        guard size.width > 0, size.height > 0 else { return nil }
        let renderer = ImageRenderer(content: ColorField(size: size).frame(width: size.width, height: size.height))
        renderer.scale = renderScale
        guard let cg = renderer.cgImage else { return nil }

        let context = CIContext()
        let input = CIImage(cgImage: cg)
        let blur = CIFilter.gaussianBlur()
        blur.inputImage = input.clampedToExtent()      // no dark fringe at the edges
        blur.radius = Float(blurRadius * renderScale)
        guard let output = blur.outputImage?.cropped(to: input.extent),
              let result = context.createCGImage(output, from: input.extent) else { return nil }
        return UIImage(cgImage: result)
    }
}

/// The unblurred colour field: base gradient plus soft pools of colour.
private struct ColorField: View {
    let size: CGSize

    var body: some View {
        let w = size.width
        let h = size.height
        ZStack {
            LinearGradient(
                colors: [OL.Palette.navy, OL.Palette.periwinkle, OL.Palette.lavender],
                startPoint: .topLeading, endPoint: .bottomTrailing
            )
            blob(OL.Palette.pink, radius: w * 0.55, x: w * 0.45, y: h * 0.02)
            blob(OL.Palette.blue, radius: w * 0.7, x: w * 1.05, y: h * 0.08)
            blob(OL.Palette.periwinkle, radius: w * 0.6, x: -w * 0.05, y: h * 0.62)
            blob(OL.Palette.lavender, radius: w * 0.75, x: w * 1.05, y: h * 0.72)
            blob(OL.Palette.deep, radius: w * 0.5, x: w * 0.5, y: h * 0.5)
            blob(OL.Palette.deep, radius: w * 0.5, x: w * 0.32, y: h * 0.9)
            blob(OL.Palette.navy, radius: w * 0.5, x: w * 0.05, y: -h * 0.02)
        }
        .frame(width: w, height: h)
        .clipped()
    }

    private func blob(_ color: Color, radius: CGFloat, x: CGFloat, y: CGFloat) -> some View {
        Circle()
            .fill(RadialGradient(
                colors: [color, color.opacity(0.85), color.opacity(0)],
                center: .center, startRadius: 0, endRadius: radius
            ))
            .frame(width: radius * 2, height: radius * 2)
            .position(x: x, y: y)
    }
}

/// Time of Day's ground: a sky in four moods that follows the hour, under the same grain
/// as the gradient. `-skyHour 7` is a screenshot hook.
struct Sky: View {
    enum Phase {
        case dawn, noon, dusk, night

        init(hour: Int) {
            switch hour {
            case 5..<10: self = .dawn
            case 10..<16: self = .noon
            case 16..<20: self = .dusk
            default: self = .night
            }
        }
    }

    var body: some View {
        TimelineView(.everyMinute) { context in
            let hour = Preferences.launchValue(after: "-skyHour").flatMap(Int.init) ?? Calendar.current.component(.hour, from: context.date)
            let phase = Phase(hour: hour)
            ZStack {
                // One mood fades into the next when the hour turns.
                SkyField(phase: phase)
                    .id(phase)
                    .transition(.opacity)
                Grain()
                    .opacity(0.09)
                    .blendMode(.overlay)
            }
            .animation(.easeInOut(duration: 2), value: phase)
        }
    }
}

/// One mood of the sky: a top-to-bottom wash with one or two soft glows over it.
private struct SkyField: View {
    let phase: Sky.Phase

    /// A glow: an ellipse of colour fading to nothing. Its centre and radii are fractions
    /// of the screen, and `reach` is how far along its radius the colour lasts.
    private struct Glow {
        let color: Color
        let x: CGFloat, y: CGFloat
        let width: CGFloat, height: CGFloat
        var reach: CGFloat = 0.6
    }

    private var wash: [Gradient.Stop] {
        switch phase {
        case .dawn: [.init(color: Color(hex: 0x7E97CF), location: 0), .init(color: Color(hex: 0x44579E), location: 1)]
        case .noon: [.init(color: Color(hex: 0x2F6FC4), location: 0), .init(color: Color(hex: 0x2757A8), location: 0.6), .init(color: Color(hex: 0x4A6FC4), location: 1)]
        case .dusk: [.init(color: Color(hex: 0x6A2F7A), location: 0), .init(color: Color(hex: 0x251B55), location: 1)]
        case .night: [.init(color: Color(hex: 0x0B1230), location: 0), .init(color: Color(hex: 0x05070F), location: 1)]
        }
    }

    /// Back to front.
    private var glows: [Glow] {
        switch phase {
        case .dawn: [
            Glow(color: Color(hex: 0xE79AB8), x: 1, y: 0.3, width: 1.1, height: 0.7, reach: 0.62),
            Glow(color: Color(hex: 0xF7C9A9), x: 0.2, y: 0, width: 1.2, height: 0.7),
        ]
        case .noon: [
            Glow(color: Color(hex: 0x7FB2E8), x: 0.8, y: 0, width: 1.2, height: 0.7),
        ]
        case .dusk: [
            Glow(color: Color(hex: 0xC4476A), x: 0, y: 0.35, width: 1.1, height: 0.7, reach: 0.62),
            Glow(color: Color(hex: 0xF3A45C), x: 0.85, y: 0.08, width: 1.2, height: 0.6),
        ]
        case .night: [
            Glow(color: Color(hex: 0x3A1F5E), x: 0, y: 0.6, width: 1, height: 0.6, reach: 0.62),
            Glow(color: Color(hex: 0x2B3F8C), x: 0.8, y: 0, width: 1.2, height: 0.6),
        ]
        }
    }

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height
            ZStack {
                LinearGradient(stops: wash, startPoint: .top, endPoint: .bottom)
                ForEach(Array(glows.enumerated()), id: \.offset) { _, glow in
                    EllipticalGradient(
                        stops: [.init(color: glow.color, location: 0), .init(color: glow.color.opacity(0), location: glow.reach)],
                        center: .center, startRadiusFraction: 0, endRadiusFraction: 0.5
                    )
                    .frame(width: w * glow.width * 2, height: h * glow.height * 2)
                    .position(x: w * glow.x, y: h * glow.y)
                }
            }
            .frame(width: w, height: h)
            .clipped()
        }
    }
}

/// Tiled monochrome noise, generated once with Core Image.
private struct Grain: View {
    static let tile: UIImage = {
        let context = CIContext()
        let random = CIFilter.randomGenerator()
        let mono = CIFilter.colorControls()
        mono.inputImage = random.outputImage
        mono.saturation = 0
        mono.contrast = 1.4
        let rect = CGRect(x: 0, y: 0, width: 256, height: 256)
        guard let output = mono.outputImage?.cropped(to: rect),
              let cg = context.createCGImage(output, from: rect) else { return UIImage() }
        return UIImage(cgImage: cg)
    }()

    var body: some View {
        Image(uiImage: Self.tile)
            .resizable(resizingMode: .tile)
    }
}
