import SwiftUI

/// Black capsule with a 24px lucide icon and a 16px label. Figma "pill-prompt / Default".
struct PillButton: View {
    let title: String
    let icon: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Image(icon)
                    .resizable()
                    .frame(width: OL.Metrics.iconSize, height: OL.Metrics.iconSize)
                Text(title)
                    .font(OL.text(16))
            }
            .foregroundStyle(.white)
            .padding(.leading, 10)
            .padding(.trailing, 18)
            .padding(.vertical, 8)
            .background(OL.Colors.ink, in: Capsule())
        }
        .buttonStyle(PressScaleStyle())
    }
}

/// 48px circle with a 24px icon. Filled accent (Save) or outlined accent (re-roll prompt).
struct CircleIconButton: View {
    enum Style { case filled, outlined }

    let icon: String
    let style: Style
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(icon)
                .resizable()
                .frame(width: OL.Metrics.iconSize, height: OL.Metrics.iconSize)
                .foregroundStyle(style == .filled ? AnyShapeStyle(.white) : AnyShapeStyle(OL.Gradients.accent))
                .frame(width: OL.Metrics.circleButton, height: OL.Metrics.circleButton)
                .background {
                    if style == .filled {
                        Circle().fill(OL.Gradients.accent)
                    } else {
                        Circle().strokeBorder(OL.Gradients.accent, lineWidth: 1.4)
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
