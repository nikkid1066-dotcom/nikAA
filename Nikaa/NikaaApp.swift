import SwiftUI

@main
struct NikaaApp: App {
    @ObservedObject private var theme = MoodThemeManager.shared

    var body: some Scene {
        WindowGroup {
            MainTabView()
                .preferredColorScheme(theme.isLightBackground ? .light : .dark)
        }
    }
}
