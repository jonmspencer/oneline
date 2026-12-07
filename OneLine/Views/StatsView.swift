import SwiftUI

/// Every number on the Stats page, worked out once from the days.
struct StatsData {
    var photoBytes = 0
    var entryBytes = 0
    var streak = 0
    var longestStreak = 0
    var daysLogged = 0
    var firstEntry: Date?
    var entries = 0
    var words = 0
    var photos = 0
    var journaledSeconds = 0.0
    var reread = 0
    /// Words written in each of the last months, oldest first.
    var months: [(start: Date, words: Int)] = []
    var longestEntry: (words: Int, date: Date)?
    /// The hour most entries were written in.
    var usualHour: Int?
    /// The start of every day that has an entry.
    var written: Set<Date> = []

    init(days: [Day], today: Date = Calendar.current.startOfDay(for: .now)) {
        let cal = Calendar.current
        let logged = days.filter { !$0.isEmpty }
        daysLogged = logged.count
        written = Set(logged.map(\.date))
        firstEntry = logged.map(\.date).min()

        var byMonth: [Date: Int] = [:]
        var hours: [Int: Int] = [:]
        for day in logged {
            let parts = [day.trimmedText] + day.sortedBlocks.map(\.trimmedText)
            entries += parts.filter { !$0.isEmpty }.count
            let count = SavedDayCard.wordCount(day)
            words += count
            entryBytes += parts.reduce(0) { $0 + $1.utf8.count } + (day.prompt?.utf8.count ?? 0) + day.sortedBlocks.reduce(0) { $0 + ($1.prompt?.utf8.count ?? 0) }
            let shots = day.sortedPhotos
            photos += shots.count
            photoBytes += shots.reduce(0) { $0 + $1.bytes }
            journaledSeconds += day.journaledSeconds
            reread += day.viewCount
            if count > (longestEntry?.words ?? 0) { longestEntry = (count, day.date) }
            if day.hasWriting {
                let month = cal.date(from: cal.dateComponents([.year, .month], from: day.date)) ?? day.date
                byMonth[month, default: 0] += count
                hours[cal.component(.hour, from: day.writtenAt ?? day.createdAt), default: 0] += 1
            }
        }
        usualHour = hours.max { ($0.value, -$0.key) < ($1.value, -$1.key) }?.key

        // The last ten months up to this one, empty months included once writing has begun.
        if let first = byMonth.keys.min(), let thisMonth = cal.date(from: cal.dateComponents([.year, .month], from: today)) {
            var run: [(Date, Int)] = []
            var month = thisMonth
            while month >= first, run.count < 10 {
                run.append((month, byMonth[month] ?? 0))
                guard let before = cal.date(byAdding: .month, value: -1, to: month) else { break }
                month = before
            }
            months = run.reversed().map { (start: $0.0, words: $0.1) }
        }

        // Runs of days in a row: the one ending today (or yesterday), and the longest ever.
        var run = 0
        var previous: Date?
        for date in written.sorted() {
            if let previous, cal.date(byAdding: .day, value: 1, to: previous) == date { run += 1 } else { run = 1 }
            longestStreak = max(longestStreak, run)
            previous = date
        }
        var cursor = written.contains(today) ? today : cal.date(byAdding: .day, value: -1, to: today)!
        while written.contains(cursor) {
            streak += 1
            cursor = cal.date(byAdding: .day, value: -1, to: cursor)!
        }
    }

    static func size(_ bytes: Int) -> String {
        ByteCountFormatter.string(fromByteCount: Int64(bytes), countStyle: .file)
    }

    static func number(_ count: Int) -> String {
        count.formatted(.number.grouping(.automatic))
    }

    static func days(_ count: Int) -> String {
        count == 1 ? "1 day" : "\(number(count)) days"
    }

    /// "14h 20m", or "20m" under an hour.
    var journaled: String {
        let minutes = Int((journaledSeconds / 60).rounded())
        return minutes >= 60 ? "\(minutes / 60)h \(minutes % 60)m" : "\(minutes)m"
    }

    var usualTime: String? {
        guard let usualHour else { return nil }
        let hour = usualHour % 12 == 0 ? 12 : usualHour % 12
        return "\(hour)\(usualHour < 12 ? "am" : "pm")"
    }

    static let monthName: DateFormatter = {
        let f = DateFormatter()
        f.setLocalizedDateFormatFromTemplate("MMMM")
        return f
    }()

    static let fullDate: DateFormatter = {
        let f = DateFormatter()
        f.dateStyle = .long
        return f
    }()
}

/// Stats, straight on the background: an overview in cards, the same numbers as tiles, or
/// as a list. The switch at the top right picks between them.
struct StatsView: View {
    enum Mode: String, CaseIterable { case overview, tiles, list }

    let days: [Day]
    let onBack: () -> Void

    @Environment(\.look) private var look
    @AppStorage("statsView") private var stored = Mode.overview.rawValue
    /// `-statsView tiles` is a screenshot hook.
    @State private var mode = Preferences.launchValue(after: "-statsView").flatMap(Mode.init(rawValue:))

    private var shown: Binding<Mode> {
        Binding(get: { mode ?? Mode(rawValue: stored) ?? .overview }, set: { mode = $0; stored = $0.rawValue })
    }

    private static let modes = [
        FloatingItem(id: Mode.overview, title: "Overview", icon: "icon-dashboard"),
        FloatingItem(id: Mode.tiles, title: "Tiles", icon: "icon-grid"),
        FloatingItem(id: Mode.list, title: "List", icon: "icon-list"),
    ]

    var body: some View {
        let data = StatsData(days: days)
        PlacePage {
            BackButton(plate: look.dateEntry, action: onBack)
            Spacer()
            ViewSwitcher(items: Self.modes, selection: shown)
        } title: {
            PlaceTitle("Stats")
        } content: { _ in
            switch shown.wrappedValue {
            case .overview: StatsOverview(data: data)
            case .tiles: StatsTiles(data: data)
            case .list: StatsList(data: data)
            }
        }
    }
}

// MARK: - Pieces

/// A pane on the background, in the fill of a date with an entry.
private struct StatCard<Content: View>: View {
    @ViewBuilder var content: () -> Content

    @Environment(\.look) private var look

    var body: some View {
        VStack(alignment: .leading, spacing: 0) { content() }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background { Plated(plate: look.dateEntry, shape: RoundedRectangle(cornerRadius: 24, style: .continuous)) }
    }
}

/// A number in the display voice over its 14pt name.
private struct BigNumber: View {
    let value: String
    let name: String
    var size: CGFloat = 32

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(value)
                .font(OL.display(size))
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            Text(name)
                .font(OL.text(14))
        }
    }
}

/// A 14pt name at the left and its value at the right.
private struct Pair: View {
    let name: String
    let value: String

    var body: some View {
        HStack(spacing: 16) {
            Text(name)
            Spacer()
            Text(value).lineLimit(1)
        }
        .font(OL.text(14))
        .padding(.top, 12)
    }
}

private struct Tile: View {
    let value: String
    let name: String

    var body: some View {
        StatCard { BigNumber(value: value, name: name) }
    }
}

private let twoColumns = [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)]

// MARK: - Overview

private struct StatsOverview: View {
    let data: StatsData

    var body: some View {
        VStack(spacing: 8) {
            StatCard {
                HStack(alignment: .bottom) {
                    BigNumber(value: StatsData.number(data.streak), name: "Day Streak", size: 64)
                    Spacer()
                    VStack(alignment: .trailing, spacing: 4) {
                        Text(StatsData.number(data.longestStreak)).font(OL.display(32))
                        Text("Longest Streak").font(OL.text(14))
                    }
                }
                DayDots(written: data.written)
                    .padding(.top, 20)
                Hairline().padding(.top, 16)
                Pair(name: "Days Logged", value: StatsData.number(data.daysLogged))
                if let first = data.firstEntry {
                    Pair(name: "First Entry", value: StatsData.fullDate.string(from: first))
                }
            }

            LazyVGrid(columns: twoColumns, spacing: 8) {
                Tile(value: StatsData.number(data.entries), name: "Entries")
                Tile(value: StatsData.number(data.photos), name: "Photos")
            }

            StatCard {
                BigNumber(value: StatsData.number(data.words), name: "Words")
                if data.months.contains(where: { $0.words > 0 }) {
                    MonthBars(months: data.months)
                        .padding(.top, 8)
                    Hairline().padding(.top, 16)
                    if let best = data.months.max(by: { $0.words < $1.words }) {
                        Pair(name: "Most Words", value: StatsData.monthName.string(from: best.start))
                    }
                }
                if let longest = data.longestEntry {
                    Pair(name: "Longest Entry", value: "\(SavedDayCard.wordLabel(longest.words)) · \(OLDate.shortDay.string(from: longest.date))")
                }
                if let time = data.usualTime {
                    Pair(name: "Usual Time", value: time)
                }
            }

            LazyVGrid(columns: twoColumns, spacing: 8) {
                Tile(value: data.journaled, name: "Journaled")
                Tile(value: StatsData.number(data.reread), name: "Times Reread")
            }

            StatCard {
                BigNumber(value: StatsData.size(data.photoBytes + data.entryBytes), name: "Your Data")
                DataBar(photos: data.photoBytes, entries: data.entryBytes)
                    .padding(.top, 16)
                Pair(name: "Photos", value: StatsData.size(data.photoBytes))
                Pair(name: "Entries", value: StatsData.size(data.entryBytes))
            }
        }
        .padding(.top, 12)
    }
}

/// The last fifteen weeks, a column a week from Monday down: a full dot for a day with an
/// entry, a faint one for a day without. The months run along the foot.
private struct DayDots: View {
    let written: Set<Date>

    @Environment(\.look) private var look

    private static let weeks = 15
    private static let monthLetters: DateFormatter = {
        let f = DateFormatter()
        f.setLocalizedDateFormatFromTemplate("MMM")
        return f
    }()

    var body: some View {
        let cal = Calendar.current
        let today = cal.startOfDay(for: .now)
        // Monday of this week, then back fourteen more.
        let weekday = (cal.component(.weekday, from: today) + 5) % 7
        let thisMonday = cal.date(byAdding: .day, value: -weekday, to: today) ?? today
        let starts = (0..<Self.weeks).reversed().compactMap { cal.date(byAdding: .day, value: -7 * $0, to: thisMonday) }

        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .top, spacing: 0) {
                ForEach(Array(starts.enumerated()), id: \.offset) { index, monday in
                    VStack(spacing: 6) {
                        ForEach(0..<7, id: \.self) { offset in
                            let date = cal.date(byAdding: .day, value: offset, to: monday) ?? monday
                            Circle()
                                .fill(look.backdrop.ink.opacity(date > today ? 0 : (written.contains(date) ? 1 : 0.14)))
                                .frame(width: 16, height: 16)
                        }
                    }
                    if index < starts.count - 1 { Spacer(minLength: 0) }
                }
            }
            .accessibilityElement()
            .accessibilityLabel("Days logged over the last fifteen weeks")

            // A month's name under the first week that starts in it.
            HStack(spacing: 0) {
                ForEach(Array(starts.enumerated()), id: \.offset) { index, monday in
                    let isFirst = index == 0 || cal.component(.month, from: monday) != cal.component(.month, from: starts[index - 1])
                    Color.clear
                        .frame(width: 16, height: 17)
                        .overlay(alignment: index == starts.count - 1 ? .trailing : .leading) {
                            if isFirst {
                                Text(Self.monthLetters.string(from: monday))
                                    .font(OL.text(14))
                                    .fixedSize()
                                    .opacity(showsLabel(index, starts, cal) ? 1 : 0)
                            }
                        }
                    if index < starts.count - 1 { Spacer(minLength: 0) }
                }
            }
            .accessibilityHidden(true)
        }
    }

    /// A label needs two clear weeks after it before the next, or the names would touch.
    private func showsLabel(_ index: Int, _ starts: [Date], _ cal: Calendar) -> Bool {
        let month = cal.component(.month, from: starts[index])
        let next = starts.indices.first { $0 > index && cal.component(.month, from: starts[$0]) != month }
        guard let next else { return true }
        return next - index >= 2
    }
}

/// A bar for each month's words, the tallest marked with its count, each over the first
/// letter of its month.
private struct MonthBars: View {
    let months: [(start: Date, words: Int)]

    @Environment(\.look) private var look

    private static let letter: DateFormatter = {
        let f = DateFormatter()
        f.setLocalizedDateFormatFromTemplate("MMMMM")
        return f
    }()

    var body: some View {
        let top = max(months.map(\.words).max() ?? 1, 1)
        let best = months.firstIndex { $0.words == top }
        HStack(alignment: .bottom, spacing: 8) {
            ForEach(Array(months.enumerated()), id: \.offset) { index, month in
                VStack(spacing: 8) {
                    if index == best {
                        Text(StatsData.number(month.words))
                            .font(OL.text(14))
                            .fixedSize()
                            .frame(maxWidth: .infinity, alignment: index > months.count / 2 ? .trailing : .leading)
                            .padding(.bottom, -2)
                    }
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .fill(look.backdrop.ink.opacity(index == best ? 1 : 0.35))
                        .frame(height: max(96 * CGFloat(month.words) / CGFloat(top), 4))
                    Text(Self.letter.string(from: month.start))
                        .font(OL.text(14))
                }
                .frame(maxWidth: .infinity)
            }
        }
        .frame(height: 150, alignment: .bottom)
        .accessibilityElement()
        .accessibilityLabel("Words written each month")
    }
}

/// Photos against writing, as one bar. Writing is always a sliver, so it never drops
/// below a dot.
private struct DataBar: View {
    let photos: Int
    let entries: Int

    @Environment(\.look) private var look

    var body: some View {
        GeometryReader { geo in
            let total = max(CGFloat(photos + entries), 1)
            let small = max((geo.size.width - 3) * CGFloat(entries) / total, 10)
            HStack(spacing: 3) {
                Capsule().fill(look.backdrop.ink).frame(width: photos > 0 ? max(geo.size.width - 3 - small, 10) : 0)
                Capsule().fill(look.backdrop.ink.opacity(0.35))
            }
        }
        .frame(height: 10)
        .accessibilityHidden(true)
    }
}

// MARK: - Tiles

private struct StatsTiles: View {
    let data: StatsData

    var body: some View {
        VStack(spacing: 8) {
            StatCard {
                BigNumber(value: StatsData.size(data.photoBytes + data.entryBytes), name: "Your Data")
                Text("Photos \(StatsData.size(data.photoBytes)) · Entries \(StatsData.size(data.entryBytes))")
                    .font(OL.text(14))
                    .padding(.top, 12)
            }
            LazyVGrid(columns: twoColumns, spacing: 8) {
                Tile(value: StatsData.number(data.streak), name: "Day Streak")
                Tile(value: StatsData.number(data.longestStreak), name: "Longest Streak")
                Tile(value: StatsData.number(data.daysLogged), name: "Days Logged")
                Tile(value: StatsData.number(data.entries), name: "Entries")
                Tile(value: StatsData.number(data.words), name: "Words")
                Tile(value: StatsData.number(data.photos), name: "Photos")
                Tile(value: data.journaled, name: "Journaled")
                Tile(value: StatsData.number(data.reread), name: "Times Reread")
            }
        }
        .padding(.top, 12)
    }
}

// MARK: - List

private struct StatsList: View {
    let data: StatsData

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            section("Your Data")
            row("Photos", StatsData.size(data.photoBytes))
            row("Entries", StatsData.size(data.entryBytes))
            row("Total", StatsData.size(data.photoBytes + data.entryBytes))
            section("Days")
            row("Streak", StatsData.days(data.streak))
            row("Longest Streak", StatsData.days(data.longestStreak))
            row("Days Logged", StatsData.number(data.daysLogged))
            section("Writing")
            row("Entries", StatsData.number(data.entries))
            row("Words", StatsData.number(data.words))
            row("Photos", StatsData.number(data.photos))
            row("Time Journaled", data.journaled)
            row("Times Reread", StatsData.number(data.reread))
        }
    }

    private func section(_ name: String) -> some View {
        Text(name)
            .font(OL.text(14))
            .padding(.top, name == "Your Data" ? 12 : 24)
            .padding(.bottom, 6)
    }

    private func row(_ name: String, _ value: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 16) {
            Text(name)
            Spacer()
            Text(value).lineLimit(1)
        }
        .font(OL.display(20))
        .padding(.vertical, 12)
        .overlay(alignment: .bottom) { Hairline() }
    }
}
