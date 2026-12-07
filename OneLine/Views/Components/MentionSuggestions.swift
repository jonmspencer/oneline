import SwiftData
import SwiftUI

/// What is offered above the keyboard while a `#tag` or an `@person` is being typed: the
/// tags already in the journal, or the people already named and the contacts that match.
/// A tap finishes the word. Before contacts have been asked for, the first pill asks.
struct MentionSuggestions: View {
    let bridge: MentionBridge

    @Environment(People.self) private var people
    @Query private var days: [Day]

    private var tags: [String] {
        guard let typing = bridge.typing, typing.kind == .tag else { return [] }
        let partial = typing.partial.lowercased()
        return Mentions.all(.tag, in: days)
            .filter { $0.key.hasPrefix(partial) && $0.key != partial }
            .prefix(8).map(\.name)
    }

    private var persons: [People.Person] {
        guard let typing = bridge.typing, typing.kind == .person else { return [] }
        let partial = typing.partial.lowercased()
        // People already in the journal first, then contacts not yet among them.
        var found = Mentions.all(.person, in: days)
            .filter { $0.key.hasPrefix(partial) && $0.key != partial }
            .prefix(6).map { people.person($0.name) }
        for contact in people.contacts(matching: typing.partial) where !found.contains(where: { $0.id == contact.id || ($0.contactID != nil && $0.contactID == contact.contactID) }) {
            found.append(contact)
        }
        return Array(found.prefix(8))
    }

    private var asksForContacts: Bool { bridge.typing?.kind == .person && people.canAsk }

    var body: some View {
        let tags = tags, persons = persons
        if asksForContacts || !tags.isEmpty || !persons.isEmpty {
            FadingRow(inset: OL.Metrics.sheetPadding) {
                HStack(spacing: 8) {
                    if asksForContacts {
                        PillButton(title: "Connect Contacts", icon: "icon-user") {
                            Task { await people.connect() }
                        }
                    }
                    ForEach(tags, id: \.self) { tag in
                        Button { bridge.pick(.tag, tag) } label: { GhostChip(title: "#" + tag) }
                            .buttonStyle(PressScaleStyle())
                    }
                    ForEach(persons) { person in
                        Button {
                            people.remember(person)
                            bridge.pick(.person, person.handle)
                        } label: {
                            GhostChip(title: person.name) { PersonFace(person: person) }
                        }
                        .buttonStyle(PressScaleStyle())
                    }
                }
            }
            .padding(.top, 8)
            .transition(.opacity)
        }
    }
}

/// The quiet pill without an icon: a suggestion. A person's has their picture where the
/// icon would be.
struct GhostChip<Lead: View>: View {
    let title: String
    @ViewBuilder var lead: () -> Lead

    @Environment(\.surface) private var surface

    var body: some View {
        HStack(spacing: 8) {
            lead()
            Text(title)
                .font(OL.text(16))
                .lineLimit(1)
        }
        .foregroundStyle(surface.ink)
        .padding(.leading, Lead.self == EmptyView.self ? 16 : 10)
        .padding(.trailing, 16)
        .frame(height: 40)
        .background { Plated(plate: surface.ghost, shape: Capsule()) }
        .contentShape(Capsule())
    }
}

extension GhostChip where Lead == EmptyView {
    init(title: String) {
        self.init(title: title) { EmptyView() }
    }
}
