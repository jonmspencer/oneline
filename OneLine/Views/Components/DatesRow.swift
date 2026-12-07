import SwiftUI

/// Month label over a horizontal run of day circles that ends on today (Figma 46:2595).
/// Days with a line are a touch brighter; the selected day is solid white. Tapping a day
/// selects it, and Main shows that day's entry beneath the row.
struct DatesRow: View {
    let days: [Day]
    let todayStart: Date
    @Binding var selected: Date
    /// Opens All Entries, from the link at the right of the month.
    var onAll: () -> Void = {}

    private static let span = 60
    private let calendar = Calendar.current
    /// The leading visible date as the row scrolls; drives the month label.
    @State private var scrolledTo: Date?
    /// Counts resizes of the row (an iPhone Duo folding or opening). Each one rebuilds the
    /// scroll view, so it starts again from its end, on today.
    @State private var resizes = 0
    @State private var rowWidth: CGFloat = 0
    @Environment(\.look) private var look
    /// On a wide window the row stops at its column's edge, where earlier days fade out
    /// rather than being cut. On a phone it runs off the screen's edge as it always has.
    @Environment(\.wide) private var wide

    private var dates: [Date] {
        (0..<Self.span).reversed().compactMap { calendar.date(byAdding: .day, value: -$0, to: todayStart) }
    }

    /// Month and year of the dates in view: the middle of the visible run (about six
    /// circles fit), so the label flips as the row is dragged across a month boundary.
    private var monthLabel: String {
        let f = DateFormatter()
        f.setLocalizedDateFormatFromTemplate("MMMMyyyy")
        let anchor = scrolledTo.flatMap { calendar.date(byAdding: .day, value: 3, to: $0) } ?? selected
        return f.string(from: min(anchor, todayStart))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(spacing: 0) {
                Hairline()
                HStack {
                    RollingText(monthLabel, font: OL.text(14), color: look.backdrop.ink)
                    Spacer()
                    Button(action: onAll) {
                        HStack(spacing: 2) {
                            Text("All Entries")
                                .font(OL.text(14))
                                .underline(!look.linkChevron)
                            if look.linkChevron {
                                Image("icon-chevron-right")
                                    .resizable()
                                    .frame(width: 16, height: 16)
                            }
                        }
                        .foregroundStyle(look.backdrop.ink)
                        // A 44pt touch height that takes no room in the row.
                        .frame(height: 44)
                        .contentShape(Rectangle())
                        .padding(.vertical, -13.5)
                    }
                    .buttonStyle(.plain)
                }
                .padding(.top, 16)
            }
            .padding(.horizontal, OL.Metrics.homePadding)

            ScrollView(.horizontal) {
                LazyHStack(spacing: 4) {
                    ForEach(dates, id: \.self) { date in
                        let day = days.first { $0.date == date }
                        DateCircle(
                            date: date,
                            isSelected: date == selected,
                            isToday: date == todayStart,
                            hasLine: day != nil && !(day!.isEmpty),
                            photo: day?.featuredPhoto
                        )
                        .onTapGesture {
                            withAnimation(.easeOut(duration: 0.2)) { selected = date }
                        }
                    }
                }
                .scrollTargetLayout()
                .padding(.horizontal, OL.Metrics.homePadding)
            }
            .scrollIndicators(.hidden)
            .scrollPosition(id: $scrolledTo, anchor: .leading)
            .defaultScrollAnchor(.trailing)
            .mask {
                HStack(spacing: 0) {
                    LinearGradient(colors: [wide != nil ? .clear : .black, .black], startPoint: .leading, endPoint: .trailing)
                        .frame(width: 72)
                    Color.black
                }
            }
            .id(resizes)
        }
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width in
            if rowWidth > 0, abs(width - rowWidth) > 1 {
                scrolledTo = nil
                resizes += 1
            }
            rowWidth = width
        }
    }
}

/// Every variant sits on a 111 background blur, as the component does in Figma.
/// Figma "Date" component (46:2373): Selected = white with black text; Default (a day
/// with a line) = 10% white fill and a 1.4pt ring at 20% white; No Entry = 25% black fill, 40% text.
/// Those are Classic; each theme gives its own three (see `Look`).
struct DateCircle: View {
    let date: Date
    let isSelected: Bool
    let isToday: Bool
    let hasLine: Bool
    /// The day's featured photo, shown inside the circle unless the day is selected.
    var photo: DayPhoto?

    @Environment(\.look) private var look

    private static let weekday: DateFormatter = {
        let f = DateFormatter()
        f.setLocalizedDateFormatFromTemplate("EEE")
        return f
    }()

    var body: some View {
        // Figma trims both texts to cap height with a 4pt gap; SwiftUI keeps full line
        // boxes, so a negative spacing lands the same visual gap.
        VStack(spacing: -3) {
            Text("\(Calendar.current.component(.day, from: date))")
                .font(OL.display(20))
            Text(Self.weekday.string(from: date))
                .font(OL.text(10))
        }
        .foregroundStyle(textColor)
        .frame(width: 60, height: 60)
        .background {
            if isSelected {
                Plated(plate: look.dateSelected, shape: Circle())
            } else if let photo {
                // The photo, dimmed so the date stays readable, with the ring a touch stronger.
                PhotoImage(photo: photo, thumbnail: true)
                    .clipShape(Circle())
                Circle().fill(Color.black.opacity(0.32))
                Circle().strokeBorder(Color.white.opacity(0.35), lineWidth: 1.4)
            } else if hasLine {
                Plated(plate: look.dateEntry, shape: Circle())
            } else {
                Plated(plate: look.dateEmpty, shape: Circle())
            }
        }
        .contentShape(Circle())
    }

    private var textColor: Color {
        if isSelected { return look.onDateSelected }
        // A photo is dimmed under the date, so the date on it is white in every theme.
        if photo != nil { return .white }
        return hasLine ? look.backdrop.ink : look.onDateEmpty
    }
}
