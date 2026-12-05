import Foundation
import SwiftData

/// The person keeping the journal. One record, kept with their entries so it follows
/// them to iCloud. Defaults and no unique constraints keep it CloudKit-compatible.
@Model
final class Profile {
    var name: String = ""
    /// From Apple when they sign in, or typed in Profile. Kept only with their data.
    var email: String = ""
    /// Their own photo, downscaled. Stored beside the database rather than inside it.
    @Attribute(.externalStorage) var photo: Data?
    var updatedAt: Date = Date()

    init() {}

    var trimmedName: String {
        name.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var trimmedEmail: String {
        email.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// The one profile, created the first time something needs to write to it.
    @MainActor
    static func current(in context: ModelContext) -> Profile {
        let newestFirst = FetchDescriptor<Profile>(sortBy: [SortDescriptor(\.updatedAt, order: .reverse)])
        if let existing = (try? context.fetch(newestFirst))?.first { return existing }
        let profile = Profile()
        context.insert(profile)
        return profile
    }
}

/// Keys for the choices kept outside the database, and the debug launch arguments that
/// steer first launch (used for simulator screenshots).
enum Preferences {
    static let onboarded = "onboarded"
    static let iCloud = "keepInICloud"
    static let folder = "keepInFolder"

    private static let arguments = ProcessInfo.processInfo.arguments

    /// The existing screenshot hooks open Main directly, so they bypass first launch.
    static let launchSkipsOnboarding = !Set(arguments).isDisjoint(with: [
        "-skipOnboarding", "-openAll", "-openEditor", "-openFirstEntry", "-openProfile", "-previewSavedCard",
        "-seedPastDays", "-removeSeededDays", "-selectDaysAgo",
    ])
    static let launchForcesOnboarding = arguments.contains("-onboardingStep")

    static func launchValue(after flag: String) -> String? {
        guard let i = arguments.firstIndex(of: flag), i + 1 < arguments.count else { return nil }
        return arguments[i + 1]
    }
}
