import PhotosUI
import SwiftUI

/// A stored photo, decoded off the main thread and cached. It takes whatever frame it is
/// given: filling it (cropping the photo) or fitting inside it.
struct PhotoImage: View {
    let photo: DayPhoto
    var thumbnail = false
    var fills = true
    /// Rounds the photo itself when it is fitted, since it may not reach its frame's corners.
    var fittedRadius: CGFloat = 0

    @State private var loaded: UIImage?

    var body: some View {
        let image = loaded ?? PhotoCache.cached(photo.id, thumbnail: thumbnail)
        Color.clear
            .overlay {
                if let image {
                    Image(uiImage: image)
                        .resizable()
                        .aspectRatio(contentMode: fills ? .fill : .fit)
                        .clipShape(RoundedRectangle(cornerRadius: fills ? 0 : fittedRadius, style: .continuous))
                } else if fills {
                    Rectangle().fill(OL.Colors.hairline)
                }
            }
            .clipped()
            .task(id: photo.id) {
                loaded = await PhotoCache.image(for: photo, thumbnail: thumbnail)
            }
    }
}

/// "Add Photos" in the pill's voice. It opens the system picker, which asks for no
/// permission and hands back only what was picked.
struct AddPhotosPill: View {
    let onPick: ([PhotosPickerItem]) -> Void

    @State private var picked: [PhotosPickerItem] = []

    var body: some View {
        PhotosPicker(selection: $picked, selectionBehavior: .ordered, matching: .images) {
            // Beside Prompt Me on the narrowest phones there is only room for the short label.
            ViewThatFits(in: .horizontal) {
                PillLabel(title: "Add Photos", icon: "icon-image", style: .ghost)
                PillLabel(title: "Photos", icon: "icon-image", style: .ghost)
            }
        }
        .buttonStyle(PressScaleStyle())
        .onChange(of: picked) { _, items in
            guard !items.isEmpty else { return }
            onPick(items)
            picked = []
        }
    }
}

/// A day's photos as one row that runs off the edges of its sheet. A tap opens the photo.
struct PhotoStrip: View {
    let photos: [DayPhoto]
    /// How far the row runs past its container on each side: the sheet's own padding.
    var bleed: CGFloat = OL.Metrics.sheetPadding
    let onOpen: (DayPhoto) -> Void

    static let tile = CGSize(width: 150, height: 200)

    var body: some View {
        ScrollView(.horizontal) {
            LazyHStack(spacing: 8) {
                ForEach(photos) { photo in
                    Button {
                        onOpen(photo)
                    } label: {
                        PhotoImage(photo: photo)
                            .frame(width: Self.tile.width, height: Self.tile.height)
                            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Photo")
                }
            }
            .padding(.horizontal, bleed)
        }
        .scrollIndicators(.hidden)
        .frame(height: Self.tile.height)
        .padding(.horizontal, -bleed)
    }
}

private struct CardPhotoHeightKey: EnvironmentKey {
    static let defaultValue = FeaturedPhoto.height
}

extension EnvironmentValues {
    /// How tall the photos across the top of a card are. Home lowers it when the card
    /// would otherwise not fit above the nav.
    var cardPhotoHeight: CGFloat {
        get { self[CardPhotoHeightKey.self] }
        set { self[CardPhotoHeightKey.self] = newValue }
    }
}

/// The day's first photo across the top of its card, with how many photos the day has.
struct FeaturedPhoto: View {
    let photo: DayPhoto
    let count: Int
    let onOpen: () -> Void

    static let height: CGFloat = 168
    /// The card's corner radius less the 8pt the photo sits in from its edge.
    static let radius: CGFloat = OL.Metrics.surfaceRadius - inset
    static let inset: CGFloat = 8

    @Environment(\.cardPhotoHeight) private var height

    var body: some View {
        Button(action: onOpen) {
            PhotoImage(photo: photo)
                .frame(maxWidth: .infinity)
                .frame(height: height)
                .clipShape(RoundedRectangle(cornerRadius: Self.radius, style: .continuous))
                .overlay(alignment: .bottomTrailing) {
                    PhotoCount(count: count)
                        .padding(8)
                }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(count == 1 ? "1 photo" : "\(count) photos")
    }
}

/// How many photos a day has: the small capsule on a card's gallery, black on Classic.
struct PhotoCount: View {
    let count: Int

    @Environment(\.look) private var look

    var body: some View {
        HStack(spacing: 4) {
            Image("icon-image")
                .resizable()
                .frame(width: 16, height: 16)
            Text("\(count)")
                .font(OL.text(14))
        }
        .foregroundStyle(.white)
        .padding(.leading, 8)
        .padding(.trailing, 10)
        .frame(height: 28)
        .plated(look.badge, in: Capsule())
    }
}

/// The ways a day's photos can sit across the top of its card on Home.
enum GalleryLayout: String, CaseIterable {
    /// One photo across the card, with the count.
    case featured
    /// One large photo beside two small ones, the last carrying how many more there are.
    case mosaic
    /// Three prints fanned over each other.
    case stack
    /// Every photo in a row that scrolls sideways.
    case strip

    /// The layouts a day with this many photos can fill.
    static func eligible(for count: Int) -> [GalleryLayout] {
        switch count {
        case ...1: [.featured]
        case 2: [.featured, .stack, .strip]
        default: allCases
        }
    }

    /// One eligible layout, picked at random for each day. Swift seeds its hashing afresh
    /// on every launch, so the pick changes between launches and holds while the app is
    /// open: a card never changes while it is on screen, and different days look different.
    /// `-galleryLayout mosaic` (or stack, strip, featured) is a screenshot hook that forces one.
    static func pick(for day: UUID, count: Int) -> GalleryLayout {
        let options = eligible(for: count)
        if let forced = Preferences.launchValue(after: "-galleryLayout").flatMap(GalleryLayout.init(rawValue:)), options.contains(forced) {
            return forced
        }
        return options[Int(UInt(bitPattern: day.hashValue) % UInt(options.count))]
    }
}

/// A day's photos across the top of its card, in one of the gallery layouts. Every layout
/// fills the same space, so the rest of the card never moves. A tap on a photo opens it.
struct CardGallery: View {
    let photos: [DayPhoto]
    let layout: GalleryLayout
    let onOpen: (DayPhoto) -> Void

    @Environment(\.cardPhotoHeight) private var height
    private static let outer = FeaturedPhoto.radius
    /// Corners that face another photo, and the gap between photos.
    private static let inner: CGFloat = 8
    private static let gap: CGFloat = 6

    var body: some View {
        if let first = photos.first {
            switch layout {
            case .featured:
                FeaturedPhoto(photo: first, count: photos.count) { onOpen(first) }
            case .mosaic where photos.count >= 3:
                mosaic
            case .stack where photos.count >= 2:
                stack
            case .strip:
                strip
            default:
                FeaturedPhoto(photo: first, count: photos.count) { onOpen(first) }
            }
        }
    }

    private func tile(_ photo: DayPhoto, topLeading: CGFloat, bottomLeading: CGFloat, bottomTrailing: CGFloat, topTrailing: CGFloat) -> some View {
        let shape = UnevenRoundedRectangle(
            topLeadingRadius: topLeading, bottomLeadingRadius: bottomLeading,
            bottomTrailingRadius: bottomTrailing, topTrailingRadius: topTrailing, style: .continuous
        )
        return Button {
            onOpen(photo)
        } label: {
            PhotoImage(photo: photo)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .clipShape(shape)
                .contentShape(shape)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Photo")
    }

    private var mosaic: some View {
        HStack(spacing: Self.gap) {
            tile(photos[0], topLeading: Self.outer, bottomLeading: Self.outer, bottomTrailing: Self.inner, topTrailing: Self.inner)
            VStack(spacing: Self.gap) {
                tile(photos[1], topLeading: Self.inner, bottomLeading: Self.inner, bottomTrailing: Self.inner, topTrailing: Self.outer)
                tile(photos[2], topLeading: Self.inner, bottomLeading: Self.inner, bottomTrailing: Self.outer, topTrailing: Self.inner)
                    .overlay {
                        if photos.count > 3 {
                            UnevenRoundedRectangle(
                                topLeadingRadius: Self.inner, bottomLeadingRadius: Self.inner,
                                bottomTrailingRadius: Self.outer, topTrailingRadius: Self.inner, style: .continuous
                            )
                            .fill(Color.black.opacity(0.5))
                            .overlay {
                                Text("+\(photos.count - 3)")
                                    .font(OL.display(20))
                                    .foregroundStyle(.white)
                            }
                            .allowsHitTesting(false)
                        }
                    }
            }
            .frame(width: 104)
        }
        .frame(height: height)
    }

    /// Where each print sits: the first photo in front, the next two fanned behind it.
    private static let fan: [(turn: Double, x: CGFloat, y: CGFloat)] = [(-1, 0, 0), (7, 64, 4), (-8, -64, 6)]

    private var stack: some View {
        let shown = Array(photos.prefix(3).enumerated())
        // The prints are drawn for the full height, and shrink with it.
        let scale = height / FeaturedPhoto.height
        return ZStack {
            ForEach(shown.reversed(), id: \.element.id) { index, photo in
                PhotoImage(photo: photo)
                    .frame(width: 112 * scale, height: 148 * scale)
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    // A white edge, as on a print, so each reads apart from the one under it.
                    .overlay { RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(Color.white, lineWidth: 3) }
                    .rotationEffect(.degrees(Self.fan[index].turn))
                    .offset(x: Self.fan[index].x * scale, y: Self.fan[index].y * scale)
            }
        }
        .frame(maxWidth: .infinity)
        .frame(height: height)
        .overlay(alignment: .bottomTrailing) {
            PhotoCount(count: photos.count)
                .padding(8)
        }
        .contentShape(Rectangle())
        .onTapGesture { onOpen(photos[0]) }
        .accessibilityElement()
        .accessibilityLabel("\(photos.count) photos")
        .accessibilityAddTraits(.isButton)
    }

    private var strip: some View {
        ScrollView(.horizontal) {
            LazyHStack(spacing: Self.gap) {
                ForEach(photos) { photo in
                    Button {
                        onOpen(photo)
                    } label: {
                        PhotoImage(photo: photo)
                            .frame(width: 126, height: height)
                            .clipShape(RoundedRectangle(cornerRadius: Self.inner, style: .continuous))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Photo")
                }
            }
        }
        .scrollIndicators(.hidden)
        .frame(height: height)
        .clipShape(RoundedRectangle(cornerRadius: Self.outer, style: .continuous))
    }
}
