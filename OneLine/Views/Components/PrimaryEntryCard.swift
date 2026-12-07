import PhotosUI
import SwiftUI

/// The big white card on Main — today, always. Shows today's first line once there is one.
struct PrimaryEntryCard: View {
    var todayText: String?
    /// Shown when there is no line yet. Past days get a dated invitation.
    var placeholder: String = "Just write one line..."
    let onTap: () -> Void
    let onPrompt: () -> Void
    /// Given, a card that already has an entry leads with Add More in place of Prompt Me:
    /// it opens the entry ready to write on. Prompt Me is then inside the entry.
    var onAdd: (() -> Void)?
    /// The day's photos. With any, the first sits across the top of the card.
    var photos: [DayPhoto] = []
    var onPhotos: (([PhotosPickerItem]) -> Void)?
    var onOpenPhoto: (DayPhoto) -> Void = { _ in }

    @Environment(\.look) private var look
    /// On a wide window the words keep a readable measure inside the wider card.
    @Environment(\.wide) private var wide

    var body: some View {
        TimelineView(.everyMinute) { context in
            let inset = photos.isEmpty ? 0 : FeaturedPhoto.inset
            VStack(alignment: .leading, spacing: 0) {
                if let featured = photos.first {
                    CardGallery(
                        photos: photos,
                        layout: GalleryLayout.pick(for: featured.day?.id ?? featured.id, count: photos.count),
                        onOpen: onOpenPhoto
                    )
                    .padding(.bottom, 20)
                }
                VStack(alignment: .leading, spacing: 0) {
                    Text(todayText?.isEmpty == false ? Mentions.marked(todayText!, links: true) : AttributedString(placeholder))
                        .font(OL.display(20))
                        .foregroundStyle(OL.Colors.ink)
                        .tint(OL.Colors.ink)
                        .lineSpacing(6)
                        .lineLimit(photos.isEmpty ? 4 : 3)
                        .frame(maxWidth: wide != nil ? 640 : .infinity, alignment: .leading)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    Spacer(minLength: 24)
                    if let onAdd, todayText?.isEmpty == false {
                        PromptBottomRow(date: context.date, primary: "Add More", primaryIcon: "icon-plus", onPrompt: onAdd, onPhotos: onPhotos)
                    } else {
                        PromptBottomRow(date: context.date, onPrompt: onPrompt, onPhotos: onPhotos)
                    }
                }
                .padding(.horizontal, OL.Metrics.cardPadding - inset)
            }
            .padding(.horizontal, inset)
            .padding(.top, photos.isEmpty ? OL.Metrics.cardPadding : inset)
            .padding(.bottom, 24)
            .frame(maxWidth: .infinity, minHeight: 283, maxHeight: .infinity, alignment: .top)
            .onSurface(look.card)
            .plated(look.card.plate, in: RoundedRectangle(cornerRadius: OL.Metrics.surfaceRadius, style: .continuous))
            .contentShape(RoundedRectangle(cornerRadius: OL.Metrics.surfaceRadius, style: .continuous))
            .onTapGesture(perform: onTap)
        }
    }
}
