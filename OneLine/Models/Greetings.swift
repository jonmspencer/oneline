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
        "Hi, %@",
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

    /// Headlines for Main once today has an entry. Same shape as `headlines`.
    static let headlinesAfterEntry: [String] = [
        "Today is\nkept,\n%@",
        "Today won\u{2019}t\nbe forgotten,\n%@",
        "You held on\nto today,\n%@",
        "Got it down,\n%@",
        "Nice,\n%@",
        "Yo \n%@, you did it!",
    ]

    static func randomHeadline(for name: String) -> String {
        headline(headlines.randomElement() ?? headlines[0], for: name)
    }

    /// One of `headlines` with the name filled in, or without its name when there is none.
    static func headline(_ template: String, for name: String) -> String {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty {
            // The name goes with the comma that leads to it, or, mid-sentence ("Yo %@, you
            // did it!"), with the comma that follows it.
            return template
                .replacingOccurrences(of: ",\\s*%@", with: "", options: .regularExpression)
                .replacingOccurrences(of: "%@,?[ \\t]*", with: "", options: .regularExpression)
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
