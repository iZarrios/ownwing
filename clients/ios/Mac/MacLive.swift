import SwiftUI
import AppKit
import OwnWingCore
import OwnWingUI
import UICore

/// The menu bar's live item (decision 0018): where the iPhone shows an extension's Live Activity (packages/contracts/ui/
/// README.md § 2.2), the Mac shows its glyph and counter in the menu bar, and under it the same face as the Lock
/// Screen's: the title, the counter, the progress and the controls, which run in the app as on the phone.
/// The menu bar's time, a second at a time (the label and the menu read it, so neither holds a time-driven view).
@MainActor @Observable
final class MacLiveClock {
    static let shared = MacLiveClock()
    private(set) var now = Date()
    @ObservationIgnored private var timer: Timer?

    private init() {
        timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { _ in
            MainActor.assumeIsolated { MacLiveClock.shared.now = Date() }
        }
    }
}

/// The Lock Screen's face (Live/Shared/LiveViews.swift) drawn from the clock: the glyph, the titles, the counter, the
/// progress and the controls.
struct MacLiveFace: View {
    let model: OwnWingLiveModel

    var body: some View {
        let now = MacLiveClock.shared.now
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .center, spacing: 12) {
                OwnWingLiveIcon(model: model)
                OwnWingLiveTitles(model: model)
                Spacer(minLength: 8)
                if model.activity.timer != nil {
                    VStack(alignment: .trailing, spacing: 0) {
                        Text(verbatim: model.still(now: now) ?? "")
                            .font(.system(size: 30, weight: .semibold, design: .rounded).monospacedDigit())
                            .foregroundStyle(model.paused ? Color.secondary : Color.primary)
                        if model.paused {
                            Text(verbatim: model.state.paused).font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                        }
                    }
                }
            }
            if let f = model.fraction(now: now) {
                ProgressView(value: f).progressViewStyle(.linear).tint(model.tint).accessibilityHidden(true)
            }
            if !model.activity.actions.isEmpty { OwnWingLiveButtons(model: model) }
        }
        .padding(16)
        .accessibilityElement(children: .contain)
    }
}

struct MacLiveLabel: View {
    let live: LiveCenter

    var body: some View {
        if let first = live.shown.first {
            let model = OwnWingLiveModel(ext: first.ext, state: first.state)
            // the counter as plain text from the clock: a time-driven view (a timer text, a TimelineView) in the menu bar
            // makes SwiftUI redraw the status item without end, and the app hangs
            HStack(spacing: 4) {
                Image(systemName: model.symbol)
                if model.activity.timer != nil {
                    Text(verbatim: model.still(now: MacLiveClock.shared.now) ?? "").monospacedDigit()
                }
            }
        } else {
            Image(systemName: "circle.dotted")
        }
    }
}

#if DEBUG
/// The menu bar item (as the menu bar draws it, on a strip) over its open menu: what a screenshot can't reach in the
/// real menu bar (dev route `ext/<id>/menubar`).
struct MacLiveDev: View {
    static let sceneID = "dev-live"
    let live: LiveCenter

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Spacer()
                MacLiveLabel(live: live)
                    .font(.system(size: 13, weight: .medium))
                    .padding(.horizontal, 10).padding(.vertical, 4)
                    .background(.quaternary, in: RoundedRectangle(cornerRadius: 6))
            }
            .padding(8)
            .background(.bar)
            MacLiveMenu(live: live)
                .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 12))
                .padding(12)
        }
        .task {
            // the live document comes when the extension's screen has appeared; ask again to be sure
            for _ in 0..<5 where live.shown.isEmpty {
                live.refreshAll()
                try? await Task.sleep(for: .seconds(1))
            }
        }
    }
}
#endif

struct MacLiveMenu: View {
    let live: LiveCenter
    @Environment(AppModel.self) private var app
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(live.shown) { item in
                let model = OwnWingLiveModel(ext: item.ext, state: item.state)
                VStack(alignment: .leading, spacing: 6) {
                    Text(verbatim: item.name)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 16)
                        .padding(.top, 12)
                    MacLiveFace(model: model)
                        .padding(.top, -10)
                    Button {
                        show(item.ext, at: model.activity.open)
                    } label: {
                        Label(t("ios.mac.live.open", "Open {app}", ["app": item.name]), systemImage: "macwindow")
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .buttonStyle(.borderless)
                    .padding(.horizontal, 16)
                    .padding(.bottom, 12)
                }
                if item.id != live.shown.last?.id { Divider() }
            }
        }
        .frame(width: 340)
    }

    /// The extension's screen in the window in front, or a new window when none is open.
    func show(_ ext: String, at path: String?) {
        app.openLive(ext: ext, path: path)
        if !NSApp.windows.contains(where: { $0.isVisible && $0.canBecomeMain }) { openWindow(id: MacWindow.sceneID) }
        NSApp.activate()
    }
}
