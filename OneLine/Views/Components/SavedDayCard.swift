import PhotosUI
import SwiftUI

/// A past day on Main (Figma 42:2099): white card, the day's first line in the display
/// voice with a quiet "Read more" tail, then a hairline with the date and the word count.
struct SavedDayCard: View {
    let day: Day
    var onOpenPhoto: (DayPhoto) -> Void = { _ in }
    /// Given, the card carries the same two pills as today's: Add More and Add Photos.
    var onAdd: (() -> Void)?
    var onPhotos: (([PhotosPickerItem]) -> Void)?
    let onTap: () -> Void

    /// Roughly five lines of 20pt Nikkei Light at card width.
    private static let previewLimit = 170

    @Environment(\.look) private var look

    var body: some View {
        let photos = day.sortedPhotos
        let inset = photos.isEmpty ? 0 : FeaturedPhoto.inset
        VStack(alignment: .leading, spacing: 0) {
            if !photos.isEmpty {
                CardGallery(photos: photos, layout: GalleryLayout.pick(for: day.id, count: photos.count), onOpen: onOpenPhoto)
                    .padding(.bottom, 20)
            }
            VStack(alignment: .leading, spacing: 0) {
                if day.hasWriting {
                    preview
                        .tint(OL.Colors.ink)
                        .font(OL.display(20))
                        .lineSpacing(6)
                        .lineLimit(photos.isEmpty ? 5 : 3)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                // The usual 16pt gap, growing when the card is stretched so the footer stays at its foot.
                Spacer(minLength: 16)
                if onAdd != nil || onPhotos != nil {
                    HStack(spacing: 8) {
                        if let onAdd {
                            PillButton(title: "Add More", icon: "icon-plus", action: onAdd)
                        }
                        if let onPhotos {
                            AddPhotosPill(onPick: onPhotos)
                        }
                    }
                    .padding(.bottom, 16)
                }
                VStack(spacing: 0) {
                    Hairline()
                    HStack {
                        Text(OLDate.day.string(from: day.createdAt))
                        Spacer()
                        Text(Self.summary(day))
                    }
                    .font(OL.text(14))
                    .padding(.top, 16)
                }
            }
            .padding(.horizontal, OL.Metrics.cardPadding - inset)
        }
        .foregroundStyle(OL.Colors.ink)
        .padding(.horizontal, inset)
        .padding(.top, photos.isEmpty ? OL.Metrics.cardPadding : inset)
        .padding(.bottom, 24)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .onSurface(look.card)
        .plated(look.card.plate, in: RoundedRectangle(cornerRadius: OL.Metrics.surfaceRadius, style: .continuous))
        .contentShape(RoundedRectangle(cornerRadius: OL.Metrics.surfaceRadius, style: .continuous))
        .onTapGesture(perform: onTap)
    }

    /// The first line, cut at a word boundary when long, always followed by the quiet
    /// "Read more" that says the card opens (Figma 42:2099).
    private var preview: Text {
        let line = day.trimmedText.isEmpty ? (day.sortedBlocks.first?.trimmedText ?? "") : day.trimmedText
        // With the pills, the card is today's card for another day: the line alone.
        if onAdd != nil { return Text(Mentions.marked(line, links: true)) }
        let (shown, _) = Self.truncate(line, to: Self.previewLimit)
        return Text(Mentions.marked(shown, links: true)) + Text(" Read more").foregroundStyle(look.card.placeholder)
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

    /// "32 words · 3 photos": the words, then the photos when the day has any. A day of
    /// photos alone names only the photos.
    static func summary(_ day: Day) -> String {
        let words = wordCount(day)
        let photos = day.sortedPhotos.count
        var parts: [String] = []
        if words > 0 || photos == 0 { parts.append(wordLabel(words)) }
        if photos > 0 { parts.append(photos == 1 ? "1 photo" : "\(photos) photos") }
        return parts.joined(separator: " · ")
    }

    static func wordLabel(_ count: Int) -> String {
        let number = count.formatted(.number.grouping(.automatic))
        return count == 1 ? "1 word" : "\(number) words"
    }
}
