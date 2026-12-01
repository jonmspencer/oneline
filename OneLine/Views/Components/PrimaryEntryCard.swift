import SwiftUI

/// The big white card on Main — today, always. Shows today's first line once there is one.
struct PrimaryEntryCard: View {
    var todayText: String?
    /// Shown when there is no line yet. Past days get a dated invitation.
    var placeholder: String = "Just write one line..."
    let onTap: () -> Void
    let onPrompt: () -> Void

    var body: some View {
        TimelineView(.everyMinute) { context in
            VStack(alignment: .leading, spacing: 0) {
                Text(todayText?.isEmpty == false ? todayText! : placeholder)
                    .font(OL.display(20))
                    .foregroundStyle(OL.Colors.ink)
                    .lineSpacing(6)
                    .lineLimit(4)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Spacer(minLength: 24)
                PromptBottomRow(date: context.date, onPrompt: onPrompt)
            }
            .padding(.horizontal, OL.Metrics.cardPadding)
            .padding(.top, OL.Metrics.cardPadding)
            .padding(.bottom, 24)
            .frame(maxWidth: .infinity, minHeight: 283, maxHeight: .infinity, alignment: .top)
            .background(OL.Colors.ground, in: RoundedRectangle(cornerRadius: OL.Metrics.surfaceRadius, style: .continuous))
            .contentShape(RoundedRectangle(cornerRadius: OL.Metrics.surfaceRadius, style: .continuous))
            .onTapGesture(perform: onTap)
        }
    }
}
