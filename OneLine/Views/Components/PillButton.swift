import SwiftUI

/// Black capsule with a 24px lucide icon and a 16px label. Figma "pill-prompt / Default".
struct PillButton: View {
    let title: String
    let icon: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            PillLabel(title: title, icon: icon)
        }
        .buttonStyle(PressScaleStyle())
    }
}

/// The pill itself, for anything that is a pill but not a plain button (the photo picker).
/// Solid is the primary action (Prompt Me). Ghost is the quieter one beside it (Add Photos):
/// on Classic no fill, a 1pt light gray outline, black icon and label. Light is the toast:
/// white with black icon and label. Solid and ghost take their fills from the surface.
struct PillLabel: View {
    enum Style { case solid, ghost, light }

    let title: String
    let icon: String
    var style: Style = .solid

    @Environment(\.look) private var look
    @Environment(\.surface) private var surface

    var body: some View {
        HStack(spacing: 8) {
            Image(icon)
                .resizable()
                .frame(width: OL.Metrics.iconSize, height: OL.Metrics.iconSize)
            Text(title)
                .font(OL.text(16))
                .lineLimit(1)
        }
        .foregroundStyle(label)
        .padding(.leading, 10)
        .padding(.trailing, 18)
        .padding(.vertical, 8)
        .background { Plated(plate: plate, shape: Capsule()) }
        .contentShape(Capsule())
    }

    private var plate: Plate {
        switch style {
        case .solid: surface.solid
        case .ghost: surface.ghost
        case .light: look.toast
        }
    }

    private var label: Color {
        switch style {
        case .solid: surface.onSolid
        case .ghost: surface.ink
        case .light: .black
        }
    }
}

/// 48px circle with a 24px icon. Filled accent (Save) or outlined accent (re-roll prompt).
struct CircleIconButton: View {
    enum Style { case filled, outlined }

    let icon: String
    let style: Style
    let action: () -> Void

    @Environment(\.surface) private var surface

    var body: some View {
        Button(action: action) {
            Image(icon)
                .resizable()
                .frame(width: OL.Metrics.iconSize, height: OL.Metrics.iconSize)
                .foregroundStyle(style == .filled ? AnyShapeStyle(surface.filled == nil ? surface.onAccent : surface.onFilled) : surface.accent.fill)
                .frame(width: OL.Metrics.circleButton, height: OL.Metrics.circleButton)
                .background {
                    if style == .filled {
                        Circle().fill(surface.filled.map { AnyShapeStyle($0) } ?? surface.accent.fill)
                    } else {
                        Circle().strokeBorder(surface.accent.fill, lineWidth: 1.4)
                    }
                }
        }
        // No press animation: Save fires the sheet's own transition and must move with it.
        .buttonStyle(.plain)
    }
}

struct PressScaleStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.96 : 1)
            .opacity(configuration.isPressed ? 0.85 : 1)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}
