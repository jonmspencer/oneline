import CoreTransferable
import Foundation
import SwiftData
import SwiftUI
import UniformTypeIdentifiers

/// The entries as a Markdown file: kept up to date in the app's folder in Files, and
/// handed over once on Download. Photos, when entries have them, go in a `Photos` folder
/// beside the file.
enum EntriesCopy {
    static let fileName = "Entries.md"
    static let photosFolder = "Photos"

    /// A photo's file name in the `Photos` folder: its day, then enough of its ID to be
    /// unique, so reordering a day's photos never renames a file.
    @MainActor
    static func photoFileName(_ photo: DayPhoto, on day: Day) -> String {
        let stamp = DateFormatter()
        stamp.calendar = Calendar(identifier: .gregorian)
        stamp.locale = Locale(identifier: "en_US_POSIX")
        stamp.dateFormat = "yyyy-MM-dd"
        return "\(stamp.string(from: day.date))-\(photo.id.uuidString.prefix(8)).jpg"
    }

    /// Every written day, oldest first: the date as a heading, then each line with its
    /// prompt in italics above it.
    @MainActor
    static func markdown(for days: [Day]) -> String {
        let heading = DateFormatter()
        heading.dateStyle = .full

        var sections: [String] = []
        for day in days.filter({ !$0.isEmpty }).sorted(by: { $0.date < $1.date }) {
            var parts = ["## " + heading.string(from: day.date)]
            parts += passage(prompt: day.prompt, text: day.trimmedText)
            for block in day.sortedBlocks {
                parts += passage(prompt: block.prompt, text: block.trimmedText)
            }
            parts += day.sortedPhotos.map { "![](\(photosFolder)/\(photoFileName($0, on: day)))" }
            sections.append(parts.joined(separator: "\n\n"))
        }
        return sections.joined(separator: "\n\n") + "\n"
    }

    private static func passage(prompt: String?, text: String) -> [String] {
        guard !text.isEmpty else { return [] }
        if let prompt, !prompt.isEmpty { return ["*\(prompt)*", text] }
        return [text]
    }

    // MARK: - The copy in Files

    /// The app's own folder, which the Files app shows under On My iPhone. Nothing to
    /// pick: switching the copy on is enough.
    static var fileURL: URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0].appendingPathComponent(fileName)
    }

    static var photosURL: URL {
        fileURL.deletingLastPathComponent().appendingPathComponent(photosFolder, isDirectory: true)
    }

    static func write(_ markdown: String) {
        try? Data(markdown.utf8).write(to: fileURL, options: .atomic)
    }

    /// Brings the `Photos` folder in line with the entries: writes each photo that is
    /// missing and removes any file whose photo is gone. A photo already there is not rewritten.
    @MainActor
    static func writePhotos(for days: [Day]) {
        let files = FileManager.default
        var wanted: [String: DayPhoto] = [:]
        for day in days where !day.isEmpty {
            for photo in day.sortedPhotos { wanted[photoFileName(photo, on: day)] = photo }
        }
        let present = Set((try? files.contentsOfDirectory(atPath: photosURL.path)) ?? [])
        for stale in present.subtracting(wanted.keys) {
            try? files.removeItem(at: photosURL.appendingPathComponent(stale))
        }
        guard !wanted.isEmpty else {
            if present.subtracting(wanted.keys).count == present.count { try? files.removeItem(at: photosURL) }
            return
        }
        try? files.createDirectory(at: photosURL, withIntermediateDirectories: true)
        for (name, photo) in wanted where !present.contains(name) {
            if let data = photo.data { try? data.write(to: photosURL.appendingPathComponent(name), options: .atomic) }
        }
    }

    static func removeFile() {
        try? FileManager.default.removeItem(at: fileURL)
        try? FileManager.default.removeItem(at: photosURL)
    }
}

/// The file handed to the share sheet by Download.
struct EntriesFile: Transferable {
    let markdown: String

    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(exportedContentType: .plainText) { file in
            let url = FileManager.default.temporaryDirectory.appendingPathComponent(EntriesCopy.fileName)
            try Data(file.markdown.utf8).write(to: url, options: .atomic)
            return SentTransferredFile(url)
        }
    }
}

/// Keeps the copy in Files current: a moment after the switch goes on, or any entry
/// changes, the file is rewritten.
struct FolderCopyWatcher: ViewModifier {
    @Query(sort: \Day.date) private var days: [Day]
    @AppStorage(Preferences.folder) private var keepInFolder = false

    /// Nil while the copy is off, so switching it on counts as a change even with no entries.
    private var changes: [Date]? { keepInFolder ? days.map(\.updatedAt) : nil }

    func body(content: Content) -> some View {
        content.task(id: changes) {
            guard keepInFolder else { return }
            try? await Task.sleep(for: .seconds(1))
            guard !Task.isCancelled else { return }
            EntriesCopy.write(EntriesCopy.markdown(for: days))
            EntriesCopy.writePhotos(for: days)
        }
    }
}
