import SwiftData
import SwiftUI

/// First launch shows the setup screens; after that the app opens on Main.
struct RootView: View {
    @Environment(AppleAccount.self) private var apple
    @AppStorage(Preferences.onboarded) private var onboarded = false

    private var showsMain: Bool {
        if Preferences.launchForcesOnboarding { return onboarded && finishedThisLaunch }
        return onboarded || Preferences.launchSkipsOnboarding
    }
    /// Only used with the `-onboardingStep` screenshot hook, so finishing still lands on Main.
    @State private var finishedThisLaunch = false
    @State private var toasts = ToastCenter()
    /// The people named in entries, and the contacts behind them.
    @State private var people = People()
    /// The theme picked in Settings. Classic until one is.
    @AppStorage(Theme.key) private var themeName = ""
    private var look: Look { Theme(stored: themeName).look }

    var body: some View {
        Group {
            if showsMain {
                MainView()
                    .transition(.opacity)
            } else {
                OnboardingFlow {
                    finishedThisLaunch = true
                    withAnimation(.easeOut(duration: 0.3)) { onboarded = true }
                }
                .transition(.opacity)
            }
        }
        .sensoryFeedback(OL.Motion.pageFeel, trigger: showsMain)
        .modifier(ToastHost())
        .environment(toasts)
        .environment(people)
        // Whatever is not on a card or a sheet sits straight on the background.
        .environment(\.look, look)
        .onSurface(look.backdrop)
        .modifier(FolderCopyWatcher())
        .modifier(SaveWatcher())
        .task { await apple.refresh() }
        .task {
            // Screenshot hook: `-showToast "Entry Saved"` shows a toast a moment after launch.
            if let title = Preferences.launchValue(after: "-showToast") {
                try? await Task.sleep(for: .seconds(1))
                toasts.show(title)
            }
        }
        #if DEBUG
        .task {
            // Test hook: `-thenTheme night` changes the theme a few seconds after launch,
            // with everything on screen, as a tap in Settings does.
            if let next = Preferences.launchValue(after: "-thenTheme") {
                try? await Task.sleep(for: .seconds(3))
                themeName = next
            }
        }
        #endif
    }
}

/// The one database: entries and the profile. iCloud mirroring follows the person's
/// choice, read once at launch; a change takes effect the next time the app opens.
enum DataStore {
    static func makeContainer() -> ModelContainer {
        UserDefaults.standard.register(defaults: [Preferences.iCloud: true])
        let iCloud = UserDefaults.standard.bool(forKey: Preferences.iCloud)
        let configuration = ModelConfiguration(cloudKitDatabase: iCloud ? .automatic : .none)
        do {
            return try ModelContainer(for: Day.self, DayBlock.self, DayPhoto.self, Profile.self, configurations: configuration)
        } catch {
            fatalError("The entries could not be opened: \(error)")
        }
    }
}

/// Writes to disk a moment after any entry or the profile changes, and at once when the
/// app leaves the foreground, rather than waiting on autosave. A write to disk is also
/// what sends the change to iCloud.
struct SaveWatcher: ViewModifier {
    @Environment(\.modelContext) private var context
    @Environment(\.scenePhase) private var scenePhase
    @Query private var days: [Day]
    @Query private var profiles: [Profile]

    /// Typing in a later block moves the day's editing time rather than `updatedAt`.
    private var changes: [Double] {
        days.map { $0.updatedAt.timeIntervalSinceReferenceDate + $0.journaledSeconds }
            + profiles.map(\.updatedAt.timeIntervalSinceReferenceDate)
    }

    func body(content: Content) -> some View {
        content
            .task(id: changes) {
                try? await Task.sleep(for: .seconds(1))
                guard !Task.isCancelled else { return }
                try? context.save()
            }
            .onChange(of: scenePhase) { _, phase in
                if phase != .active { try? context.save() }
            }
    }
}
