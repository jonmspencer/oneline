import SwiftUI

/// A person or a tag, as the page that lists every entry naming it.
struct Topic: Identifiable, Equatable {
    let kind: Mentions.Kind
    let name: String
    var id: String { kind.rawValue + name.lowercased() }
}

/// Search, straight on the background. Before anything is typed it is a way in: the
/// people and tags in the journal, and a few other cuts. Typing, or picking one, lists
/// the entries that match, which can then be narrowed by person, tag, photos and dates.
struct SearchView: View {
    enum Span: String, CaseIterable {
        case month = "This Month", year = "This Year", onThisDay = "On This Day"
    }

    let days: [Day]
    let onBack: () -> Void
    let onOpen: (Day) -> Void

    @Environment(\.look) private var look
    @Environment(People.self) private var people
    /// `-searchFor rain` is a screenshot hook.
    @State private var query = Preferences.launchValue(after: "-searchFor") ?? ""
    @State private var person: String?
    @State private var tag: String?
    @State private var withPhotos = false
    @State private var prompted = false
    @State private var span: Span?
    @FocusState private var typing: Bool

    private var word: String { query.trimmingCharacters(in: .whitespaces) }
    private var searching: Bool { !word.isEmpty || person != nil || tag != nil || withPhotos || prompted || span != nil }

    private var results: [Day] {
        let cal = Calendar.current
        let now = Date.now
        return days.filter { day in
            guard !day.isEmpty else { return false }
            if !word.isEmpty, !Mentions.parts(of: day).contains(where: { Self.holds($0, word) }) { return false }
            if let person, !Mentions.has(.person, person.lowercased(), in: day) { return false }
            if let tag, !Mentions.has(.tag, tag.lowercased(), in: day) { return false }
            if withPhotos, day.sortedPhotos.isEmpty { return false }
            if prompted, day.prompt == nil, !day.sortedBlocks.contains(where: { $0.prompt != nil }) { return false }
            switch span {
            case .month: if !cal.isDate(day.date, equalTo: now, toGranularity: .month) { return false }
            case .year: if !cal.isDate(day.date, equalTo: now, toGranularity: .year) { return false }
            case .onThisDay:
                let a = cal.dateComponents([.month, .day], from: day.date), b = cal.dateComponents([.month, .day], from: now)
                if a.month != b.month || a.day != b.day { return false }
            case nil: break
            }
            return true
        }
    }

    private static func holds(_ text: String, _ word: String) -> Bool {
        text.range(of: word, options: [.caseInsensitive, .diacriticInsensitive]) != nil
    }

    var body: some View {
        let everyone = Mentions.all(.person, in: days)
        let tags = Mentions.all(.tag, in: days)
        PlacePage {
            BackButton(plate: look.dateEntry, action: onBack)
            field
        } title: {
            EmptyView()
        } content: { _ in
            VStack(alignment: .leading, spacing: 0) {
                if searching {
                    filters(everyone: everyone, tags: tags)
                    let found = results
                    Text(found.count == 1 ? "1 entry" : "\(StatsData.number(found.count)) entries")
                        .font(OL.text(14))
                        .padding(.top, 24)
                    EntryList(days: found, match: word, line: { day in
                        word.isEmpty ? "" : Mentions.line(of: day) { Self.holds($0, word) }
                    }, onOpen: onOpen)
                    .padding(.top, -4)
                } else {
                    browse(everyone: everyone, tags: tags)
                }
            }
        }
    }

    // MARK: - The field

    private var field: some View {
        HStack(spacing: 8) {
            Image("icon-search")
                .resizable()
                .frame(width: 20, height: 20)
            TextField("", text: $query, prompt: Text("Search").foregroundStyle(look.backdrop.ink.opacity(0.6)))
                .font(OL.display(20))
                .focused($typing)
                .submitLabel(.search)
                .autocorrectionDisabled()
                .tint(look.backdrop.ink)
            if !query.isEmpty {
                Button { query = "" } label: {
                    Image("icon-x")
                        .resizable()
                        .frame(width: 20, height: 20)
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Clear")
            }
        }
        .foregroundStyle(look.backdrop.ink)
        .padding(.leading, 14)
        .padding(.trailing, query.isEmpty ? 14 : 2)
        .frame(height: OL.Metrics.circleButton)
        .background { Plated(plate: look.dateEntry, shape: Capsule()) }
        .contentShape(Capsule())
        .onTapGesture { typing = true }
    }

    // MARK: - Before a search

    @ViewBuilder
    private func browse(everyone: [Mentions.Count], tags: [Mentions.Count]) -> some View {
        if !everyone.isEmpty {
            heading("People", top: 16)
            Flow(spacing: 12) {
                    ForEach(everyone) { one in
                        let who = people.person(one.name)
                        Button { person = one.name } label: {
                            VStack(spacing: 8) {
                                PersonFace(person: who, size: 60, fill: .clear, ink: look.backdrop.ink)
                                    .background { Plated(plate: look.dateEntry, shape: Circle()) }
                                Text(one.name)
                                    .font(OL.text(14))
                                    .lineLimit(1)
                            }
                            .frame(minWidth: 60)
                        }
                        .buttonStyle(.plain)
                    }
            }
            .padding(.top, 12)
        }
        if !tags.isEmpty {
            heading("Tags", top: 32)
            Flow(spacing: 8) {
                ForEach(tags) { one in
                    Button { tag = one.name } label: { Chip(title: "#" + one.name) }
                        .buttonStyle(.plain)
                }
            }
            .padding(.top, 12)
        }
        heading("More", top: everyone.isEmpty && tags.isEmpty ? 16 : 32)
        Flow(spacing: 8) {
            Button { withPhotos = true } label: { Chip(title: "Photos") }.buttonStyle(.plain)
            Button { prompted = true } label: { Chip(title: "Prompted") }.buttonStyle(.plain)
            Button { span = .onThisDay } label: { Chip(title: "On This Day") }.buttonStyle(.plain)
        }
        .padding(.top, 12)
    }

    private func heading(_ name: String, top: CGFloat) -> some View {
        Text(name)
            .font(OL.text(14))
            .padding(.top, top)
    }

    // MARK: - Narrowing a search

    private func filters(everyone: [Mentions.Count], tags: [Mentions.Count]) -> some View {
        // The filters wrap onto a second row when they do not fit: none is ever cut at an edge.
        Flow(spacing: 6) {
                // A filter that is on names what it is set to; a tap takes it off again.
                if let person {
                    Button { self.person = nil } label: {
                        // On the filled chip, the face takes the chip's own two colours, turned round.
                        Chip(title: person, on: true) { PersonFace(person: people.person(person), fill: look.onDateSelected, ink: look.dateSelected.tint) }
                    }
                    .buttonStyle(.plain)
                } else if !everyone.isEmpty {
                    Menu {
                        ForEach(everyone) { one in Button(one.name) { person = one.name } }
                    } label: { Chip(title: "People") }
                    // Keeps the chip as its label on a Mac, where a menu would otherwise draw its own button.
                    .buttonStyle(.plain)
                }
                if let tag {
                    Button { self.tag = nil } label: { Chip(title: "#" + tag, on: true) }
                        .buttonStyle(.plain)
                } else if !tags.isEmpty {
                    Menu {
                        ForEach(tags) { one in Button("#" + one.name) { tag = one.name } }
                    } label: { Chip(title: "Tags") }
                    // Keeps the chip as its label on a Mac, where a menu would otherwise draw its own button.
                    .buttonStyle(.plain)
                }
                Button { withPhotos.toggle() } label: { Chip(title: "Photos", on: withPhotos) }
                    .buttonStyle(.plain)
                if prompted {
                    Button { prompted = false } label: { Chip(title: "Prompted", on: true) }
                        .buttonStyle(.plain)
                }
                if let span {
                    Button { self.span = nil } label: { Chip(title: span.rawValue, on: true) }
                        .buttonStyle(.plain)
                } else {
                    Menu {
                        ForEach(Span.allCases, id: \.self) { one in Button(one.rawValue) { span = one } }
                    } label: { Chip(title: "Dates") }
                    // Keeps the chip as its label on a Mac, where a menu would otherwise draw its own button.
                    .buttonStyle(.plain)
                }
        }
        .padding(.top, 4)
        .sensoryFeedback(OL.Haptics.level1, trigger: [person ?? "", tag ?? "", span?.rawValue ?? "", withPhotos.description, prompted.description])
    }
}

/// Every entry that names one person or carries one tag, opened from an underlined name
/// in an entry or from Search.
struct TopicView: View {
    let topic: Topic
    let days: [Day]
    let onBack: () -> Void
    let onOpen: (Day) -> Void

    @Environment(\.look) private var look
    @Environment(People.self) private var people

    private var key: String { topic.name.lowercased() }
    private var found: [Day] { days.filter { !$0.isEmpty && Mentions.has(topic.kind, key, in: $0) } }

    var body: some View {
        let entries = found
        let count = entries.count == 1 ? "1 entry" : "\(StatsData.number(entries.count)) entries"
        PlacePage {
            BackButton(plate: look.dateEntry, action: onBack)
            Spacer()
        } title: {
            Group {
                if topic.kind == .person {
                    let who = people.person(topic.name)
                    HStack(spacing: 16) {
                        PersonTile(person: who)
                        VStack(alignment: .leading, spacing: 8) {
                            Text(who.name).font(OL.display(32))
                            Text(count).font(OL.text(14))
                        }
                    }
                } else {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("#" + topic.name).font(OL.display(32))
                        Text(count).font(OL.text(14))
                    }
                }
            }
            .padding(.top, 20)
        } content: { _ in
            EntryList(days: entries, line: { day in
                Mentions.line(of: day) { text in Mentions.tokens(in: text).contains { $0.kind == topic.kind && $0.key == key } }
            }, onOpen: onOpen)
            .padding(.top, -12)
        }
    }
}

/// Lays chips out in rows, wrapping to the next when one is full.
struct Flow: Layout {
    var spacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? .infinity
        let rows = arrange(subviews, in: width)
        return CGSize(width: proposal.width ?? rows.map(\.width).max() ?? 0, height: rows.last.map { $0.y + $0.height } ?? 0)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for row in arrange(subviews, in: bounds.width) {
            for item in row.items {
                subviews[item.index].place(at: CGPoint(x: bounds.minX + item.x, y: bounds.minY + row.y), proposal: .unspecified)
            }
        }
    }

    private struct Row {
        var items: [(index: Int, x: CGFloat)] = []
        var y: CGFloat = 0
        var width: CGFloat = 0
        var height: CGFloat = 0
    }

    private func arrange(_ subviews: Subviews, in width: CGFloat) -> [Row] {
        var rows = [Row()]
        for index in subviews.indices {
            let size = subviews[index].sizeThatFits(.unspecified)
            var row = rows[rows.count - 1]
            let x = row.items.isEmpty ? 0 : row.width + spacing
            if !row.items.isEmpty, x + size.width > width {
                rows.append(Row(items: [(index, 0)], y: row.y + row.height + spacing, width: size.width, height: size.height))
                continue
            }
            row.items.append((index, x))
            row.width = x + size.width
            row.height = max(row.height, size.height)
            rows[rows.count - 1] = row
        }
        return rows
    }
}
