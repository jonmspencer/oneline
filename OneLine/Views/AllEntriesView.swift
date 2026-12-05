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

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                BackButton(action: onBack)
                Spacer()
                // List or calendar: the side in use takes the selected date's fill.
                HStack(spacing: 0) {
                    side("icon-list", "List", on: !calendar) { calendar = false }
                    side("icon-calendar", "Calendar", on: calendar) { calendar = true }
                }
                .padding(4)
                .background { Plated(plate: look.dateEntry, shape: Capsule()) }
            }

            Text("All Entries")
                .font(OL.display(32))
                .padding(.top, 20)

            ScrollView {
                LazyVStack(alignment: .leading, spacing: 0) {
                    ForEach(months, id: \.start) { month in
                        Text(Self.monthName.string(from: month.start))
                            .font(OL.text(14))
                            .padding(.top, 24)
                            .padding(.bottom, calendar ? 12 : 6)
                        if calendar {
                            grid(month.start, month.days)
                        } else {
                            ForEach(month.days) { day in row(day) }
                        }
                    }
                }
                .padding(.bottom, 40)
            }
            .scrollIndicators(.hidden)
        }
        .foregroundStyle(OL.Colors.ink)
        .padding(.horizontal, OL.Metrics.homePadding)
        .padding(.top, 8)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .sensoryFeedback(OL.Haptics.level1, trigger: calendar)
    }

    private func side(_ icon: String, _ name: String, on: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(icon)
                .resizable()
                .frame(width: 20, height: 20)
                .foregroundStyle(on ? look.onDateSelected : look.backdrop.ink)
                .frame(width: 44, height: 40)
                .background { if on { Plated(plate: look.dateSelected, shape: Capsule()) } }
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(name)
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    // MARK: - List

    private func row(_ day: Day) -> some View {
        Button {
            onOpen(day)
        } label: {
            HStack(spacing: 16) {
                DateCircle(date: day.date, isSelected: false, isToday: false, hasLine: true, photo: day.featuredPhoto)
                VStack(alignment: .leading, spacing: 4) {
                    let line = day.trimmedText.isEmpty ? (day.sortedBlocks.first?.trimmedText ?? "") : day.trimmedText
                    if !line.isEmpty {
                        Text(line)
                            .font(OL.display(20))
                            .lineLimit(2)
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
