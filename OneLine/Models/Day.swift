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
    /// The last time the first line was typed in. Empty on days written before it was kept.
    var writtenAt: Date?

    @Relationship(deleteRule: .cascade, inverse: \DayBlock.day)
    var blocks: [DayBlock]? = []

    @Relationship(deleteRule: .cascade, inverse: \DayPhoto.day)
    var photos: [DayPhoto]? = []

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

    /// The day's photos in gallery order. The first is the featured one.
    var sortedPhotos: [DayPhoto] {
        (photos ?? []).filter { !$0.isDeleted }.sorted { ($0.order, $0.createdAt) < ($1.order, $1.createdAt) }
    }

    var featuredPhoto: DayPhoto? { sortedPhotos.first }

    /// Words on the day, in the first line or any block.
    var hasWriting: Bool {
        !trimmedText.isEmpty || sortedBlocks.contains { !$0.trimmedText.isEmpty }
    }

    /// Nothing on the day at all: no words and no photos.
    var isEmpty: Bool {
        !hasWriting && sortedPhotos.isEmpty
    }

    var isToday: Bool {
        Calendar.current.isDateInToday(date)
    }

    /// Writing that comes back after this long gets a new timestamp line.
    static let pause: TimeInterval = 30 * 60

    /// The last time anything was written in the latest part of the day: its last block,
    /// or the first line when there is no block yet.
    var lastWrittenAt: Date {
        if let last = sortedBlocks.last { return last.writtenAt ?? last.createdAt }
        return writtenAt ?? createdAt
    }

    /// Writing now carries on the latest part of the day: it was written in within the
    /// last half hour, on this same day. Midnight always starts a new timestamp.
    var isOpenForWriting: Bool {
        let last = lastWrittenAt
        return Calendar.current.isDate(last, inSameDayAs: .now) && Date.now.timeIntervalSince(last) < Self.pause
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
    /// The last time it was typed in. Empty on blocks written before it was kept.
    var writtenAt: Date?
    /// It starts a new timestamp line: decided when it is made, so editing earlier writing
    /// never moves a line. Empty on older blocks, which keep the six-hour rule they were
    /// written under.
    var startsNewTime: Bool?

    init(text: String = "", prompt: String? = nil) {
        self.text = text
        self.prompt = prompt
    }

    var trimmedText: String {
        text.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
