import SwiftUI

/// Chat-bubble the summoned prompt sits in. Fill accent @10%, radius 16 everywhere but top-left.
struct PromptBubble: View {
    let text: String

    var body: some View {
        Text(text)
            .font(OL.display(20))
            .lineSpacing(3)
            .foregroundStyle(OL.Gradients.accentText)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            // Never shorter than the refresh and X buttons beside it.
            .frame(maxWidth: .infinity, minHeight: OL.Metrics.circleButton, alignment: .leading)
            .background(
                OL.Gradients.accentWash,
                in: UnevenRoundedRectangle(
                    topLeadingRadius: 0,
                    bottomLeadingRadius: 16,
                    bottomTrailingRadius: 16,
                    topTrailingRadius: 16
                )
            )
    }
}
