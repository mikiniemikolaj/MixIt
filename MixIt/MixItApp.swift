import AppKit
import Combine
import SwiftUI

@main
@MainActor
final class MixItApp: NSObject, NSApplicationDelegate {
    private let model = MixerModel()
    private let output = OutputModel()
    private let hotKeys = HotKeys()
    private let update = AppUpdate()
    private let state = PanelState()
    private var statusItem: NSStatusItem!
    private lazy var panel = makePanel()
    private var closing: Task<Void, Never>?
    private var outsideClicks: Any?
    private var newVersion: AnyCancellable?

    static func main() {
        let app = NSApplication.shared
        let delegate = MixItApp()
        app.delegate = delegate
        withExtendedLifetime(delegate) { app.run() }
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        guard let button = statusItem.button else { return }
        button.target = self
        button.action = #selector(togglePanel)
        button.sendAction(on: .leftMouseDown)
        LoginItem.enableOnFirstLaunch()
        hotKeys.start { [weak self] action in self?.perform(action) }
        newVersion = update.announcement.sink { [weak button] version in
            button?.image = MenuBarIcon.image(newVersion: version)
            button?.toolTip = MenuBarIcon.hint(newVersion: version)
        }
        update.start()
    }

    private func perform(_ action: HotKeys.Action) {
        switch action {
        case .panel:
            togglePanel()
        case .profile(let index):
            guard model.profiles.indices.contains(index) else { return }
            model.apply(model.profiles[index])
        }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        openPanel()
        return false
    }

    @objc private func togglePanel() {
        state.isShown ? closePanel() : openPanel()
    }

    private func openPanel() {
        guard !state.isShown, let button = statusItem.button, let window = button.window,
              let screen = window.screen ?? .main else { return }
        closing?.cancel()
        model.refresh()
        update.refresh()
        let icon = window.convertToScreen(button.convert(button.bounds, to: nil))
        let area = screen.visibleFrame
        let height = icon.minY - area.minY
        let content = NSHostingView(rootView: MixerView(model: model, output: output, hotKeys: hotKeys, update: update, panel: state, availableHeight: height))
        content.sizingOptions = []
        panel.contentView = content

        let width = MixerView.width
        let x = max(area.minX, min(icon.midX - width / 2, area.maxX - width))
        panel.setFrame(NSRect(x: x, y: area.minY, width: width, height: height), display: true)
        panel.makeKeyAndOrderFront(nil)
        state.isShown = true
        button.highlight(true)
        DispatchQueue.main.async { [weak self] in
            guard let self, state.isShown else { return }
            model.recheck()
            model.setMetering(true)
        }
        outsideClicks = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in
            MainActor.assumeIsolated { self?.closePanel() }
        }
    }

    private func closePanel() {
        guard state.isShown else { return }
        state.isShown = false
        model.setEditing(false)
        model.setMetering(false)
        if let outsideClicks { NSEvent.removeMonitor(outsideClicks) }
        outsideClicks = nil
        statusItem.button?.highlight(false)
        closing = Task { [weak self] in
            try? await Task.sleep(for: .seconds(PanelState.closingTime + 0.05))
            guard !Task.isCancelled, let self else { return }
            panel.orderOut(nil)
            panel.contentView = nil
        }
    }

    private func makePanel() -> NSPanel {
        let panel = MenuPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: true)
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.level = .popUpMenu
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel.onEscape = { [weak self] in self?.closePanel() }
        return panel
    }
}

private final class MenuPanel: NSPanel {
    var onEscape: (() -> Void)?
    override var canBecomeKey: Bool { true }
    override func cancelOperation(_ sender: Any?) { onEscape?() }
}
