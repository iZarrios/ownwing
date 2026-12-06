// One codebase for the iPhone and the Mac (decision 0017): the few things UIKit and AppKit name
// differently, under one name, and on the Mac the iPhone-only SwiftUI modifiers mapped to what a
// Mac window does instead (an inline title is the window's title, a full-screen cover a large
// sheet, the top bar's trailing button the toolbar's primary action). Shared screens call these
// names and stay free of `#if`; what is truly one system's (a UIKit pager, the document camera)
// lives in that system's own file.
import SwiftUI
import OwnWingCore
#if canImport(UIKit)
import UIKit
public typealias PlatformImage = UIImage
public typealias PlatformColor = UIColor
#elseif canImport(AppKit)
import AppKit
public typealias PlatformImage = NSImage
public typealias PlatformColor = NSColor
#endif

public extension Image {
    init(platformImage: PlatformImage) {
        #if canImport(UIKit)
        self.init(uiImage: platformImage)
        #else
        self.init(nsImage: platformImage)
        #endif
    }
}

public extension Color {
    init(platformColor: PlatformColor) {
        #if canImport(UIKit)
        self.init(uiColor: platformColor)
        #else
        self.init(nsColor: platformColor)
        #endif
    }
}

public extension View {
    /// For a `List` whose sections load after it shows: on the Mac, sections that arrive in an empty list keep the
    /// table's default 24-pt row height (their rows are never measured, so a tall row is cut), so the list starts
    /// over when it gets its first one. The iPhone measures them; nothing changes there.
    @ViewBuilder func measuresArrivingSections(empty: Bool) -> some View {
        #if os(macOS)
        id(empty)
        #else
        self
        #endif
    }
}

/// What differs between the systems outside the views: opening a link, the pasteboard, the device.
@MainActor
public enum Platform {
    public static var isMac: Bool { AppleDevice.isMac }

    /// A link in the system's browser (or the app that owns it).
    public static func open(_ url: URL) {
        #if canImport(UIKit)
        UIApplication.shared.open(url)
        #else
        NSWorkspace.shared.open(url)
        #endif
    }

    /// The system's settings for this app (notifications, photos, the camera).
    public static func openSettings() {
        #if canImport(UIKit)
        if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
        #else
        if let url = URL(string: "x-apple.systempreferences:com.apple.Notifications-Settings.extension") { NSWorkspace.shared.open(url) }
        #endif
    }

    /// Where the system sets this app's language: iOS Settings › OwnWing, the Mac's Language & Region.
    public static func openLanguageSettings() {
        #if canImport(UIKit)
        if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
        #else
        if let url = URL(string: "x-apple.systempreferences:com.apple.Localization-Settings.extension") { NSWorkspace.shared.open(url) }
        #endif
    }

    /// This device's name as people know it ("Alice's MacBook Pro", "iPhone").
    public static var deviceName: String {
        #if canImport(UIKit)
        UIDevice.current.name
        #else
        Host.current().localizedName ?? ProcessInfo.processInfo.hostName
        #endif
    }

    /// The system and its version, as a sign-in names the device ("iOS 26.1", "macOS 26.1").
    public static var systemName: String {
        #if canImport(UIKit)
        "\(UIDevice.current.systemName) \(UIDevice.current.systemVersion)"
        #else
        let v = ProcessInfo.processInfo.operatingSystemVersion
        return "macOS \(v.majorVersion).\(v.minorVersion)"
        #endif
    }

    /// The display stays on (an ambient screen, a running timer in front).
    public static func keepAwake(_ on: Bool) {
        #if canImport(UIKit)
        UIApplication.shared.isIdleTimerDisabled = on
        #else
        if on, awakeToken == nil {
            awakeToken = ProcessInfo.processInfo.beginActivity(options: [.idleDisplaySleepDisabled, .userInitiated], reason: "OwnWing")
        } else if !on, let token = awakeToken {
            ProcessInfo.processInfo.endActivity(token); awakeToken = nil
        }
        #endif
    }
    #if os(macOS)
    private static var awakeToken: NSObjectProtocol?
    #endif
}

/// The general pasteboard.
@MainActor
public enum Pasteboard {
    public static var string: String? {
        get {
            #if canImport(UIKit)
            UIPasteboard.general.string
            #else
            NSPasteboard.general.string(forType: .string)
            #endif
        }
        set {
            #if canImport(UIKit)
            UIPasteboard.general.string = newValue
            #else
            NSPasteboard.general.clearContents()
            if let newValue { NSPasteboard.general.setString(newValue, forType: .string) }
            #endif
        }
    }

    public static func copy(_ text: String) { string = text }

    public static func copy(url: URL) {
        #if canImport(UIKit)
        UIPasteboard.general.url = url
        #else
        NSPasteboard.general.clearContents()
        NSPasteboard.general.writeObjects([url as NSURL])
        #endif
    }

    public static func copy(image: PlatformImage) {
        #if canImport(UIKit)
        UIPasteboard.general.image = image
        #else
        NSPasteboard.general.clearContents()
        NSPasteboard.general.writeObjects([image])
        #endif
    }
}

#if os(macOS)
// MARK: - the Mac's side of names UIKit has

public extension NSImage {
    convenience init(cgImage: CGImage) {
        self.init(cgImage: cgImage, size: NSSize(width: cgImage.width, height: cgImage.height))
    }

    convenience init?(systemName: String) {
        self.init(systemSymbolName: systemName, accessibilityDescription: nil)
    }

    var cgImage: CGImage? {
        var rect = CGRect(origin: .zero, size: size)
        return cgImage(forProposedRect: &rect, context: nil, hints: nil)
    }

    /// Always 1 on the Mac: `size` is in pixels for the images the app makes.
    var scale: CGFloat { 1 }

    func jpegData(compressionQuality: CGFloat) -> Data? {
        guard let cg = cgImage else { return nil }
        return NSBitmapImageRep(cgImage: cg).representation(using: .jpeg, properties: [.compressionFactor: compressionQuality])
    }

    func pngData() -> Data? {
        guard let cg = cgImage else { return nil }
        return NSBitmapImageRep(cgImage: cg).representation(using: .png, properties: [:])
    }
}

// UIKit's semantic colour names, as AppKit's: `Color(.label)`, `Color(.separator)` read the same on both.
public extension NSColor {
    static var label: NSColor { .labelColor }
    static var secondaryLabel: NSColor { .secondaryLabelColor }
    static var tertiaryLabel: NSColor { .tertiaryLabelColor }
    static var separator: NSColor { .separatorColor }
    static var opaqueSeparator: NSColor { .gridColor }
    static var tertiarySystemBackground: NSColor { .controlBackgroundColor }
}

// MARK: - iPhone-only modifiers, on a Mac window

/// `navigationBarTitleDisplayMode` on the Mac: the title is the window's, there is no large title.
public enum MacTitleDisplayMode: Sendable { case automatic, inline, large }
/// The keyboard's capitals: the Mac has a hardware keyboard and no automatic capitals.
public struct MacAutocapitalization: Sendable {
    public static let never = Self(), words = Self(), sentences = Self(), characters = Self()
}
/// The on-screen keyboard's layout: the Mac has none.
public enum MacKeyboardType: Sendable {
    case `default`, asciiCapable, numbersAndPunctuation, URL, numberPad, phonePad, namePhonePad,
         emailAddress, decimalPad, twitter, webSearch, asciiCapableNumberPad
}
/// The tab bar shrinking as you scroll: a Mac window has no tab bar to shrink.
public enum MacTabBarMinimizeBehavior: Sendable { case automatic, onScrollDown, onScrollUp, never }
/// The space between a list's sections: a Mac list keeps the system's.
public enum MacListSectionSpacing: Sendable {
    case `default`, compact
    case custom(CGFloat)
}
/// The search field's drawer under the iPhone's top bar: on the Mac the search field is the toolbar's.
public enum MacDrawerDisplayMode: Sendable { case automatic, always }

public extension View {
    func navigationBarTitleDisplayMode(_ mode: MacTitleDisplayMode) -> some View { self }
    func textInputAutocapitalization(_ value: MacAutocapitalization?) -> some View { self }
    func keyboardType(_ type: MacKeyboardType) -> some View { self }
    func statusBarHidden(_ hidden: Bool = true) -> some View { self }
    func tabBarMinimizeBehavior(_ behavior: MacTabBarMinimizeBehavior) -> some View { self }
    func listSectionSpacing(_ spacing: MacListSectionSpacing) -> some View { self }
    func listSectionSpacing(_ spacing: CGFloat) -> some View { self }
    func listRowSpacing(_ spacing: CGFloat?) -> some View { self }
    func hoverEffect() -> some View { self }
    func hoverEffectDisabled(_ disabled: Bool = true) -> some View { self }
    func defersSystemGestures(on edges: Edge.Set) -> some View { self }

    /// The iPhone's accessory over the tab bar (the upload pill, the playing timer): on the Mac, a
    /// bar along the window's bottom edge.
    func tabViewBottomAccessory<C: View>(@ViewBuilder content: () -> C) -> some View {
        safeAreaInset(edge: .bottom) { content().padding(.horizontal, 16).padding(.bottom, 10) }
    }
    func tabViewBottomAccessory<C: View>(isEnabled: Bool, @ViewBuilder content: () -> C) -> some View {
        safeAreaInset(edge: .bottom) {
            if isEnabled { content().padding(.horizontal, 16).padding(.bottom, 10) }
        }
    }

    /// A full-screen cover is a large sheet on the Mac, closed with Escape.
    func fullScreenCover<C: View>(isPresented: Binding<Bool>, onDismiss: (() -> Void)? = nil, @ViewBuilder content: @escaping () -> C) -> some View {
        sheet(isPresented: isPresented, onDismiss: onDismiss) { content().macCover() }
    }
    func fullScreenCover<Item: Identifiable, C: View>(item: Binding<Item?>, onDismiss: (() -> Void)? = nil, @ViewBuilder content: @escaping (Item) -> C) -> some View {
        sheet(item: item, onDismiss: onDismiss) { content($0).macCover() }
    }

    /// A sheet on the Mac sized like a window's content, not the content's minimum.
    func macCover() -> some View {
        frame(minWidth: 820, idealWidth: 1100, minHeight: 600, idealHeight: 760)
    }
}

public extension ToolbarItemPlacement {
    static var topBarTrailing: ToolbarItemPlacement { .primaryAction }
    static var topBarLeading: ToolbarItemPlacement { .navigation }
    static var bottomBar: ToolbarItemPlacement { .automatic }
}

public extension ToolbarPlacement {
    static var navigationBar: ToolbarPlacement { .windowToolbar }
}

/// A choice that pushes a page of options on the iPhone is a pop-up button on the Mac.
public extension PickerStyle where Self == MenuPickerStyle {
    static var navigationLink: MenuPickerStyle { .menu }
}

public extension ListStyle where Self == InsetListStyle {
    static var insetGrouped: InsetListStyle { .inset }
    static var grouped: InsetListStyle { .inset }
}

public extension SearchFieldPlacement {
    static func navigationBarDrawer(displayMode: MacDrawerDisplayMode) -> SearchFieldPlacement { .toolbar }
    static var navigationBarDrawer: SearchFieldPlacement { .toolbar }
}

public extension NavigationTransition where Self == AutomaticNavigationTransition {
    static func zoom(sourceID: some Hashable, in namespace: Namespace.ID) -> AutomaticNavigationTransition { .automatic }
}
#endif
