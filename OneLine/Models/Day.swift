import Foundation
import SwiftData

/// One journal day. The card on Main always opens today's `Day`; past days are opened
/// from the list. A day holds its first line plus any later blocks, each with its own
/// timestamp and optional prompt. Defaults and optional relationships keep the model
/// CloudKit-compatible for later.
@Model
final class Day {
    var id: UUID = UUID()
    /// Calendar day this record belongs to, as the local start of day. Midnight is the boundary.
    var date: Date = Calendar.current.startOfDay(for: Date())
    /// The first line of the day.
    var text: String = ""
    /// Prompt behind the first line, if one was summoned.
    var prompt: String?
    /// When the day was first opened for writing; the time shown at the top of the editor.
    var createdAt: Date = Date()
    var updatedAt: Date = Date()
    /// Reopens after the first line exists. The writing session itself is not a view.
    var viewCount: Int = 0
    /// Seconds of active editing across every session.
    var journaledSeconds: Double = 0

    @Relationship(deleteRule: .cascade, inverse: \DayBlock.day)
    var blocks: [DayBlock]? = []

    init(date: Date = .now) {
        self.date = Calendar.current.startOfDay(for: date)
        self.createdAt = date
        self.updatedAt = date
    }

    var trimmedText: String {
        text.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var sortedBlocks: [DayBlock] {
        (blocks ?? []).sorted { $0.createdAt < $1.createdAt }
    }

    /// Nothing written yet, in the first line or any block.
    var isEmpty: Bool {
        trimmedText.isEmpty && sortedBlocks.allSatisfy { $0.trimmedText.isEmpty }
    }

    var isToday: Bool {
        Calendar.current.isDateInToday(date)
    }
}

/// A later block within a day: a line written after the first, or a note added to a
/// past day. Carries its own time and, if it was summoned, its prompt.
@Model
final class DayBlock {
    var id: UUID = UUID()
    var text: String = ""
    var prompt: String?
    var createdAt: Date = Date()
    var day: Day?

    init(text: String = "", prompt: String? = nil) {
        self.text = text
        self.prompt = prompt
    }

    var trimmedText: String {
        text.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
