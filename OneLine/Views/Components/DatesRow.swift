import SwiftUI

/// Month label over a horizontal run of day circles that ends on today (Figma 46:2595).
/// Days with a line are a touch brighter; the selected day is solid white. Tapping a day
/// selects it, and Main shows that day's entry beneath the row.
struct DatesRow: View {
    let days: [Day]
    let todayStart: Date
    @Binding var selected: Date

    private static let span = 60
    private let calendar = Calendar.current
    /// The leading visible date as the row scrolls; drives the month label.
    @State private var scrolledTo: Date?
    /// Counts resizes of the row (an iPhone Duo folding or opening). Each one rebuilds the
    /// scroll view, so it starts again from its end, on today.
    @State private var resizes = 0
    @State private var rowWidth: CGFloat = 0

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
                Rectangle().fill(Color.white.opacity(0.2)).frame(height: 1)
                RollingText(monthLabel, font: OL.text(14), color: .white)
                    .frame(maxWidth: .infinity, alignment: .leading)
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
                            hasLine: day != nil && !(day!.isEmpty)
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

/// Figma "Date" component (46:2373): Selected = white with black text; Default (a day
/// with a line) = 10% white fill and a 1.4pt ring at 20% white; No Entry = 25% black fill, 40% text.
struct DateCircle: View {
    let date: Date
    let isSelected: Bool
    let isToday: Bool
    let hasLine: Bool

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
                Circle().fill(.white)
                Circle().strokeBorder(.white, lineWidth: 1)
            } else if hasLine {
                Circle().fill(Color.white.opacity(0.10))
                Circle().strokeBorder(Color.white.opacity(0.2), lineWidth: 1.4)
            } else {
                Circle().fill(Color.black.opacity(0.25))
            }
        }
        .contentShape(Circle())
    }

    private var textColor: Color {
        if isSelected { return OL.Colors.ink }
        return hasLine ? .white : .white.opacity(0.4)
    }
}
