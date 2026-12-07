import SwiftUI

/// Every day that has an entry, newest first, straight on the background: as a list, or as
/// a calendar. A tap on a day shows it on Home.
struct AllEntriesView: View {
    let days: [Day]
    let onBack: () -> Void
    let onOpen: (Day) -> Void

    @Environment(\.look) private var look
    /// `-allCalendar` is a screenshot hook.
    @State private var calendar = ProcessInfo.processInfo.arguments.contains("-allCalendar")

    private var written: [Day] { days.filter { !$0.isEmpty }.sorted { $0.date > $1.date } }

    /// The months that hold an entry, newest first, each with its days.
    private var months: [(start: Date, days: [Day])] {
        let cal = Calendar.current
        let groups = Dictionary(grouping: written) { cal.date(from: cal.dateComponents([.year, .month], from: $0.date)) ?? $0.date }
        return groups.keys.sorted(by: >).map { ($0, groups[$0] ?? []) }
    }

    private static let monthName: DateFormatter = {
        let f = DateFormatter()
        f.setLocalizedDateFormatFromTemplate("MMMMyyyy")
        return f
    }()

    private static let views = [
        FloatingItem(id: false, title: "List", icon: "icon-list"),
        FloatingItem(id: true, title: "Calendar", icon: "icon-calendar"),
    ]

    var body: some View {
        // The page every place shares: the header stays, the days scroll up under it.
        PlacePage {
            BackButton(plate: look.dateEntry, action: onBack)
            Spacer()
            ViewSwitcher(items: Self.views, selection: $calendar)
        } title: {
            PlaceTitle("All Entries")
        } content: { _ in
            LazyVStack(alignment: .leading, spacing: 0) {
                ForEach(months, id: \.start) { month in
                    Text(Self.monthName.string(from: month.start))
                        .font(OL.text(14))
                        .padding(.top, month.start == months.first?.start ? 12 : 24)
                        .padding(.bottom, calendar ? 12 : 6)
                    if calendar {
                        grid(month.start, month.days)
                    } else {
                        ForEach(month.days) { day in
                            EntryRow(day: day) { onOpen(day) }
                        }
                    }
                }
            }
        }
    }

    // MARK: - Calendar

    private func grid(_ start: Date, _ entries: [Day]) -> some View {
        let cal = Calendar.current
        let count = cal.range(of: .day, in: .month, for: start)?.count ?? 30
        let lead = (cal.component(.weekday, from: start) - cal.firstWeekday + 7) % 7
        let byDay = Dictionary(entries.map { (cal.component(.day, from: $0.date), $0) }, uniquingKeysWith: { a, _ in a })
        return LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 0), count: 7), spacing: 6) {
            ForEach(0..<lead, id: \.self) { _ in Color.clear.frame(height: 44) }
            ForEach(1...count, id: \.self) { number in
                if let day = byDay[number] {
                    Button {
                        onOpen(day)
                    } label: {
                        Text("\(number)")
                            .font(OL.display(16))
                            .foregroundStyle(day.featuredPhoto != nil ? Color.white : look.backdrop.ink)
                            .frame(width: 44, height: 44)
                            .background {
                                if let photo = day.featuredPhoto {
                                    PhotoImage(photo: photo, thumbnail: true)
                                        .clipShape(Circle())
                                    Circle().fill(Color.black.opacity(0.32))
                                } else {
                                    Plated(plate: look.dateEntry, shape: Circle())
                                }
                            }
                    }
                    .buttonStyle(.plain)
                } else {
                    Text("\(number)")
                        .font(OL.display(16))
                        .foregroundStyle(look.onDateEmpty)
                        .frame(width: 44, height: 44)
                }
            }
        }
    }
}
