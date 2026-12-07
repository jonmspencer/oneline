import SwiftUI

/// The drawer at the left of a wide window: the places first, with nothing above them;
/// then the people and tags written about most recently, two lines of each at most, each
/// with an arrow to the rest; and at the foot Your Data, Appearance and the account.
/// Narrow, it is icons only, each named when the pointer rests on it.
struct Sidebar<ID: Hashable>: View {
    enum Setting { case data, appearance, account }

    let items: [FloatingItem<ID>]
    @Binding var selection: ID
    /// Nothing is selected while a person's or a tag's page is up.
    var selected = true
    let wide: Wide
    let days: [Day]
    /// The profile's name and picture, when there is one.
    var name = ""
    var photo: Data?
    let onTopic: (Topic) -> Void
    /// The arrow beside People or Tags: everything, on Search.
    let onAll: () -> Void
    let onSetting: (Setting) -> Void

    @Environment(\.look) private var look
    @Environment(People.self) private var people

    private var icons: Bool { wide.iconsOnly }

    var body: some View {
        // In a short window the people and tags give up their room first; shorter still,
        // the places and the settings scroll. Nothing is ever cut at the foot.
        ViewThatFits(in: .vertical) {
            rows(recents: true)
            rows(recents: false)
            ScrollView { rows(recents: false, fills: false) }
                .scrollIndicators(.hidden)
        }
        .padding(.horizontal, icons ? 14 : 12)
        .padding(.vertical, 12)
        .frame(width: wide.sidebarWidth, alignment: .leading)
        .frame(maxHeight: .infinity, alignment: .top)
        .background { Plated(plate: look.dateEntry, shape: RoundedRectangle(cornerRadius: 24, style: .continuous)) }
        .padding(Wide.gutter)
        .foregroundStyle(look.backdrop.ink)
    }

    private func rows(recents shown: Bool, fills: Bool = true) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            ForEach(items) { item in
                row(item.title, icon: item.icon, on: selected && item.id == selection) { selection = item.id }
            }

            if !icons, shown { recents }

            if fills { Spacer(minLength: 12) } else { Color.clear.frame(height: 12) }

            rule.padding(.bottom, 8)
            row("Your Data", icon: "icon-cloud") { onSetting(.data) }
            row("Appearance", icon: "icon-sun") { onSetting(.appearance) }
            account
        }
    }

    private var rule: some View {
        Rectangle()
            .fill(look.backdrop.ink.opacity(0.2))
            .frame(height: 1)
            .padding(.horizontal, icons ? 0 : 10)
    }

    // MARK: - Rows

    /// A place or a setting: icon and name in a pill, filled when it is where you are.
    private func row(_ title: String, icon: String, on: Bool = false, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            label(title, on: on) {
                Image(icon)
                    .resizable()
                    .frame(width: OL.Metrics.iconSize, height: OL.Metrics.iconSize)
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
        .help(title)
    }

    private func label<Lead: View>(_ title: String, on: Bool, @ViewBuilder lead: () -> Lead) -> some View {
        HStack(spacing: 6) {
            lead()
            if !icons {
                Text(title)
                    .font(OL.text(16))
                    .lineLimit(1)
            }
        }
        .foregroundStyle(on ? look.onDateSelected : look.backdrop.ink)
        .padding(.leading, icons ? 0 : 10)
        .padding(.trailing, icons ? 0 : 14)
        .frame(maxWidth: icons ? nil : .infinity, alignment: .leading)
        .frame(width: icons ? OL.Metrics.circleButton : nil, height: icons ? OL.Metrics.circleButton : 40)
        .background { if on { Plated(plate: look.dateSelected, shape: Capsule()) } }
        .contentShape(Capsule())
        .hoverLift(Capsule())
    }

    /// Signed in, or with a name: the picture and the name, opening Profile. Otherwise Sign In.
    @ViewBuilder
    private var account: some View {
        let known = !name.isEmpty || photo != nil
        Button { onSetting(.account) } label: {
            label(known ? (name.isEmpty ? "Profile" : name) : "Sign In", on: false) {
                if let photo, let image = UIImage(data: photo) {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFill()
                        .frame(width: OL.Metrics.iconSize, height: OL.Metrics.iconSize)
                        .clipShape(Circle())
                } else {
                    Image(known ? "icon-user" : "icon-log-in")
                        .resizable()
                        .frame(width: OL.Metrics.iconSize, height: OL.Metrics.iconSize)
                }
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(known ? "Profile" : "Sign In")
        .help(known ? "Profile" : "Sign In")
    }

    // MARK: - People and tags

    /// Named most recently first. Hidden until there is one.
    @ViewBuilder
    private var recents: some View {
        let persons = Self.recent(.person, in: days)
        let tags = Self.recent(.tag, in: days)
        if !persons.isEmpty || !tags.isEmpty {
            rule.padding(.top, 12)
        }
        if !persons.isEmpty {
            heading("People")
            TwoLines(spacing: 6) {
                ForEach(persons) { one in
                    Button { onTopic(Topic(kind: .person, name: one.name)) } label: {
                        Chip(title: one.name) { PersonFace(person: people.person(one.name), fill: look.backdrop.ink, ink: look.onDateSelected) }
                            .hoverLift(Capsule())
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 6)
        }
        if !tags.isEmpty {
            heading("Tags")
            TwoLines(spacing: 6) {
                ForEach(tags) { one in
                    Button { onTopic(Topic(kind: .tag, name: one.name)) } label: {
                        Chip(title: "#" + one.name).hoverLift(Capsule())
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 6)
        }
    }

    private func heading(_ name: String) -> some View {
        HStack {
            Text(name).font(OL.text(14))
            Spacer()
            Button(action: onAll) {
                Image("icon-arrow-right")
                    .resizable()
                    .frame(width: 20, height: 20)
                    .frame(width: 28, height: 28)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("All \(name)")
            .help("All \(name)")
        }
        .padding(.horizontal, 10)
        .padding(.top, 12)
        .padding(.bottom, 2)
    }

    /// The people or tags of the newest entries first, eight at most (two lines hold fewer).
    private static func recent(_ kind: Mentions.Kind, in days: [Day]) -> [Mentions.Count] {
        let all = Dictionary(uniqueKeysWithValues: Mentions.all(kind, in: days).map { ($0.key, $0) })
        var seen = Set<String>()
        var found: [Mentions.Count] = []
        for day in days.sorted(by: { $0.date > $1.date }) where !day.isEmpty {
            for part in Mentions.parts(of: day) {
                for token in Mentions.tokens(in: part) where token.kind == kind && seen.insert(token.key).inserted {
                    if let one = all[token.key] { found.append(one) }
                }
            }
            if found.count >= 8 { break }
        }
        return Array(found.prefix(8))
    }
}

/// Lays chips out in rows, two at most. A chip that would start a third row, or would be
/// cut at the edge, is left out whole: none is ever shown in part.
struct TwoLines: Layout {
    var spacing: CGFloat = 6
    var rows = 2

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let placed = arrange(subviews, in: proposal.width ?? .infinity)
        let height = placed.compactMap { $0 }.map { $0.maxY }.max() ?? 0
        return CGSize(width: proposal.width ?? 0, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for (index, frame) in arrange(subviews, in: bounds.width).enumerated() {
            if let frame {
                subviews[index].place(at: CGPoint(x: bounds.minX + frame.minX, y: bounds.minY + frame.minY), proposal: .unspecified)
            } else {
                // Left out: nowhere it can be seen or clicked.
                subviews[index].place(at: CGPoint(x: -10_000, y: -10_000), proposal: ProposedViewSize(width: 0, height: 0))
            }
        }
    }

    private func arrange(_ subviews: Subviews, in width: CGFloat) -> [CGRect?] {
        var frames: [CGRect?] = []
        var x: CGFloat = 0, y: CGFloat = 0, row = 0, rowHeight: CGFloat = 0
        var full = false
        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if full || size.width > width { frames.append(nil); continue }
            if x > 0, x + size.width > width {
                row += 1
                if row >= rows { full = true; frames.append(nil); continue }
                x = 0
                y += rowHeight + spacing
                rowHeight = 0
            }
            frames.append(CGRect(origin: CGPoint(x: x, y: y), size: size))
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }
        return frames
    }
}
