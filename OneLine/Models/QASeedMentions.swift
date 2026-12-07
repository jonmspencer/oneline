#if DEBUG
import Foundation
import SwiftData

extension QASeed {
    /// Screenshot hook (`-seedMentions`): gives the newest days a line with tags and
    /// people in it, once. For a throwaway simulator only.
    @MainActor
    static func seedMentions(into context: ModelContext) {
        let lines = [
            "Coffee with @Priya before the rain. Worked there until it stopped. #coffee #rain",
            "Ran before the heat. Then #coffee on the steps.",
            "The conversation with @Priya. Not the words, the pause after.",
            "Called @Dad about the boat again. #family #boat",
            "Walked Milo with @Sam by the canal. #milo #running",
            "First cold rain of the year. Soup for dinner with @Maya. #rain",
        ]
        let days = ((try? context.fetch(FetchDescriptor<Day>())) ?? []).filter { !$0.isEmpty }.sorted { $0.date > $1.date }
        guard !days.contains(where: { day in day.sortedBlocks.contains { lines.contains($0.text) } || lines.contains(day.text) }) else { return }
        for (day, line) in zip(days, lines) {
            let block = DayBlock(text: line)
            block.createdAt = day.lastWrittenAt.addingTimeInterval(60)
            block.startsNewTime = false
            block.day = day
            context.insert(block)
        }
    }
}
#endif
