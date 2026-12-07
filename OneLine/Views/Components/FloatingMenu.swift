import SwiftUI

extension Look {
    /// What floats over a page at the foot of the screen (the nav, the gallery's views):
    /// its fill, and the colour of what is on it.
    var floating: Plate {
        if self == .glass { return Plate(system: .regular) }
        return Plate(tint: Color(hex: 0x1E1E22).opacity(0.6), blur: 30, edge: .white.opacity(0.14))
    }

    var onFloating: Color { .white }
}

/// One choice in a floating menu.
struct FloatingItem<ID: Hashable>: Identifiable {
    let id: ID
    let title: String
    let icon: String
}

/// A circle at the foot of the screen showing where you are. A tap opens it into a bar of
/// every choice (icon and name, the current one filled) that scrolls sideways; a pick, or
/// a tap anywhere else, closes it again.
struct FloatingMenu<ID: Hashable>: View {
    let items: [FloatingItem<ID>]
    @Binding var selection: ID
    @Binding var open: Bool
    /// The side of the screen the circle sits on, and the bar grows out from.
    var edge: HorizontalAlignment = .leading
    /// The circle's size, and the bar's height.
    var size: CGFloat = OL.Metrics.circleButton
    var label = "Menu"
    /// How far it sits from the side and the foot of the screen.
    var inset: CGFloat = OL.Metrics.homePadding
    var bottom: CGFloat = 24
    /// Closed, the circle takes the fill of the selected date (white on Classic) in place
    /// of the quiet floating one: the main nav.
    var bright = false

    @Environment(\.look) private var look
    /// Whether the open bar has items out of view before its start, and after its end.
    @State private var moreBefore = false
    @State private var moreAfter = false

    private var current: FloatingItem<ID>? { items.first { $0.id == selection } ?? items.first }
    private var alignment: Alignment { edge == .leading ? .bottomLeading : .bottomTrailing }

    var body: some View {
        ZStack(alignment: alignment) {
            if open {
                // Anywhere off the bar closes it.
                Color.black.opacity(0.001)
                    .ignoresSafeArea()
                    .onTapGesture { close() }
            }

            ZStack {
                if open {
                    bar.transition(.opacity)
                } else {
                    circle.transition(.opacity)
                }
            }
            .frame(maxWidth: open ? .infinity : size, alignment: edge == .leading ? .leading : .trailing)
            .frame(height: size)
            .background { Plated(plate: bright && !open ? look.dateSelected : look.floating, shape: Capsule()) }
            .clipShape(Capsule())
            .padding(.horizontal, inset)
            .padding(.bottom, bottom)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: alignment)
        .ignoresSafeArea(.container, edges: .bottom)
        .ignoresSafeArea(.keyboard)
        .sensoryFeedback(OL.Haptics.level1, trigger: open)
    }

    private var circle: some View {
        Button {
            withAnimation(OL.Motion.ease(0.3)) { open = true }
        } label: {
            Image(current?.icon ?? "icon-list")
                .resizable()
                .frame(width: OL.Metrics.iconSize, height: OL.Metrics.iconSize)
                .foregroundStyle(bright ? look.onDateSelected : look.onFloating)
                .frame(width: size, height: size)
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }

    private var bar: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal) {
                HStack(spacing: 0) {
                    ForEach(items) { item in
                        let on = item.id == selection
                        Button {
                            selection = item.id
                            close()
                        } label: {
                            HStack(spacing: 6) {
                                Image(item.icon)
                                    .resizable()
                                    .frame(width: 20, height: 20)
                                Text(item.title)
                                    .font(OL.text(16))
                                    .lineLimit(1)
                            }
                            .foregroundStyle(on ? look.onDateSelected : look.onFloating)
                            .padding(.leading, 10)
                            .padding(.trailing, 14)
                            .frame(height: size - 8)
                            .background { if on { Plated(plate: look.dateSelected, shape: Capsule()) } }
                            .contentShape(Capsule())
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(on ? .isSelected : [])
                        .id(item.id)
                    }
                }
                .padding(4)
            }
            .scrollIndicators(.hidden)
            // Names fade only at an end where more of the bar is still out of view: an item
            // scrolled fully into view is never faded.
            .onScrollGeometryChange(for: [Bool].self) { geometry in
                let x = geometry.contentOffset.x + geometry.contentInsets.leading
                let most = geometry.contentSize.width - geometry.containerSize.width
                return [x > 1, x < most - 1]
            } action: { _, hidden in
                moreBefore = hidden[0]
                moreAfter = hidden[1]
            }
            .mask {
                HStack(spacing: 0) {
                    LinearGradient(colors: [moreBefore ? .clear : .black, .black], startPoint: .leading, endPoint: .trailing)
                        .frame(width: 48)
                    Color.black
                    LinearGradient(colors: [.black, moreAfter ? .clear : .black], startPoint: .leading, endPoint: .trailing)
                        .frame(width: 48)
                }
            }
            .onAppear { proxy.scrollTo(selection, anchor: .center) }
        }
    }

    private func close() {
        withAnimation(OL.Motion.ease(0.25)) { open = false }
    }
}

/// The switch between a page's views, at its top right: a capsule of icons, the one in use
/// filled as the selected date is. All Entries has the same control for list and calendar.
struct ViewSwitcher<ID: Hashable>: View {
    let items: [FloatingItem<ID>]
    @Binding var selection: ID

    @Environment(\.look) private var look

    var body: some View {
        HStack(spacing: 0) {
            ForEach(items) { item in
                let on = item.id == selection
                Button {
                    selection = item.id
                } label: {
                    Image(item.icon)
                        .resizable()
                        .frame(width: 20, height: 20)
                        .foregroundStyle(on ? look.onDateSelected : look.backdrop.ink)
                        .frame(width: 44, height: 40)
                        .background { if on { Plated(plate: look.dateSelected, shape: Capsule()) } }
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(item.title)
                .accessibilityAddTraits(on ? .isSelected : [])
            }
        }
        .padding(4)
        .background { Plated(plate: look.dateEntry, shape: Capsule()) }
        .sensoryFeedback(OL.Haptics.level1, trigger: selection)
    }
}

/// A capsule of words on the background: a tag, a filter. Filled, as the selected date
/// is, when it is on.
struct Chip<Lead: View>: View {
    let title: String
    var on = false
    @ViewBuilder var lead: () -> Lead

    @Environment(\.look) private var look

    var body: some View {
        HStack(spacing: 6) {
            lead()
            Text(title)
                .font(OL.text(16))
                .lineLimit(1)
        }
        .foregroundStyle(on ? look.onDateSelected : look.backdrop.ink)
        .padding(.horizontal, 14)
        .frame(height: 40)
        .background { Plated(plate: on ? look.dateSelected : look.dateEntry, shape: Capsule()) }
        .contentShape(Capsule())
    }
}

extension Chip where Lead == EmptyView {
    init(title: String, on: Bool = false) {
        self.init(title: title, on: on) { EmptyView() }
    }
}

// MARK: - Lists of entries

/// The months that hold the given days, newest first, each with its days newest first.
enum MonthGroups {
    static func of(_ days: [Day]) -> [(start: Date, days: [Day])] {
        let cal = Calendar.current
        let groups = Dictionary(grouping: days.sorted { $0.date > $1.date }) { cal.date(from: cal.dateComponents([.year, .month], from: $0.date)) ?? $0.date }
        return groups.keys.sorted(by: >).map { ($0, groups[$0] ?? []) }
    }

    static let name: DateFormatter = {
        let f = DateFormatter()
        f.setLocalizedDateFormatFromTemplate("MMMMyyyy")
        return f
    }()
}

/// One day in a list on the background, as All Entries shows it: the date in its circle,
/// a line of the entry, and what the day holds. Tags and people are underlined; when
/// searching, what was found stays at full strength.
struct EntryRow: View {
    let day: Day
    /// The line to show. Empty shows the day's first.
    var line = ""
    var match = ""
    /// In a narrow column: the date sits level with the first line, and the line runs on
    /// for as long as it needs, never cut short.
    var top = false
    let onOpen: () -> Void

    @Environment(\.look) private var look

    var body: some View {
        Button(action: onOpen) {
            HStack(alignment: top ? .top : .center, spacing: 16) {
                DateCircle(date: day.date, isSelected: false, isToday: false, hasLine: true, photo: day.featuredPhoto)
                VStack(alignment: .leading, spacing: 4) {
                    let shown = line.isEmpty ? Mentions.line(of: day) : line
                    if !shown.isEmpty {
                        Text(Mentions.marked(shown, match: match, ink: look.backdrop.ink))
                            .font(OL.display(20))
                            .lineLimit(top ? nil : (match.isEmpty ? 2 : 3))
                            .multilineTextAlignment(.leading)
                    }
                    Text(SavedDayCard.summary(day))
                        .font(OL.text(14))
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.vertical, 14)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .overlay(alignment: .bottom) { Hairline() }
    }
}

/// Entries under their months, in one scroll.
struct EntryList: View {
    let days: [Day]
    var match = ""
    /// Picks the line of a day to show.
    var line: (Day) -> String = { _ in "" }
    let onOpen: (Day) -> Void

    var body: some View {
        LazyVStack(alignment: .leading, spacing: 0) {
            ForEach(MonthGroups.of(days), id: \.start) { month in
                Text(MonthGroups.name.string(from: month.start))
                    .font(OL.text(14))
                    .padding(.top, 24)
                    .padding(.bottom, 6)
                ForEach(month.days) { day in
                    EntryRow(day: day, line: line(day), match: match) { onOpen(day) }
                }
            }
        }
    }
}

/// The page every place shares, straight on the background. Its header stays put: a row
/// of controls (back at the left), then the page's title. Everything else scrolls up under
/// the header, fading slowly out to the top of the screen, and fades the same way at the
/// foot, under the buttons that float there.
struct PlacePage<Top: View, Title: View, Content: View>: View {
    /// Given, where the page is scrolled to.
    var position: Binding<ScrollPosition>?
    @ViewBuilder var top: () -> Top
    @ViewBuilder var title: () -> Title
    /// The scrolling part, told how wide it is.
    @ViewBuilder var content: (CGFloat) -> Content

    @State private var headerHeight: CGFloat = 116
    @State private var topInset: CGFloat = 0
    @State private var bottomInset: CGFloat = 0
    @State private var own = ScrollPosition()
    @Environment(\.placeSides) private var sides

    /// How far up from the screen's safe foot the page fades, under the buttons there.
    private static var foot: CGFloat { 130 }
    /// The fade at the top and the foot: slow at first, quickening only at the last.
    private static var fade: [Gradient.Stop] {
        [
            .init(color: .clear, location: 0), .init(color: .black.opacity(0.03), location: 0.3),
            .init(color: .black.opacity(0.10), location: 0.5), .init(color: .black.opacity(0.26), location: 0.7),
            .init(color: .black.opacity(0.55), location: 0.87), .init(color: .black, location: 1),
        ]
    }

    var body: some View {
        ZStack(alignment: .top) {
            GeometryReader { geo in
                ScrollView {
                    content(max(geo.size.width - 2 * OL.Metrics.homePadding, 1))
                        // Clear of the header it scrolls under, and of the buttons at the foot.
                        .padding(.top, topInset + headerHeight + 12)
                        .padding(.bottom, Self.foot + bottomInset)
                        .padding(.horizontal, OL.Metrics.homePadding)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .scrollIndicators(.hidden)
                .scrollDismissesKeyboard(.immediately)
                .scrollPosition(position ?? $own)
                .mask {
                    VStack(spacing: 0) {
                        LinearGradient(stops: Self.fade, startPoint: .top, endPoint: .bottom)
                            .frame(height: topInset + headerHeight + 16)
                        Color.black
                        LinearGradient(stops: Self.fade, startPoint: .bottom, endPoint: .top)
                            .frame(height: Self.foot + bottomInset)
                    }
                }
            }
            // To the very top and foot of the screen, so the fades have the whole way to run.
            .ignoresSafeArea(.container, edges: .vertical)

            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 8) { top() }
                    .frame(height: OL.Metrics.circleButton)
                title()
                    .allowsHitTesting(false)
            }
            .padding(.horizontal, OL.Metrics.homePadding)
            // A wide window gives the header more room under its title bar.
            .padding(.top, 8 + (sides?.top ?? 0))
            .frame(maxWidth: .infinity, alignment: .leading)
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { headerHeight = $0 }
        }
        // On a wide window: right of the sidebar, centred, and no wider than the place allows.
        .padding(.leading, sides?.leading ?? 0)
        .padding(.trailing, sides?.trailing ?? 0)
        .foregroundStyle(OL.Colors.ink)
        .onGeometryChange(for: [CGFloat].self) { [$0.safeAreaInsets.top, $0.safeAreaInsets.bottom] } action: { insets in
            topInset = insets[0]
            bottomInset = insets[1]
        }
    }
}

/// The title of a place: 32pt in the display voice, with room for something small at
/// its right (the gallery's count).
struct PlaceTitle<Trailing: View>: View {
    let text: String
    @ViewBuilder var trailing: () -> Trailing

    var body: some View {
        HStack(alignment: .center, spacing: 16) {
            Text(text)
                .font(OL.display(32))
            Spacer()
            trailing()
        }
        .padding(.top, 20)
    }
}

extension PlaceTitle where Trailing == EmptyView {
    init(_ text: String) {
        self.init(text: text) { EmptyView() }
    }
}

/// A row that scrolls sideways when it cannot fit. It never cuts an item off hard at an
/// edge: an end with more still out of view fades out, and an end with nothing more
/// beyond it is left whole.
struct FadingRow<Content: View>: View {
    /// How far the row's contents sit in from each end when scrolled fully that way.
    var inset: CGFloat = 0
    @ViewBuilder var content: () -> Content

    @State private var moreBefore = false
    @State private var moreAfter = false

    var body: some View {
        ScrollView(.horizontal) {
            content()
                .padding(.horizontal, inset)
        }
        .scrollIndicators(.hidden)
        .onScrollGeometryChange(for: [Bool].self) { geometry in
            let x = geometry.contentOffset.x + geometry.contentInsets.leading
            let most = geometry.contentSize.width - geometry.containerSize.width
            return [x > 1, x < most - 1]
        } action: { _, hidden in
            moreBefore = hidden[0]
            moreAfter = hidden[1]
        }
        .mask {
            HStack(spacing: 0) {
                LinearGradient(colors: [moreBefore ? .clear : .black, .black], startPoint: .leading, endPoint: .trailing)
                    .frame(width: 48)
                Color.black
                LinearGradient(colors: [.black, moreAfter ? .clear : .black], startPoint: .leading, endPoint: .trailing)
                    .frame(width: 48)
            }
        }
    }
}
