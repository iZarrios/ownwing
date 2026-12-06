import SwiftUI
import OwnWingCore
import OwnWingUI

/// Which Settings page the Settings window opens at (Home's avatar, a module's "Your OwnWing account", the app menu).
@MainActor @Observable
final class MacSettingsRoute {
    private(set) var path: [SettingsPage] = []
    /// Bumped on each open, so the window starts at the page asked for even when it is already open.
    private(set) var revision = 0

    func open(_ path: [SettingsPage], with openSettings: OpenSettingsAction) {
        self.path = path
        revision += 1
        openSettings()
        NSApp.activate()
    }
}

/// OwnWing's Settings in the app menu's window: the iPhone's pages and words (Apple's Settings structure), the same
/// rows as OwnWing's web page. Signed out, or locked: the window says so instead of showing an account.
struct MacSettingsWindow: View {
    @Environment(AppModel.self) private var app
    @Environment(Lock.self) private var lock
    @Environment(MacSettingsRoute.self) private var route
    @AppStorage(OwnWingAppearance.key) private var appearance = OwnWingAppearance.system.rawValue

    var body: some View {
        Group {
            if app.signedIn && (!lock.locked || app.devMode) {
                SettingsScreen(path: route.path)
                    .id(route.revision)
            } else {
                ContentUnavailableView(t("ios.mac.settings.signed_out", "Sign in to OwnWing first"), systemImage: "person.crop.circle",
                                       description: Text(t("ios.mac.settings.signed_out_note", "Your account, your apps and this Mac's settings show here once you're signed in.")))
            }
        }
        .frame(minWidth: 640, idealWidth: 720, minHeight: 560, idealHeight: 680)
        .modifier(LanguageEnvironment(language: app.language))
        .tint(Palette.accent)
        .textFieldStyle(.plain)
        // a button as the shared screens mean it (the iPhone's default): its label in the tint, a list row with no
        // push-button bezel around it, a toolbar item the system's own; a screen that wants a bordered or prominent one says so
        .buttonStyle(MacButtonStyle())
        .preferredColorScheme(OwnWingAppearance(rawValue: appearance)?.scheme)
    }
}
