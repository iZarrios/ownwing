import SwiftUI

/// One animations setting for the whole app and the whole suite (Settings › General › Animations,
/// also in Photos' settings): the person's, kept by OwnWing (`PUT /api/prefs {motion}`) and
/// taken from it when the app opens, so off on the web is off here. Full by default, and reduced
/// either by the person or by the iPhone's Reduce Motion.
/// Reduced means no movement at all: changes happen at once (modules may cross-fade).
public enum OwnWingMotion {
    public static let key = "ownwing.motion" // "full" | "reduced"

    /// Applied once at the app's root: with motion reduced, every SwiftUI animation in the
    /// subtree is dropped, and `\.ownwingReducedMotion` tells views to skip their own loops.
    public struct Root: ViewModifier {
        @AppStorage(OwnWingMotion.key) private var raw = "full"
        @Environment(\.accessibilityReduceMotion) private var system
        public init() {}
        public func body(content: Content) -> some View {
            let reduced = raw == "reduced" || system
            content
                .environment(\.ownwingReducedMotion, reduced)
                .transaction { t in if reduced { t.animation = nil } }
        }
    }
}

private struct ReducedMotionKey: EnvironmentKey { static let defaultValue = false }
public extension EnvironmentValues {
    /// true when animations are off (the owner's choice or iOS Reduce Motion)
    var ownwingReducedMotion: Bool {
        get { self[ReducedMotionKey.self] }
        set { self[ReducedMotionKey.self] = newValue }
    }
}

public extension View {
    func ownwingMotion() -> some View { modifier(OwnWingMotion.Root()) }
}
