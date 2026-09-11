import SwiftUI
import SwiftData

@main
struct OneLineApp: App {
    var body: some Scene {
        WindowGroup {
            MainView()
        }
        .modelContainer(for: [Day.self, DayBlock.self])
    }
}
