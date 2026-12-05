import Foundation
import SwiftData

/// One photo kept with a day. The app holds its own reduced copy (the original stays in
/// the person's photo library), stored beside the database and mirrored to iCloud with it.
/// Defaults and an optional relationship keep the model CloudKit-compatible.
@Model
final class DayPhoto {
    var id: UUID = UUID()
    /// The reduced copy, as JPEG.
    @Attribute(.externalStorage) var data: Data?
    /// A small copy for the dates row, kept inside the database so the row never opens a file.
    var thumbnail: Data?
    /// Size of `data`, so usage can be totalled without loading a single photo.
    var bytes: Int = 0
    /// Position in the day's gallery. The lowest is the featured photo.
    var order: Int = 0
    var createdAt: Date = Date()
    var day: Day?

    init(data: Data, thumbnail: Data?, order: Int) {
        self.data = data
        self.thumbnail = thumbnail
        self.bytes = data.count
        self.order = order
    }
}
