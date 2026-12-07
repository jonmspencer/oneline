import SwiftUI
import SwiftData

@main
struct OneLineApp: App {
    @State private var apple = AppleAccount()
    private let container = DataStore.makeContainer()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(apple)
        }
        .modelContainer(container)
        // A Mac window opens at the size the wide layout was drawn for. Nothing on a phone.
        .defaultSize(width: 1440, height: 900)
    }
}
