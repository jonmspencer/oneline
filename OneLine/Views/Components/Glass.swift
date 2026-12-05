import SwiftUI
import UIKit

/// A see-through fill with whatever is behind it blurred: Figma's background blur, CSS's
/// backdrop filter. Every translucent surface that sits on the background uses it (the
/// streak pill, the date circles, the dimming behind a confirmation), so a busy background
/// never shows through them as detail.
struct Glass<S: Shape>: View {
    let tint: Color
    /// The blur's radius, as Figma gives it.
    let blur: CGFloat
    let shape: S

    var body: some View {
        ZStack {
            BackdropBlur(radius: blur)
                .clipShape(shape)
            shape.fill(tint)
        }
    }
}

/// The blur alone, with none of the tint, saturation or grain a system material adds.
struct BackdropBlur: UIViewRepresentable {
    let radius: CGFloat

    func makeUIView(context: Context) -> BackdropBlurView { BackdropBlurView(radius: radius) }
    func updateUIView(_ view: BackdropBlurView, context: Context) { view.radius = radius }
}

/// A system blur view cut down to its blur. The system view is a backdrop layer carrying
/// several filters, under overlays that tint it. This keeps only the Gaussian blur, at the
/// radius asked for. If a future system builds the view differently, it is left as the
/// plain material it starts as, which is still a blur.
final class BackdropBlurView: UIVisualEffectView {
    var radius: CGFloat {
        didSet { if radius != oldValue { strip() } }
    }

    init(radius: CGFloat) {
        self.radius = radius
        super.init(effect: UIBlurEffect(style: .regular))
        isUserInteractionEnabled = false
        strip()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        strip()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        strip()
    }

    override func traitCollectionDidChange(_ previous: UITraitCollection?) {
        super.traitCollectionDidChange(previous)
        strip()
    }

    private func strip() {
        guard let backdrop = subviews.first, let filters = backdrop.layer.filters else { return }
        let blurs = filters.compactMap { $0 as? NSObject }.filter { ($0.value(forKey: "name") as? String) == "gaussianBlur" }
        guard !blurs.isEmpty else { return }
        for blur in blurs {
            blur.setValue(radius, forKey: "inputRadius")
            // Treat the edge as continuing outward, so a wide blur does not fade at the rim.
            blur.setValue(true, forKey: "inputNormalizeEdges")
        }
        backdrop.layer.filters = blurs
        for overlay in subviews.dropFirst() { overlay.alpha = 0 }
    }
}
