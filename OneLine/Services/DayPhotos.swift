import ImageIO
import PhotosUI
import SwiftData
import SwiftUI
import UIKit

/// Adding, featuring and removing a day's photos, and decoding them for display.
enum DayPhotos {
    /// Longest side of the copy the app keeps, in pixels.
    static let longSide: CGFloat = 2048
    /// Longest side of the small copy shown in the dates row.
    static let thumbnailSide: CGFloat = 240

    /// Adds picked photos to a day, after the ones already there, in the order picked.
    @MainActor
    static func add(_ items: [PhotosPickerItem], to day: Day, in context: ModelContext) async {
        var next = (day.sortedPhotos.last?.order ?? -1) + 1
        for item in items {
            guard let raw = try? await item.loadTransferable(type: Data.self) else { continue }
            let copies = await Task.detached(priority: .userInitiated) { reduce(raw) }.value
            // The day may have been discarded while the photo was loading.
            guard let copies, !day.isDeleted else { continue }
            insert(copies, into: day, order: next, in: context)
            next += 1
        }
    }

    @MainActor
    static func insert(_ copies: (full: Data, thumbnail: Data?), into day: Day, order: Int, in context: ModelContext) {
        let photo = DayPhoto(data: copies.full, thumbnail: copies.thumbnail, order: order)
        photo.day = day
        context.insert(photo)
        day.updatedAt = .now
    }

    /// Moves a photo to the front of its day, where the card and the dates row show it.
    @MainActor
    static func feature(_ photo: DayPhoto) {
        guard let day = photo.day, let first = day.sortedPhotos.first, first.id != photo.id else { return }
        photo.order = first.order - 1
        day.updatedAt = .now
    }

    @MainActor
    static func remove(_ photo: DayPhoto, in context: ModelContext) {
        let day = photo.day
        PhotoCache.forget(photo.id)
        context.delete(photo)
        day?.updatedAt = .now
    }

    /// The copy the app keeps and its thumbnail, both JPEG. Works from the file's own data
    /// without ever holding the full-size bitmap, so a very large photo stays cheap.
    nonisolated static func reduce(_ raw: Data) -> (full: Data, thumbnail: Data?)? {
        guard let full = jpeg(raw, longSide: longSide, quality: 0.8) else { return nil }
        return (full, jpeg(raw, longSide: thumbnailSide, quality: 0.7))
    }

    private nonisolated static func jpeg(_ raw: Data, longSide: CGFloat, quality: CGFloat) -> Data? {
        guard let image = downsampled(raw, longSide: longSide) else { return nil }
        return UIImage(cgImage: image).jpegData(compressionQuality: quality)
    }

    /// Decodes straight to the wanted size, upright.
    nonisolated static func downsampled(_ raw: Data, longSide: CGFloat) -> CGImage? {
        guard let source = CGImageSourceCreateWithData(raw as CFData, [kCGImageSourceShouldCache: false] as CFDictionary) else { return nil }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceThumbnailMaxPixelSize: longSide,
        ]
        return CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
    }
}

/// Decoded photos, so a redraw or a scroll never decodes the same JPEG twice.
enum PhotoCache {
    private static let images = NSCache<NSString, UIImage>()

    private static func key(_ id: UUID, thumbnail: Bool) -> NSString {
        "\(id.uuidString)\(thumbnail ? "-t" : "")" as NSString
    }

    static func cached(_ id: UUID, thumbnail: Bool) -> UIImage? {
        images.object(forKey: key(id, thumbnail: thumbnail))
    }

    static func forget(_ id: UUID) {
        images.removeObject(forKey: key(id, thumbnail: false))
        images.removeObject(forKey: key(id, thumbnail: true))
    }

    /// Reads the photo's data here on the main actor, then decodes it off it.
    @MainActor
    static func image(for photo: DayPhoto, thumbnail: Bool) async -> UIImage? {
        let id = photo.id
        if let hit = cached(id, thumbnail: thumbnail) { return hit }
        guard let data = thumbnail ? (photo.thumbnail ?? photo.data) : photo.data else { return nil }
        let side = thumbnail ? DayPhotos.thumbnailSide : DayPhotos.longSide
        let decoded = await Task.detached(priority: .userInitiated) {
            DayPhotos.downsampled(data, longSide: side).map { UIImage(cgImage: $0) }
        }.value
        if let decoded { images.setObject(decoded, forKey: key(id, thumbnail: thumbnail)) }
        return decoded
    }
}
