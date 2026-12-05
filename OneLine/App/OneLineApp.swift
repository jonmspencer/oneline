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
    }
}
