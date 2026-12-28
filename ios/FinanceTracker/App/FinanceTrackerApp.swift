import SwiftUI

@main
struct FinanceTrackerApp: App {
    @StateObject private var store = LaunchOptions.seed ? Store.sample() : Store()

    init() { Fonts.register() }

    var body: some Scene {
        WindowGroup {
            RootView().environmentObject(store)
        }
    }
}
