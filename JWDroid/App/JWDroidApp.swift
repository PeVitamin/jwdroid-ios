import SwiftUI

@main
struct JWDroidApp: App {
    @StateObject private var settings = Settings.shared
    @StateObject private var model = AppModel.shared

    var body: some Scene {
        WindowGroup {
            MainMenuView()
                .environmentObject(settings)
                .environmentObject(model)
                .preferredColorScheme(settings.colorScheme)
                .tint(Palette.accent)
                .background(Palette.background)
                .id(settings.language)
        }
    }
}
