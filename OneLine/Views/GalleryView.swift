import ImageIO
import SwiftUI

/// A photo's shape (width over height), read from its small copy and kept, so a layout
/// can be worked out before any photo is decoded.
enum PhotoShape {
    private static var known: [UUID: CGFloat] = [:]

    @MainActor
    static func ratio(of photo: DayPhoto) -> CGFloat {
        if let hit = known[photo.id] { return hit }
        var ratio: CGFloat = 0.75
        if let data = photo.thumbnail ?? photo.data,
           let source = CGImageSourceCreateWithData(data as CFData, nil),
           let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
           let width = properties[kCGImagePropertyPixelWidth] as? CGFloat,
           let height = properties[kCGImagePropertyPixelHeight] as? CGFloat, width > 0, height > 0 {
            // A photo stored on its side says so in its orientation.
            let turned = (properties[kCGImagePropertyOrientation] as? Int).map { $0 >= 5 } ?? false
            ratio = turned ? height / width : width / height
        }
        known[photo.id] = ratio
        return ratio
    }
}

/// A stored photo for the gallery's grids: the small copy at once, then one sized for a
/// grid, never the full-size bitmap.
struct GalleryImage: View {
    let photo: DayPhoto

    private static let images: NSCache<NSString, UIImage> = {
        let cache = NSCache<NSString, UIImage>()
        cache.countLimit = 150
        return cache
    }()
    @State private var loaded: UIImage?

    var body: some View {
        let image = loaded ?? Self.images.object(forKey: photo.id.uuidString as NSString) ?? PhotoCache.cached(photo.id, thumbnail: true)
        Color.clear
            .overlay {
                if let image {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFill()
                } else {
                    Rectangle().fill(OL.Colors.hairline)
                }
            }
            .clipped()
            .task(id: photo.id) {
                let key = photo.id.uuidString as NSString
                if let hit = Self.images.object(forKey: key) { loaded = hit; return }
                if loaded == nil { loaded = await PhotoCache.image(for: photo, thumbnail: true) }
                guard let data = photo.data else { return }
                let decoded = await Task.detached(priority: .userInitiated) {
                    DayPhotos.downsampled(data, longSide: 1100).map { UIImage(cgImage: $0) }
                }.value
                if let decoded {
                    Self.images.setObject(decoded, forKey: key)
                    loaded = decoded
                }
            }
    }
}

/// Every photo in the journal, newest day first, in one of five layouts. Each photo keeps
/// its own shape. A circle at the foot picks the layout; a tap on a photo opens it.
struct GalleryView: View {
    enum Layout: String, CaseIterable { case mosaic, columns, three, strips, prints }

    let days: [Day]
    let onBack: () -> Void
    /// Shows a day on Home, from the date under an open photo or over a strip.
    let onOpenDay: (Day) -> Void
    /// True while a photo is open or the view menu is, so whatever else floats can step aside.
    @Binding var busy: Bool

    @Environment(\.look) private var look
    @Environment(\.wide) private var wide
    @AppStorage("galleryView") private var stored = Layout.mosaic.rawValue
    /// `-galleryView prints` is a screenshot hook, as are `-galleryMenu` and `-galleryOpen`.
    @State private var forced = Preferences.launchValue(after: "-galleryView").flatMap(Layout.init(rawValue:))
    @State private var menuOpen = ProcessInfo.processInfo.arguments.contains("-galleryMenu")
    @State private var opened: UUID?
    /// `-galleryScroll 220` is a screenshot hook: the gallery opens scrolled that far.
    @State private var position = ScrollPosition(y: Preferences.launchValue(after: "-galleryScroll").flatMap(Double.init) ?? 0)
    @State private var openedUp = false

    private var layout: Binding<Layout> {
        Binding(get: { forced ?? Layout(rawValue: stored) ?? .mosaic }, set: { forced = $0; stored = $0.rawValue })
    }

    private static let layouts = [
        FloatingItem(id: Layout.mosaic, title: "Mosaic", icon: "icon-dashboard"),
        FloatingItem(id: Layout.columns, title: "Columns", icon: "icon-columns-2"),
        FloatingItem(id: Layout.three, title: "Three", icon: "icon-columns-3"),
        FloatingItem(id: Layout.strips, title: "Strips", icon: "icon-strip"),
        FloatingItem(id: Layout.prints, title: "Prints", icon: "icon-prints"),
    ]

    /// Days that have a photo, newest first, and every photo in that order. Worked out when
    /// the journal changes, not on every redraw.
    @State private var shotDays: [Day] = []
    @State private var photos: [DayPhoto] = []
    private var stamp: [Double] { days.map { $0.updatedAt.timeIntervalSinceReferenceDate } }

    private func gather() {
        shotDays = days.filter { !$0.sortedPhotos.isEmpty }.sorted { $0.date > $1.date }
        photos = shotDays.flatMap(\.sortedPhotos)
    }

    var body: some View {
        let all = photos
        ZStack {
            PlacePage(position: $position) {
                BackButton(plate: look.dateEntry, action: onBack)
                Spacer()
            } title: {
                PlaceTitle(text: "Gallery") {
                    Text(all.count == 1 ? "1 photo" : "\(StatsData.number(all.count)) photos")
                        .font(OL.text(14))
                }
            } content: { width in
                switch layout.wrappedValue {
                case .mosaic: mosaic(width: width)
                case .columns: columns([1, 1], of: all, width: width, radius: 12).padding(.top, 12)
                case .three: columns([96, 158, 92], of: all, width: width, radius: 10).padding(.top, 12)
                case .strips: strips(width: width)
                case .prints: prints(all, width: width).padding(.top, 12)
                }
            }

            FloatingMenu(items: Self.layouts, selection: layout, open: $menuOpen, edge: .trailing, label: "Gallery View")

            if let opened {
                PhotoLightbox(photos: all, first: opened, onDone: closePhoto, onOpenDay: { day in
                    closePhoto()
                    onOpenDay(day)
                })
                .opacity(openedUp ? 1 : 0)
                .allowsHitTesting(openedUp)
                .transition(.identity)
                .zIndex(2)
                .onAppear { withAnimation(OL.Motion.drawerIn) { openedUp = true } }
            }
        }
        .onChange(of: stamp, initial: true) { gather() }
        .onChange(of: menuOpen || opened != nil, initial: true) { _, now in busy = now }
        .onDisappear { busy = false }
        .sensoryFeedback(OL.Haptics.level1, trigger: layout.wrappedValue)
        .sensoryFeedback(OL.Motion.pageFeel, trigger: openedUp)
        .task {
            // Screenshot hook: the first photo, open.
            if ProcessInfo.processInfo.arguments.contains("-galleryOpen") {
                try? await Task.sleep(for: .milliseconds(300))
                if let first = photos.first { open(first) }
            }
        }
    }

    private func open(_ photo: DayPhoto) {
        openedUp = false
        opened = photo.id
    }

    private func closePhoto() {
        withAnimation(OL.Motion.drawerOut) { openedUp = false }
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(OL.Motion.drawerOutSeconds))
            opened = nil
        }
    }

    private func tile(_ photo: DayPhoto, width: CGFloat, height: CGFloat, radius: CGFloat) -> some View {
        Button { open(photo) } label: {
            GalleryImage(photo: photo)
                .frame(width: width, height: height)
                .clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Photo")
    }

    // MARK: - Mosaic

    /// Rows of two, one, then three photos, each row as tall as it needs to be to fill the
    /// width with every photo whole. Grouped under months, as Home heads its dates.
    private func mosaic(width: CGFloat) -> some View {
        let gap: CGFloat = 4
        return LazyVStack(alignment: .leading, spacing: 0) {
            ForEach(MonthGroups.of(shotDays), id: \.start) { month in
                VStack(spacing: 0) {
                    Hairline()
                    Text(MonthGroups.name.string(from: month.start))
                        .font(OL.text(14))
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.top, 16)
                }
                .padding(.top, month.start == MonthGroups.of(shotDays).first?.start ? 12 : 24)

                if wide != nil {
                    // A wide window: as many photos to a row as fill it at a steady height.
                    PhotoRows(photos: month.days.flatMap(\.sortedPhotos), width: width, target: 200, gap: gap) { open($0) }
                        .padding(.top, 12)
                }
                VStack(alignment: .leading, spacing: gap) {
                    ForEach(Array((wide != nil ? [] : Self.rows(of: month.days.flatMap(\.sortedPhotos))).enumerated()), id: \.offset) { _, row in
                        let shapes = row.map { PhotoShape.ratio(of: $0) }
                        let fill = (width - gap * CGFloat(row.count - 1)) / max(shapes.reduce(0, +), 0.01)
                        // A lone upright photo would be taller than the screen is wide: it keeps to the width.
                        let height = min(fill, width)
                        HStack(spacing: gap) {
                            ForEach(Array(row.enumerated()), id: \.element.id) { index, photo in
                                tile(photo, width: height * shapes[index], height: height, radius: 12)
                            }
                        }
                    }
                }
                .padding(.top, 12)
            }
        }
    }

    /// Two, then one, then three to a row. A photo taller than it is wide never gets a
    /// row to itself while another is left to share it.
    @MainActor
    private static func rows(of photos: [DayPhoto]) -> [[DayPhoto]] {
        let cycle = [2, 1, 3]
        var rows: [[DayPhoto]] = []
        var index = 0
        while index < photos.count {
            var take = cycle[rows.count % cycle.count]
            if take == 1, PhotoShape.ratio(of: photos[index]) < 1.2 { take = 2 }
            let end = min(index + take, photos.count)
            rows.append(Array(photos[index..<end]))
            index = end
        }
        return rows
    }

    // MARK: - Columns

    /// Columns that start level, each photo dropped into whichever is shortest so far.
    /// `weights` gives the columns' widths against each other.
    private func columns(_ weights: [CGFloat], of photos: [DayPhoto], width: CGFloat, radius: CGFloat) -> some View {
        let gap: CGFloat = 4
        let free = width - gap * CGFloat(weights.count - 1)
        let widths = weights.map { free * $0 / weights.reduce(0, +) }
        var stacks = Array(repeating: [DayPhoto](), count: weights.count)
        var heights = Array(repeating: CGFloat(0), count: weights.count)
        for photo in photos {
            let shortest = heights.indices.min { heights[$0] < heights[$1] } ?? 0
            stacks[shortest].append(photo)
            heights[shortest] += widths[shortest] / PhotoShape.ratio(of: photo) + gap
        }
        return HStack(alignment: .top, spacing: gap) {
            ForEach(stacks.indices, id: \.self) { column in
                LazyVStack(spacing: gap) {
                    ForEach(stacks[column]) { photo in
                        tile(photo, width: widths[column], height: widths[column] / PhotoShape.ratio(of: photo), radius: radius)
                    }
                }
                .frame(width: widths[column])
            }
        }
    }

    // MARK: - A strip a day

    private func strips(width: CGFloat) -> some View {
        let height: CGFloat = 148
        return LazyVStack(alignment: .leading, spacing: 0) {
            ForEach(shotDays) { day in
                let shots = day.sortedPhotos
                HStack {
                    Button { onOpenDay(day) } label: {
                        Text(OLDate.day.string(from: day.date))
                            .font(OL.text(14))
                            .underline()
                            .frame(height: 44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    Spacer()
                    Text(shots.count == 1 ? "1 photo" : "\(shots.count) photos")
                        .font(OL.text(14))
                }
                .padding(.top, 10)

                FadingRow(inset: OL.Metrics.homePadding) {
                    HStack(spacing: 4) {
                        ForEach(shots) { photo in
                            tile(photo, width: height * PhotoShape.ratio(of: photo), height: height, radius: 12)
                        }
                    }
                }
                // The strip runs to both sides of the screen, fading where there is more.
                .padding(.horizontal, -OL.Metrics.homePadding)
            }
        }
        .padding(.top, 10)
    }

    // MARK: - Loose prints

    /// Two packed columns of prints: a white border, square corners, each turned a little
    /// one way or the other and just overlapping the one above.
    private func prints(_ photos: [DayPhoto], width: CGFloat) -> some View {
        let widths = [width * 0.55, width * 0.45]
        var stacks: [[DayPhoto]] = [[], []]
        var heights: [CGFloat] = [0, 12]
        for photo in photos {
            let shortest = heights[0] <= heights[1] ? 0 : 1
            stacks[shortest].append(photo)
            heights[shortest] += widths[shortest] / PhotoShape.ratio(of: photo) - 6
        }
        return HStack(alignment: .top, spacing: 0) {
            ForEach(0..<2, id: \.self) { column in
                LazyVStack(spacing: -6) {
                    ForEach(stacks[column]) { photo in
                        let w = widths[column]
                        Button { open(photo) } label: {
                            GalleryImage(photo: photo)
                                .frame(width: w - 8, height: (w - 8) / PhotoShape.ratio(of: photo))
                                .padding(4)
                                .background(Color.white)
                                .shadow(color: .black.opacity(0.45), radius: 7, y: 4)
                                .rotationEffect(.degrees(Self.turn(of: photo)))
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Photo")
                    }
                }
                .frame(width: widths[column])
                .padding(.top, column == 1 ? 12 : 0)
            }
        }
    }

    /// Between two and a half degrees either way, the same for a photo every time.
    private static func turn(of photo: DayPhoto) -> Double {
        let bytes = withUnsafeBytes(of: photo.id.uuid) { Array($0) }
        let spread = Double(Int(bytes[0]) + Int(bytes[5])) / 510
        let amount = 1 + spread * 1.5
        return bytes[9] % 2 == 0 ? amount : -amount
    }
}

/// One photo from the gallery, open: whole, over the gallery blurred and dimmed. Close at
/// the left, which photo it is at the right, and its day underneath, which opens that day.
/// A swipe moves to the next.
struct PhotoLightbox: View {
    let photos: [DayPhoto]
    let first: UUID
    let onDone: () -> Void
    let onOpenDay: (Day) -> Void

    @State private var current: UUID?
    @Environment(\.look) private var look
    /// With a pointer and a keyboard there is no swipe: arrows at the sides step through
    /// the photos, as the arrow keys do, and Escape closes.
    @Environment(\.wide) private var wide

    private func step(_ by: Int) {
        let next = index + by
        guard photos.indices.contains(next) else { return }
        withAnimation(OL.Motion.ease(0.25)) { current = photos[next].id }
    }

    private func arrow(_ icon: String, _ name: String, by: Int, key: KeyEquivalent) -> some View {
        Button { step(by) } label: {
            Image(icon)
                .resizable()
                .frame(width: OL.Metrics.iconSize, height: OL.Metrics.iconSize)
                .foregroundStyle(.white)
                .frame(width: OL.Metrics.circleButton, height: OL.Metrics.circleButton)
                .background {
                    Circle().fill(Color.white.opacity(0.10))
                    Circle().strokeBorder(Color.white.opacity(0.2), lineWidth: 1.4)
                }
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .keyboardShortcut(key, modifiers: [])
        .accessibilityLabel(name)
        .opacity(photos.indices.contains(index + by) ? 1 : 0.3)
    }

    private var index: Int { photos.firstIndex { $0.id == current } ?? 0 }
    private var shown: DayPhoto? { photos.indices.contains(index) ? photos[index] : nil }

    var body: some View {
        ZStack {
            // Darker over a light theme, so the white on it reads as well as it does over a dark one.
            Glass(tint: Color.black.opacity(look.backdrop.isDark ? 0.45 : 0.72), blur: 60, shape: Rectangle())
                .ignoresSafeArea()

            VStack(spacing: 0) {
                HStack {
                    Button(action: onDone) {
                        Image("icon-x")
                            .resizable()
                            .frame(width: OL.Metrics.iconSize, height: OL.Metrics.iconSize)
                            .foregroundStyle(.white)
                            .frame(width: OL.Metrics.circleButton, height: OL.Metrics.circleButton)
                            .background {
                                Circle().fill(Color.white.opacity(0.10))
                                Circle().strokeBorder(Color.white.opacity(0.2), lineWidth: 1.4)
                            }
                            .contentShape(Circle())
                    }
                    .buttonStyle(.plain)
                    .keyboardShortcut(.cancelAction)
                    .accessibilityLabel("Close")
                    Spacer()
                    Text("\(index + 1) of \(photos.count)")
                        .font(OL.text(14))
                }
                .padding(.horizontal, OL.Metrics.homePadding)
                .padding(.top, 8)

                GeometryReader { geo in
                    ScrollView(.horizontal) {
                        LazyHStack(spacing: 0) {
                            ForEach(photos) { photo in
                                PhotoImage(photo: photo, fills: false, fittedRadius: 24)
                                    .padding(.horizontal, OL.Metrics.homePadding)
                                    .frame(width: max(geo.size.width, 1), height: max(geo.size.height, 1))
                                    .id(photo.id)
                            }
                        }
                        .scrollTargetLayout()
                    }
                    .scrollTargetBehavior(.viewAligned)
                    .scrollPosition(id: $current)
                    .scrollIndicators(.hidden)
                }
                .padding(.vertical, 16)
                .padding(.horizontal, wide != nil ? OL.Metrics.circleButton + 16 : 0)
                .overlay {
                    if wide != nil, photos.count > 1 {
                        HStack {
                            arrow("icon-chevron-left", "Previous", by: -1, key: .leftArrow)
                            Spacer()
                            arrow("icon-chevron-right", "Next", by: 1, key: .rightArrow)
                        }
                        .padding(.horizontal, OL.Metrics.homePadding)
                    }
                }

                if let day = shown?.day {
                    Button { onOpenDay(day) } label: {
                        Text(OLDate.day.string(from: day.date))
                            .font(OL.text(14))
                            .underline()
                            .frame(height: 44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
            .foregroundStyle(.white)
            .padding(.bottom, 8)
        }
        .onAppear { if current == nil { current = first } }
    }
}
