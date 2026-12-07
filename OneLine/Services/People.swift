import Contacts
import Observation
import SwiftUI

/// The people named in entries, and the phone's contacts behind them. An entry holds only
/// "@Priya"; which contact that is (for the full name and the picture) is kept on this
/// iPhone, outside the entries.
@Observable
final class People {
    struct Person: Identifiable, Equatable {
        /// What is written after the @: one word.
        let handle: String
        /// The full name, when a contact is behind it. Otherwise the handle.
        let name: String
        var contactID: String?
        var picture: Data?

        var id: String { handle.lowercased() }

        /// One or two letters for the circle when there is no picture.
        var initials: String {
            let words = name.split(separator: " ").prefix(2)
            let letters = words.compactMap(\.first).map(String.init).joined().uppercased()
            return letters.isEmpty ? String(handle.prefix(1)).uppercased() : letters
        }
    }

    private struct Link: Codable {
        var name: String
        var contactID: String?
    }

    private static let key = "people"
    private let store = CNContactStore()
    private var links: [String: Link]
    /// Contact pictures, read once each.
    @ObservationIgnored private var pictures: [String: Data?] = [:]

    private(set) var access: CNAuthorizationStatus

    init() {
        access = CNContactStore.authorizationStatus(for: .contacts)
        links = (UserDefaults.standard.data(forKey: Self.key)).flatMap { try? JSONDecoder().decode([String: Link].self, from: $0) } ?? [:]
    }

    /// The contacts can be read, in whole or in the part the person shared.
    var connected: Bool {
        if access == .authorized { return true }
        if #available(iOS 18.0, *), access == .limited { return true }
        return false
    }

    /// Nothing has been asked yet, so Connect Contacts can still ask.
    var canAsk: Bool { access == .notDetermined }

    @MainActor
    func connect() async {
        _ = try? await store.requestAccess(for: .contacts)
        access = CNContactStore.authorizationStatus(for: .contacts)
    }

    // MARK: - Looking people up

    /// The person an "@handle" stands for.
    func person(_ handle: String) -> Person {
        let link = links[handle.lowercased()]
        var person = Person(handle: handle, name: link?.name ?? handle, contactID: link?.contactID)
        if let id = link?.contactID { person.picture = picture(of: id) }
        return person
    }

    /// Contacts whose name starts with what has been typed.
    func contacts(matching partial: String, limit: Int = 6) -> [Person] {
        guard connected, !partial.isEmpty else { return [] }
        let keys = [CNContactGivenNameKey, CNContactFamilyNameKey, CNContactNicknameKey, CNContactThumbnailImageDataKey, CNContactIdentifierKey] as [CNKeyDescriptor]
        let found = (try? store.unifiedContacts(matching: CNContact.predicateForContacts(matchingName: partial), keysToFetch: keys)) ?? []
        return found.prefix(limit).compactMap { contact in
            let full = [contact.givenName, contact.familyName].filter { !$0.isEmpty }.joined(separator: " ")
            guard !full.isEmpty else { return nil }
            pictures[contact.identifier] = contact.thumbnailImageData
            return Person(handle: handle(for: contact, full: full), name: full, contactID: contact.identifier, picture: contact.thumbnailImageData)
        }
    }

    /// Remembers which contact a handle stands for, once it has been picked.
    func remember(_ person: Person) {
        guard person.contactID != nil else { return }
        links[person.id] = Link(name: person.name, contactID: person.contactID)
        if let data = try? JSONEncoder().encode(links) { UserDefaults.standard.set(data, forKey: Self.key) }
    }

    /// One word for a contact: the first name, or the first name and the surname's initial
    /// when another contact already has that first name here.
    private func handle(for contact: CNContact, full: String) -> String {
        let letters = CharacterSet.letters.union(.decimalDigits)
        func word(_ s: String) -> String { String(s.unicodeScalars.filter(letters.contains)) }
        let given = word(contact.givenName.isEmpty ? full : contact.givenName)
        if let taken = links[given.lowercased()], taken.contactID != contact.identifier {
            return given + word(String(contact.familyName.prefix(1)))
        }
        return given
    }

    private func picture(of id: String) -> Data? {
        if let known = pictures[id] { return known }
        guard connected else { return nil }
        let data = (try? store.unifiedContact(withIdentifier: id, keysToFetch: [CNContactThumbnailImageDataKey as CNKeyDescriptor]))?.thumbnailImageData
        pictures[id] = data
        return data
    }
}

/// A person's picture in a circle, or their initials.
struct PersonFace: View {
    let person: People.Person
    var size: CGFloat = 24
    /// The circle behind the initials, and the initials on it. Left out, they follow the
    /// surface: its ink for the circle, and the opposite for the letters.
    var fill: Color?
    var ink: Color?

    @Environment(\.surface) private var surface

    var body: some View {
        Group {
            if let data = person.picture, let image = UIImage(data: data) {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
            } else {
                Text(person.initials)
                    .font(size > 40 ? OL.display(size / 3) : OL.text(10))
                    .foregroundStyle(ink ?? (surface.isDark ? Color.black : Color.white))
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(fill ?? surface.ink)
            }
        }
        .frame(width: size, height: size)
        .clipShape(Circle())
    }
}

/// A person's picture, or their initials, as the profile picture's tile is drawn: 98pt,
/// corners of 32, in the theme's tile.
struct PersonTile: View {
    let person: People.Person

    @Environment(\.look) private var look
    /// On a wide window the tile without a picture is glass, as Home's is there.
    @Environment(\.wide) private var wide

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 32, style: .continuous)
        Group {
            if let data = person.picture, let image = UIImage(data: data) {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
            } else {
                Text(person.initials)
                    .font(OL.display(32))
                    .foregroundStyle(wide != nil ? look.backdrop.ink : look.onTile)
            }
        }
        .frame(width: 98, height: 98)
        .background { if person.picture == nil { Plated(plate: wide != nil ? look.dateEntry : look.tile, shape: shape) } }
        .clipShape(shape)
    }
}
