import SwiftUI

/// Home's third column on a wide window: the journal's numbers as small tiles, the entry
/// written on this day in an earlier year, and the newest photos. Each tile opens the
/// place its number comes from. There is no streak here: Home's pill already holds it.
struct HomeSideColumn: View {
    enum Target { case entries, gallery, stats }

    let days: [Day]
    let today: Date
    let width: CGFloat
    let onOpen: (Day) -> Void
    let onPhoto: (DayPhoto, Day) -> Void
    let onPlace: (Target) -> Void

    @Environment(\.look) private var look

    var body: some View {
        let data = StatsData(days: days, today: today)
        VStack(alignment: .leading, spacing: 0) {
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
                tile(.entries) { BigNumber(value: StatsData.number(data.entries), name: "Entries") }
                tile(.gallery) { BigNumber(value: StatsData.number(data.photos), name: "Photos") }
                tile(.stats) {
                    BigNumber(value: StatsData.number(data.words), name: "Words")
                    MiniMonthBars(months: data.months)
                        .padding(.top, 12)
                }
                tile(.stats) {
                    BigNumber(value: StatsData.size(data.photoBytes + data.entryBytes), name: "Your Data")
                    DataBar(photos: data.photoBytes, entries: data.entryBytes)
                        // The bar is shorter than the month bars beside it; both tiles end level.
                        .padding(.top, 26)
                }
                tile(.stats) { BigNumber(value: data.journaled, name: "Journaled") }
                tile(.stats) { BigNumber(value: StatsData.number(data.reread), name: "Times Reread") }
            }

            if let past = onThisDay {
                section("On This Day")
                EntryRow(day: past, top: true) { onOpen(past) }
                    .padding(.top, -6)
            }

            let shots = recentPhotos
            if !shots.isEmpty {
                section("Photos", ruled: onThisDay == nil)
                PhotoRows(photos: shots.map(\.photo), width: width) { photo in
                    if let hit = shots.first(where: { $0.photo.id == photo.id }) { onPhoto(photo, hit.day) }
                }
                .padding(.top, 12)
            }
        }
        .frame(width: width, alignment: .leading)
        .foregroundStyle(look.backdrop.ink)
    }

    private func tile<Content: View>(_ target: Target, @ViewBuilder content: @escaping () -> Content) -> some View {
        Button { onPlace(target) } label: {
            StatCard(content: content)
                .frame(maxHeight: .infinity, alignment: .top)
                .hoverLift(RoundedRectangle(cornerRadius: 24, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    /// A 14pt heading, under a hairline when it starts a new part of the column.
    private func section(_ name: String, ruled: Bool = true) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            if ruled {
                Rectangle().fill(look.backdrop.ink.opacity(0.2)).frame(height: 1)
            }
            Text(name).font(OL.text(14))
        }
        .padding(.top, 28)
    }

    /// The newest entry written on today's date in an earlier year.
    private var onThisDay: Day? {
        let cal = Calendar.current
        let now = cal.dateComponents([.month, .day], from: today)
        return days
            .filter { !$0.isEmpty && $0.date < today }
            .filter { let c = cal.dateComponents([.month, .day], from: $0.date); return c.month == now.month && c.day == now.day }
            .max { $0.date < $1.date }
    }

    /// The seven newest photos, each with its day.
    private var recentPhotos: [(photo: DayPhoto, day: Day)] {
        var found: [(DayPhoto, Day)] = []
        for day in days.sorted(by: { $0.date > $1.date }) {
            for photo in day.sortedPhotos {
                found.append((photo, day))
                if found.count == 7 { return found.map { (photo: $0.0, day: $0.1) } }
            }
        }
        return found.map { (photo: $0.0, day: $0.1) }
    }
}

/// Words written each month as small bars, the best month at full strength: the Stats
/// page's chart at tile size, without its letters.
struct MiniMonthBars: View {
    let months: [(start: Date, words: Int)]

    @Environment(\.look) private var look

    var body: some View {
        let top = max(months.map(\.words).max() ?? 1, 1)
        let best = months.firstIndex { $0.words == top }
        HStack(alignment: .bottom, spacing: 3) {
            ForEach(Array(months.enumerated()), id: \.offset) { index, month in
                RoundedRectangle(cornerRadius: 3, style: .continuous)
                    .fill(look.backdrop.ink.opacity(index == best ? 1 : 0.35))
                    .frame(height: max(24 * CGFloat(month.words) / CGFloat(top), 3))
                    .frame(maxWidth: .infinity)
            }
        }
        .frame(height: 24, alignment: .bottom)
        .accessibilityElement()
        .accessibilityLabel("Words written each month")
    }
}

/// Photos in justified rows, each whole and in its own shape, as the gallery's mosaic lays them.
struct PhotoRows: View {
    let photos: [DayPhoto]
    let width: CGFloat
    var target: CGFloat = 90
    var gap: CGFloat = 4
    let onOpen: (DayPhoto) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: gap) {
            ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                HStack(spacing: gap) {
                    ForEach(row.items, id: \.photo.id) { item in
                        Button { onOpen(item.photo) } label: {
                            GalleryImage(photo: item.photo)
                                .frame(width: item.width, height: row.height)
                                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                                .hoverLift(RoundedRectangle(cornerRadius: 12, style: .continuous))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    private struct Row {
        var items: [(photo: DayPhoto, width: CGFloat)]
        var height: CGFloat
    }

    /// A row closes once its photos at the target height fill the width; it is then fitted
    /// to the width exactly. A last row that falls short keeps the target height.
    private var rows: [Row] {
        var out: [Row] = []
        var run: [(DayPhoto, CGFloat)] = []
        func close(_ fit: Bool) {
            guard !run.isEmpty else { return }
            let ratios = run.map(\.1).reduce(0, +)
            let height = fit ? (width - gap * CGFloat(run.count - 1)) / ratios : target
            out.append(Row(items: run.map { (photo: $0.0, width: height * $0.1) }, height: height))
            run = []
        }
        for photo in photos {
            run.append((photo, PhotoShape.ratio(of: photo)))
            if run.map(\.1).reduce(0, +) * target + gap * CGFloat(run.count - 1) >= width { close(true) }
        }
        close(false)
        return out
    }
}
