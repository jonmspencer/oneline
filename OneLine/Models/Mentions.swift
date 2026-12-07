import SwiftUI
import UIKit

/// Hashtags and people in an entry. Nothing is stored for them: a `#tag` or an `@Name`
/// is found in the words themselves, wherever they are shown or searched.
enum Mentions {
    enum Kind: String { case tag, person }

    struct Token: Equatable {
        let kind: Kind
        /// Without its sign: "coffee", "Priya".
        let name: String
        let range: Range<String.Index>

        /// Tags and people are the same whatever their case.
        var key: String { name.lowercased() }
    }

    /// A `#` or `@` at the start of a word, then letters, digits or underscores.
    private static let pattern = try! NSRegularExpression(pattern: "(?<![\\p{L}\\p{N}_#@])([#@])([\\p{L}\\p{N}_]+)")

    static func tokens(in text: String) -> [Token] {
        let whole = NSRange(text.startIndex..., in: text)
        return pattern.matches(in: text, range: whole).compactMap { match in
            guard let range = Range(match.range, in: text), let sign = Range(match.range(at: 1), in: text), let name = Range(match.range(at: 2), in: text) else { return nil }
            return Token(kind: text[sign] == "#" ? .tag : .person, name: String(text[name]), range: range)
        }
    }

    /// Everything written on a day: the first line, then each later block.
    static func parts(of day: Day) -> [String] {
        ([day.trimmedText] + day.sortedBlocks.map(\.trimmedText)).filter { !$0.isEmpty }
    }

    static func tokens(of day: Day) -> [Token] {
        parts(of: day).flatMap { tokens(in: $0) }
    }

    static func has(_ kind: Kind, _ key: String, in day: Day) -> Bool {
        tokens(of: day).contains { $0.kind == kind && $0.key == key }
    }

    /// The part of the day to show in a list: the first that holds what is being looked
    /// for, or the day's first line.
    static func line(of day: Day, holding test: (String) -> Bool = { _ in false }) -> String {
        let all = parts(of: day)
        return all.first(where: test) ?? all.first ?? ""
    }

    // MARK: - Shown

    static func url(_ kind: Kind, _ name: String) -> URL? {
        var parts = URLComponents()
        parts.scheme = "oneline"
        parts.host = kind.rawValue
        parts.path = "/" + name
        return parts.url
    }

    /// The kind and name a tapped tag or person stands for.
    static func target(of url: URL) -> (kind: Kind, name: String)? {
        guard url.scheme == "oneline", let kind = url.host.flatMap(Kind.init(rawValue:)) else { return nil }
        let name = url.path.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        return name.isEmpty ? nil : (kind, name)
    }

    /// The words with every tag and person underlined. `links` makes each one open its
    /// page. When searching, `match` is what was looked for: it stays in `ink` at full
    /// strength and everything else drops to `rest`.
    static func marked(_ text: String, links: Bool = false, match: String = "", ink: Color? = nil, rest: Double = 0.6) -> AttributedString {
        var out = AttributedString(text)
        let found = match.trimmingCharacters(in: .whitespaces)
        if let ink, !found.isEmpty {
            out.foregroundColor = ink.opacity(rest)
            var from = text.startIndex
            while let hit = text.range(of: found, options: [.caseInsensitive, .diacriticInsensitive], range: from..<text.endIndex) {
                if let range = Range(hit, in: out) { out[range].foregroundColor = ink }
                from = hit.upperBound
            }
        }
        for token in tokens(in: text) {
            guard let range = Range(token.range, in: out) else { continue }
            out[range].underlineStyle = .single
            if links { out[range].link = url(token.kind, token.name) }
        }
        return out
    }

    /// The same underlines for the text view being written in.
    static func mark(_ storage: NSTextStorage, base: [NSAttributedString.Key: Any]) {
        let text = storage.string
        storage.beginEditing()
        storage.setAttributes(base, range: NSRange(location: 0, length: storage.length))
        for token in tokens(in: text) {
            storage.addAttribute(.underlineStyle, value: NSUnderlineStyle.single.rawValue, range: NSRange(token.range, in: text))
        }
        storage.endEditing()
    }

    // MARK: - Being typed

    /// A tag or person still being typed: the sign and the letters so far, up to the caret.
    struct Typing: Equatable {
        let kind: Kind
        let partial: String
        /// Where it sits in the text view, sign included, in UTF-16 as the text view counts.
        let range: NSRange
    }

    private static let typingPattern = try! NSRegularExpression(pattern: "(?<![\\p{L}\\p{N}_#@])([#@])([\\p{L}\\p{N}_]*)$")

    static func typing(in text: String, caret: Int) -> Typing? {
        let ns = text as NSString
        guard caret >= 0, caret <= ns.length else { return nil }
        let head = ns.substring(to: caret)
        guard let match = typingPattern.firstMatch(in: head, range: NSRange(location: 0, length: (head as NSString).length)) else { return nil }
        let sign = (head as NSString).substring(with: match.range(at: 1))
        let partial = (head as NSString).substring(with: match.range(at: 2))
        return Typing(kind: sign == "#" ? .tag : .person, partial: partial, range: match.range)
    }

    // MARK: - Across the journal

    struct Count: Identifiable, Equatable {
        let kind: Kind
        /// As first written.
        let name: String
        let key: String
        var days: Int
        var id: String { kind.rawValue + key }
    }

    /// Every tag or person in the journal, the most used first.
    static func all(_ kind: Kind, in days: [Day]) -> [Count] {
        var found: [String: Count] = [:]
        // Oldest first, so the name shown is the way it was first written.
        for day in days.sorted(by: { $0.date < $1.date }) {
            var seen = Set<String>()
            for token in tokens(of: day) where token.kind == kind && seen.insert(token.key).inserted {
                found[token.key, default: Count(kind: kind, name: token.name, key: token.key, days: 0)].days += 1
            }
        }
        return found.values.sorted { ($0.days, $1.key) > ($1.days, $0.key) }
    }
}

/// Lets the entry being written say what is being typed at its caret, and take a pick
/// from the suggestions. One per editor; the text view with the caret fills it in.
@Observable
final class MentionBridge {
    var typing: Mentions.Typing?
    /// Swaps what is being typed for the pick, set by the text view that has the caret.
    @ObservationIgnored var replace: ((String) -> Void)?
    /// The text view that last reported, so another losing its caret does not clear this.
    @ObservationIgnored var owner: ObjectIdentifier?

    func pick(_ kind: Mentions.Kind, _ name: String) {
        replace?((kind == .tag ? "#" : "@") + name + " ")
    }
}
