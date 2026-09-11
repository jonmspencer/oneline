import Foundation

/// The local pool behind "Prompt Me". Mirrors `.design/app-v1/PROMPTS.md`.
enum PromptPool {
    static let prompts: [String] = [
        "When you woke up today, what was the first thing on your mind?",
        "Where were you today?",
        "Who did you talk to today?",
        "What's one thing you really want to remember from today?",
        "What took longer than you expected today?",
        "What did you notice today that nobody else seemed to?",
        "What are you carrying into tomorrow?",
        "What did you say no to today?",
        "Anything make you slow down today?",
        "Did you start the day with any intentions?",
    ]

    /// A random prompt that differs from `current` when the pool allows it.
    static func next(excluding current: String? = nil) -> String {
        let candidates = prompts.filter { $0 != current }
        return (candidates.isEmpty ? prompts : candidates).randomElement() ?? prompts[0]
    }
}
