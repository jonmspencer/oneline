import SwiftUI

/// A past day on Main (Figma 42:2099): white card, the day's first line in the display
/// voice with a quiet "Read more" tail, then a hairline with the date and the word count.
struct SavedDayCard: View {
    let day: Day
    let onTap: () -> Void

    /// Roughly five lines of 20pt Nikkei Light at card width.
    private static let previewLimit = 170

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            preview
                .font(OL.display(20))
                .lineSpacing(6)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
            // The usual 16pt gap, growing when the card is stretched so the footer stays at its foot.
            Spacer(minLength: 16)
            VStack(spacing: 0) {
                Hairline()
                HStack {
                    Text(OLDate.day.string(from: day.createdAt))
                    Spacer()
                    Text(Self.wordLabel(Self.wordCount(day)))
                }
                .font(OL.text(14))
                .padding(.top, 16)
            }
        }
        .foregroundStyle(OL.Colors.ink)
        .padding(.horizontal, OL.Metrics.cardPadding)
        .padding(.top, OL.Metrics.cardPadding)
        .padding(.bottom, 24)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .background(OL.Colors.ground, in: RoundedRectangle(cornerRadius: OL.Metrics.surfaceRadius, style: .continuous))
        .contentShape(RoundedRectangle(cornerRadius: OL.Metrics.surfaceRadius, style: .continuous))
        .onTapGesture(perform: onTap)
    }

    /// The first line, cut at a word boundary when long, always followed by the quiet
    /// "Read more" that says the card opens (Figma 42:2099).
    private var preview: Text {
        let line = day.trimmedText.isEmpty ? (day.sortedBlocks.first?.trimmedText ?? "") : day.trimmedText
        let (shown, _) = Self.truncate(line, to: Self.previewLimit)
        return Text(shown) + Text(" Read more").foregroundStyle(OL.Colors.placeholder)
    }

    private static func truncate(_ s: String, to limit: Int) -> (String, Bool) {
        guard s.count > limit else { return (s, false) }
        let head = s.prefix(limit)
        if let space = head.lastIndex(of: " ") {
            return (String(head[..<space]), true)
        }
        return (String(head), true)
    }

    static func wordCount(_ day: Day) -> Int {
        let all = ([day.text] + day.sortedBlocks.map(\.text)).joined(separator: " ")
        return all.split { $0.isWhitespace || $0.isNewline }.count
    }

    static func wordLabel(_ count: Int) -> String {
        let number = count.formatted(.number.grouping(.automatic))
        return count == 1 ? "1 word" : "\(number) words"
    }
}
