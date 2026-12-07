import SwiftUI

extension OL.Colors {
    /// Words that delete, and nothing else.
    static let destructive = OL.Tone(role: .destructive)
    /// The fill of a button that deletes: the same red in every theme, under a white label.
    static let danger = Color(hex: 0xD70015)
    /// The dashed outline of an empty photo.
    static let quiet = OL.Tone(role: .dash)
}

/// The white sheet over the atmosphere that every setup and profile screen sits in: the
/// same chrome as the editor (top corners 32, 16 side padding, 40 at the foot), with a
/// centred 14pt title and room for one 48pt button at each side: back at the left on a
/// page that rose over another, the tick at the right.
struct SheetScaffold<Leading: View, Trailing: View, Content: View>: View {
    let title: String
    @ViewBuilder var leading: () -> Leading
    @ViewBuilder var trailing: () -> Trailing
    @ViewBuilder var content: () -> Content

    @Environment(\.look) private var look

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Color.clear
                    .frame(width: OL.Metrics.circleButton, height: OL.Metrics.circleButton)
                    .overlay { leading() }
                Spacer()
                Text(title)
                    .font(OL.text(14))
                    .foregroundStyle(OL.Colors.ink)
                Spacer()
                // Always 48 wide, even with nothing in it, so the title stays centred.
                Color.clear
                    .frame(width: OL.Metrics.circleButton, height: OL.Metrics.circleButton)
                    .overlay { trailing() }
            }
            .padding(.bottom, 16)
            .overlay(alignment: .bottom) { Hairline() }

            content()
        }
        .padding(.horizontal, OL.Metrics.sheetPadding)
        .padding(.top, OL.Metrics.sheetPadding)
        .padding(.bottom, 40)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .onSurface(look.sheet)
        .background { SheetPlate() }
        .ignoresSafeArea(.container, edges: .bottom)
    }
}

/// The sheet itself, in the theme's fill: top corners 32, running off the foot of the screen.
struct SheetPlate: View {
    @Environment(\.look) private var look

    var body: some View {
        Plated(
            plate: look.sheet.plate,
            shape: UnevenRoundedRectangle(topLeadingRadius: OL.Metrics.surfaceRadius, topTrailingRadius: OL.Metrics.surfaceRadius, style: .continuous)
        )
        // An edge or a rim would otherwise draw a line along the foot of the screen.
        .padding(.bottom, -2)
        .ignoresSafeArea(edges: .bottom)
    }
}

extension SheetScaffold where Leading == EmptyView {
    /// A sheet with nothing at its top left.
    init(title: String, @ViewBuilder trailing: @escaping () -> Trailing, @ViewBuilder content: @escaping () -> Content) {
        self.init(title: title, leading: { EmptyView() }, trailing: trailing, content: content)
    }
}

/// The one back button, on every page that opened over another: a 48pt circle of the
/// surface's ink at 10% with a 20% ring (the look of a date with an entry), and the
/// chevron in the ink. White on the dark backgrounds and on glass, black on a white sheet.
struct BackButton: View {
    /// Given, the circle is that fill in place of the ink at 10%: on a page that sits on the
    /// background, the glass of a date with an entry, so nothing behind it shows through sharp.
    var plate: Plate?
    let action: () -> Void

    @Environment(\.surface) private var surface
    @Environment(\.placeBackHidden) private var hidden

    var body: some View {
        // A place on a wide window is left from the sidebar, so its back button is not drawn.
        if !hidden { button }
    }

    private var button: some View {
        Button(action: action) {
            Image("icon-chevron-left")
                .resizable()
                .frame(width: OL.Metrics.iconSize, height: OL.Metrics.iconSize)
                .foregroundStyle(surface.ink)
                .frame(width: OL.Metrics.circleButton, height: OL.Metrics.circleButton)
                .background {
                    if let plate {
                        Plated(plate: plate, shape: Circle())
                    } else {
                        Circle().fill(surface.ink.opacity(0.10))
                        Circle().strokeBorder(surface.ink.opacity(0.2), lineWidth: 1.4)
                    }
                }
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Back")
    }
}

/// Full-width 48pt capsule with a 16pt label: Continue, Skip, Cancel, Delete Data. It is
/// the surface's solid pill (black with a white label on Classic) unless given a fill of
/// its own, which always carries a white label.
struct CapsuleButton: View {
    let title: String
    var fill: Color?
    let action: () -> Void

    @Environment(\.surface) private var surface

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(OL.text(16))
                .foregroundStyle(fill == nil ? surface.onSolid : .white)
                .frame(maxWidth: .infinity)
                .frame(height: 48)
                .plated(fill.map { Plate(tint: $0) } ?? surface.solid, in: Capsule())
        }
        .buttonStyle(PressScaleStyle())
    }
}

/// The same capsule, for an action that cannot be taken back: it fires only after being
/// held for `duration`, filling from the left while held. Letting go early cancels.
struct HoldCapsuleButton: View {
    let title: String
    var fill: Color?
    var duration: Double = 1.5
    let action: () -> Void

    @Environment(\.surface) private var surface
    @State private var progress: CGFloat = 0
    @State private var fired = false

    var body: some View {
        Text(title)
            .font(OL.text(16))
            .foregroundStyle(fill == nil ? surface.onSolid : .white)
            .frame(maxWidth: .infinity)
            .frame(height: 48)
            .background {
                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        fill ?? surface.solid.tint
                        Color.black.opacity(0.3)
                            .frame(width: geo.size.width * progress)
                    }
                }
            }
            .clipShape(Capsule())
            .contentShape(Capsule())
            .onLongPressGesture(minimumDuration: duration, maximumDistance: 60) {
                fired = true
                action()
            } onPressingChanged: { pressing in
                guard !fired else { return }
                withAnimation(pressing ? .linear(duration: duration) : .easeOut(duration: 0.2)) {
                    progress = pressing ? 1 : 0
                }
            }
            .sensoryFeedback(.success, trigger: fired)
            .accessibilityElement()
            .accessibilityLabel(title)
            .accessibilityAddTraits(.isButton)
            .accessibilityAction(named: Text(title), action)
    }
}

/// The small text link: 14pt, underlined, with a 44pt touch height. Download, Delete Data.
struct LinkLabel: View {
    let title: String
    var color = OL.Colors.ink

    var body: some View {
        Text(title)
            .font(OL.text(14))
            .underline()
            .foregroundStyle(color)
            .frame(height: 44)
            .contentShape(Rectangle())
    }
}

/// The app's switch: 51 by 31, black when on. Locked shows it on with a padlock in the knob.
struct OLSwitch: View {
    var isOn: Bool
    var locked = false

    @Environment(\.surface) private var surface

    var body: some View {
        Capsule()
            .fill(isOn ? surface.switchOn : surface.switchOff)
            .frame(width: 51, height: 31)
            .overlay(alignment: isOn ? .trailing : .leading) {
                Circle()
                    .fill(surface.knob)
                    .frame(width: 27, height: 27)
                    .overlay {
                        if locked {
                            Image("icon-lock")
                                .resizable()
                                .frame(width: 14, height: 14)
                                .foregroundStyle(surface.onKnob)
                        }
                    }
                    .padding(2)
            }
            .animation(.easeOut(duration: 0.15), value: isOn)
    }
}

/// One row of "Your Data": a 20pt label, an optional 14pt line under it, and the switch.
/// The whole row is the touch target. `compact` is the tighter spacing used in Profile.
struct ToggleRow: View {
    let title: String
    var detail: String?
    var compact = false
    var locked = false
    @Binding var isOn: Bool

    var body: some View {
        Button {
            if !locked { isOn.toggle() }
        } label: {
            HStack(spacing: 16) {
                VStack(alignment: .leading, spacing: compact ? 2 : 6) {
                    Text(title)
                        .font(OL.display(20))
                    if let detail {
                        Text(detail)
                            .font(OL.text(14))
                    }
                }
                .foregroundStyle(OL.Colors.ink)
                .frame(maxWidth: .infinity, alignment: .leading)

                OLSwitch(isOn: isOn, locked: locked)
            }
            .padding(.vertical, compact ? 12 : 20)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .sensoryFeedback(OL.Haptics.level2, trigger: isOn)
        .overlay(alignment: .bottom) { Hairline() }
        .accessibilityElement(children: .combine)
        .accessibilityValue(locked ? "Always on" : (isOn ? "On" : "Off"))
    }
}
