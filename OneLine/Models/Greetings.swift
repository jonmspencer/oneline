import Foundation

/// Very short, encouraging greetings for the header of a new entry. One is picked
/// each time the editor opens on a fresh line; existing entries show no header text.
enum Greetings {
    static let templates: [String] = [
        "Glad you’re here, %@",
        "Good to see you, %@",
        "Here you are, %@",
        "Start with just one line, %@",
        "Welcome back, %@",
        "You made it, %@",
        "Take a breath, %@",
        "Today never happens again, %@",
        "Let's make it count, %@",
        "You'll be glad you wrote, %@",
    ]

    /// Headline greetings for Main (Figma 1:147: "Today never / happens again, / Jonathan").
    /// Set in 32 Light over three lines, so each stays short. Picked once per launch.
    static let headlines: [String] = [
        "Today never\nhappens again,\n%@",
        "Just one line\nfor today,\n%@",
        "Glad you\u{2019}re\nhere,\n%@",
        "Write it down,\n%@",
        // "Don't overthink it - just write it, %@"
        "Overthink it on the page, %@"
    ]

    static func randomHeadline(for name: String) -> String {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let template = headlines.randomElement() ?? headlines[0]
        if trimmed.isEmpty {
            return template.replacingOccurrences(of: ",\n%@", with: "")
        }
        return String(format: template, trimmed)
    }

    static func random(for name: String) -> String {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let template = templates.randomElement() ?? templates[0]
        if trimmed.isEmpty {
            return template.replacingOccurrences(of: ", %@", with: "")
        }
        return String(format: template, trimmed)
    }
}
