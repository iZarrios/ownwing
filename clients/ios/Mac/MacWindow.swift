import SwiftUI
import AppKit
import OwnWingCore
import OwnWingUI

/// Where a window is: Home, or one app.
enum MacPlace: Hashable {
    case home
    case module(ModuleID)

    var module: ModuleID? { if case .module(let m) = self { m } else { nil } }
    init(_ m: ModuleID?) { self = m.map { .module($0) } ?? .home }
}

/// A Mac window: the sidebar (Home, the Workspace apps, More apps) and the place it shows: Home (the iPhone's and the
/// web's one screen) or one app's own screens. Each window keeps its own place; the one in front follows what the app
/// opens (a search hit, Today, a live document, "See their photos").
struct MacWindow: View {
    static let sceneID = "main"
    @Environment(AppModel.self) private var app
    @Environment(\.controlActiveState) private var active
    @Environment(\.openSettings) private var openSettings
    @Environment(MacSettingsRoute.self) private var settingsRoute
    @SceneStorage("ownwing.mac.place") private var saved = ""
    @Environment(\.openWindow) private var openWindow
    @State private var selection: MacPlace?
    @SceneStorage("ownwing.mac.sidebar") private var sidebarShown = true
    @Namespace private var zoom

    var detail: some View {
        Group {
            switch selection ?? .home {
            case .home:
                HubView(zoom: zoom)
            case .module(let m):
                ModuleScreen(module: m)
                    .moduleContext(app) { settingsRoute.open([], with: openSettings) }
            }
        }
        .frame(minWidth: 560, minHeight: 480)
    }

    /// The sidebar beside the place, not a `NavigationSplitView`: a split view takes over each app's own
    /// `NavigationStack`, and the screens it pushes lose the environment the app gives them (its model, Home, the
    /// account), which ends the app on the first push. The sidebar keeps the system's source-list look.
    var frame: some View {
        HStack(spacing: 0) {
            if sidebarShown {
                MacSidebar(selection: $selection)
                    .frame(width: 224)
                    .transition(.move(edge: .leading))
                Divider().ignoresSafeArea()
            }
            detail
        }
        .animation(.easeOut(duration: 0.2), value: sidebarShown)
        .toolbar {
            ToolbarItem(placement: .navigation) {
                Button { sidebarShown.toggle() } label: { Label(t("ios.mac.menu.sidebar", "Show or hide the sidebar"), systemImage: "sidebar.left") }
                    .help(t("ios.mac.menu.sidebar", "Show or hide the sidebar"))
            }
        }
    }

    var body: some View {
        frame
        .navigationTitle(title)
        #if DEBUG
        .task {
            // ext/<id>/menubar: the menu bar's live item drawn in a window once the live document has come
            guard ProcessInfo.processInfo.environment["OWNWING_DEV_ROUTE"]?.hasSuffix("/menubar") == true else { return }
            try? await Task.sleep(for: .seconds(2))
            openWindow(id: MacLiveDev.sceneID)
        }
        #endif
        .focusedSceneValue(\.macPlace, $selection)
        .focusedSceneValue(\.macSidebar, $sidebarShown)
        .onAppear {
            // a window restored from last time opens where it was; a new one where the app is
            let restored = saved.isEmpty ? nil : ModuleID(rawValue: saved)
            selection = MacPlace(restored.flatMap { app.modules.contains($0) ? $0 : nil } ?? app.openModule)
        }
        // a pick in the sidebar opens it; Home forgets what Home had opened (the iPhone's "‹ Home")
        .onChange(of: selection) { _, s in
            saved = s?.module?.rawValue ?? ""
            guard active == .key, s?.module != app.openModule else { return }
            app.open(s?.module)
        }
        // what the app opens shows in the window in front
        .onChange(of: app.openModule) { _, m in
            guard active == .key, selection?.module != m else { return }
            selection = MacPlace(m)
        }
        // the window in front is the one the app's "open" and "Home" speak to
        .onChange(of: active) { _, a in
            if a == .key { app.focus(selection?.module) }
        }
    }

    var title: String {
        selection?.module?.title ?? t("ios.ui.home", "Home")
    }
}

/// The sidebar: Home, then the apps as Home groups them (Workspace, More apps), each with its mark; an app OwnWing
/// lists without a module here opens in the browser.
struct MacSidebar: View {
    @Binding var selection: MacPlace?
    @Environment(AppModel.self) private var app
    @Environment(\.openURL) private var openURL

    var body: some View {
        let mine = app.modules
        let core = mine.filter { app.isCore($0) }
        let more = mine.filter { !app.isCore($0) }
        let web = app.webApps
        List(selection: $selection) {
            Label(t("ios.ui.home", "Home"), systemImage: "house")
                .tag(MacPlace.home)
            if !core.isEmpty || web.contains(where: \.core) {
                Section(t("ios.app.hub.workspace", "Workspace")) {
                    ForEach(core, id: \.self) { m in row(m) }
                    ForEach(web.filter(\.core)) { w in webRow(w) }
                }
            }
            if !more.isEmpty || web.contains(where: { !$0.core }) {
                Section(t("ios.app.hub.more_apps", "More apps")) {
                    ForEach(more, id: \.self) { m in row(m) }
                    ForEach(web.filter { !$0.core }) { w in webRow(w) }
                }
            }
        }
        .listStyle(.sidebar)
    }

    func row(_ m: ModuleID) -> some View {
        Label {
            Text(m.title)
        } icon: {
            AppMark(m.mark, size: 20)
        }
        .opacity(app.connected.contains(m) || !app.isSetUp(m) ? 1 : 0.55)
        .tag(MacPlace.module(m))
    }

    func webRow(_ w: OwnWingAppEntry) -> some View {
        Button {
            if let u = w.url { openURL(u) }
        } label: {
            Label {
                HStack {
                    Text(w.title)
                    Spacer()
                    Image(systemName: "arrow.up.forward").font(.caption).foregroundStyle(.secondary)
                }
            } icon: {
                AppMark(w.mark, size: 20)
            }
        }
        .buttonStyle(.plain)
        .help(t("ios.ui.open_in_safari", "Open {app} in Safari", ["app": w.title]))
    }
}

struct MacSidebarKey: FocusedValueKey {
    typealias Value = Binding<Bool>
}

struct MacPlaceKey: FocusedValueKey {
    typealias Value = Binding<MacPlace?>
}

extension FocusedValues {
    /// The window in front's place, for the Go menu.
    var macPlace: Binding<MacPlace?>? {
        get { self[MacPlaceKey.self] }
        set { self[MacPlaceKey.self] = newValue }
    }
    /// The window in front's sidebar, for the View menu.
    var macSidebar: Binding<Bool>? {
        get { self[MacSidebarKey.self] }
        set { self[MacSidebarKey.self] = newValue }
    }
}
