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
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        // A preview in Settings always shows the background it was asked for.
        chosen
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
                    // A video shown at part strength sits on black, not on the gradient.
                    if Backgrounds.opacity[video.lastPathComponent] != nil { Color.black }
                    VideoBackground(url: video, paused: paused)
                        .modifier(TurnedToFit(size: geo.size, wideVideo: Backgrounds.wide.contains(video.lastPathComponent)))
                        .opacity(Backgrounds.opacity[video.lastPathComponent] ?? 1)
                    if Backgrounds.shaded.contains(video.lastPathComponent) {
                        LinearGradient(colors: [.black, .black.opacity(0)], startPoint: .top, endPoint: .bottom)
                    }
                case .blend(let video):
                    VideoBackground(url: video, mixed: true, paused: paused)
                        .modifier(TurnedToFit(size: geo.size, wideVideo: Backgrounds.wide.contains(video.lastPathComponent)))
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

/// A video filling a frame of the other shape (an upright video in a wide Mac window, a
/// wide video on an upright phone) would show only a thin band of itself, so there it is
/// turned on its side and fills the frame with nearly all of it. An upright video on a
/// phone, and a wide one in a wide window, are left as they are.
private struct TurnedToFit: ViewModifier {
    let size: CGSize
    /// The video was shot wide rather than upright.
    var wideVideo = false

    func body(content: Content) -> some View {
        if (size.width > size.height) != wideVideo {
            content
                .frame(width: size.height, height: size.width)
                .rotationEffect(.degrees(90))
                .frame(width: size.width, height: size.height)
        } else {
            content
        }
    }
}
