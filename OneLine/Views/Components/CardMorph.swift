import SwiftUI

/// Opens the editor by growing the entry card into it, and closes it by shrinking back.
///
/// The white surface is one continuous object: it starts as the card on Main (same frame,
/// same corners) and eases to the full sheet. The editor is laid out once, at its final
/// size, and is never resized or moved, so nothing re-wraps, and its scroll area keeps a
/// steady layout. Only its contents travel: everything rides the surface's top edge and
/// the bottom row rides the bottom edge (see `sheetRide`). The open sheet keeps the card's
/// side margins, so the surface only grows up and down. The contents fade in as the surface
/// grows and fade out before it lands back on the card.
///
/// Once the sheet has settled every offset is zero and the editor is exactly as it was.
struct CardMorph: ViewModifier, Animatable {
    /// 0 is the card on Main; 1 is the open sheet.
    var progress: CGFloat
    /// True once the open sheet has come to rest.
    var settled: Bool
    /// The card and the open sheet, both in the editor's own coordinate space.
    let card: CGRect
    let sheet: CGRect

    var animatableData: CGFloat {
        get { progress }
        set { progress = newValue }
    }

    /// The spring may run a little past either end. The surface stops exactly at the card
    /// and at the sheet.
    private var travelled: CGFloat { settled ? 1 : min(max(progress, 0), 1) }

    private func mix(_ a: CGFloat, _ b: CGFloat) -> CGFloat { a + (b - a) * travelled }

    func body(content: Content) -> some View {
        // The surface right now.
        let surface = CGRect(
            x: mix(card.minX, sheet.minX),
            y: mix(card.minY, sheet.minY),
            width: mix(card.width, sheet.width),
            height: mix(card.height, sheet.height)
        )
        // The card is rounded all round; the sheet only at the top.
        let radius = OL.Metrics.surfaceRadius
        let foot = mix(radius, 0)

        content
            .environment(\.sheetRide, SheetRide(drop: surface.minY - sheet.minY, shrink: sheet.height - surface.height))
            // White over the contents while the surface is still close to card-sized.
            .overlay {
                Rectangle()
                    .fill(OL.Colors.ground)
                    .opacity(1 - Self.ramp(travelled, from: 0.2, to: 0.6))
                    .allowsHitTesting(false)
            }
            .clipShape(FixedPath(path: Path(
                roundedRect: surface,
                cornerRadii: RectangleCornerRadii(topLeading: radius, bottomLeading: foot, bottomTrailing: foot, topTrailing: radius),
                style: .continuous
            )))
            // The surface fades in over the real card at the very start, and out over it at
            // the very end, so nothing pops. Flattened first, so it fades as one sheet and
            // the contents never show through their own white cover.
            .compositingGroup()
            .opacity(Self.ramp(travelled, from: 0, to: 0.12))
    }

    /// 0 below `from`, 1 above `to`, smooth in between.
    private static func ramp(_ value: CGFloat, from: CGFloat, to: CGFloat) -> CGFloat {
        let t = min(max((value - from) / (to - from), 0), 1)
        return t * t * (3 - 2 * t)
    }
}

/// A path used as a clip in the view's own coordinates, whatever the view's bounds.
private struct FixedPath: Shape {
    let path: Path
    func path(in rect: CGRect) -> Path { path }
}

/// How far the editor's contents are displaced while the sheet is still growing: the
/// surface's top edge sits `drop` below the sheet's, and it is `shrink` shorter.
struct SheetRide: Equatable {
    var drop: CGFloat = 0
    var shrink: CGFloat = 0
}

private struct SheetRideKey: EnvironmentKey {
    static let defaultValue = SheetRide()
}

extension EnvironmentValues {
    /// Zero whenever the sheet is at rest.
    var sheetRide: SheetRide {
        get { self[SheetRideKey.self] }
        set { self[SheetRideKey.self] = newValue }
    }
}

/// Moves a part of the editor with the growing surface. Only this modifier is re-run each
/// frame, and it only changes an offset, so the editor's own layout is left alone.
private struct SheetRiding: ViewModifier {
    enum Edge { case top, foot }
    let edge: Edge

    @Environment(\.sheetRide) private var ride

    func body(content: Content) -> some View {
        content.offset(y: edge == .top ? ride.drop : -ride.shrink)
    }
}

extension View {
    /// The editor's contents as a whole: they ride the surface's top edge.
    func ridesSheetTop() -> some View { modifier(SheetRiding(edge: .top)) }
    /// The editor's bottom row, inside those contents: it rides the surface's bottom edge.
    func ridesSheetFoot() -> some View { modifier(SheetRiding(edge: .foot)) }
}
