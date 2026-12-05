import SwiftUI

extension OL {
    /// The app's haptics, lightest first. Level 1 is a page changing; level 2 is a switch flipping.
    enum Haptics {
        static let level1 = SensoryFeedback.selection
        static let level2 = SensoryFeedback.impact(weight: .light)
    }

    /// How the app moves between pages. A bottom drawer (Profile, Settings, a photo, the
    /// first-launch sheets) rises from the foot of the screen and leaves the same way. The
    /// entry card scales up into the editor and back down. Every change carries the level 1 tick.
    enum Motion {
        /// The one curve every page change uses: a soft start and a longer, softer landing.
        static func ease(_ seconds: Double) -> Animation {
            .timingCurve(0.4, 0, 0.2, 1, duration: seconds)
        }

        static let drawerIn = ease(0.5)
        static let drawerOut = ease(0.42)
        /// How long to wait for a drawer to finish leaving before removing it.
        static let drawerOutSeconds = 0.44

        static let cardInSeconds = 0.42
        static let cardOutSeconds = 0.34

        static let pageFeel = Haptics.level1
    }
}

/// The editor between the entry card and its own place: at 0 it is scaled down to the
/// card's width and sits on the card's top edge, at 1 it is itself. It fades in over the
/// first quarter of the way, so the card and the editor are never both half-visible for long.
///
/// The move is drawing only. Layout, and the safe area (which follows where a view is),
/// never see it, so nothing inside the sheet re-lays out while it travels.
struct CardZoom: ViewModifier, Animatable {
    /// 0 is on the card; 1 is in place.
    var progress: CGFloat
    /// Scale at 0, about the top centre.
    let scale: CGFloat
    /// Where the top centre sits at 0, from its own place.
    let offset: CGSize

    var animatableData: CGFloat {
        get { progress }
        set { progress = newValue }
    }

    func body(content: Content) -> some View {
        let travelled = min(max(progress, 0), 1)
        content
            .modifier(Zoom(travelled: travelled, scale: scale, offset: offset).ignoredByLayout())
            .opacity(min(travelled / 0.25, 1))
    }

    private struct Zoom: GeometryEffect {
        var travelled: CGFloat
        let scale: CGFloat
        let offset: CGSize

        func effectValue(size: CGSize) -> ProjectionTransform {
            let left = 1 - travelled
            let s = 1 + (scale - 1) * left
            // Scale about the top centre, then carry the top centre toward the card.
            let transform = CGAffineTransform(translationX: size.width / 2 + offset.width * left, y: offset.height * left)
                .scaledBy(x: s, y: s)
                .translatedBy(x: -size.width / 2, y: 0)
            return ProjectionTransform(transform)
        }
    }
}

/// A bottom drawer's rise: at 0 it is below the foot of the screen, at 1 in place. Drawing
/// only, for the same reason as `CardZoom`.
struct DrawerRise: ViewModifier, Animatable {
    var shown: CGFloat

    var animatableData: CGFloat {
        get { shown }
        set { shown = newValue }
    }

    func body(content: Content) -> some View {
        content.modifier(Rise(shown: shown).ignoredByLayout())
    }

    private struct Rise: GeometryEffect {
        var shown: CGFloat

        func effectValue(size: CGSize) -> ProjectionTransform {
            // A little more than the drawer's own height, so a spring that runs past 0 stays off screen.
            ProjectionTransform(CGAffineTransform(translationX: 0, y: (1 - shown) * (size.height + 120)))
        }
    }
}

extension View {
    /// Slides a bottom drawer up from the foot of the screen when `shown`, and back down.
    func drawerRise(_ shown: Bool) -> some View { modifier(DrawerRise(shown: shown ? 1 : 0)) }
}
