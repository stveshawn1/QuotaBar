import AppKit
import SwiftUI

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var store: HUDStore!
    private var panel: FloatingPanel!
    private var taskPopoverPanel: TaskPopoverPanel!
    private var statusItem: NSStatusItem!

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)

        store = HUDStore()
        panel = FloatingPanel(rootView: HUDRootView(store: store))
        taskPopoverPanel = TaskPopoverPanel(rootView: TaskPopoverContentView(store: store))

        store.onLayoutChanged = { [weak self] in
            // Allow SwiftUI one layout pass to settle intrinsic sizing before snapping window frame.
            DispatchQueue.main.async {
                self?.panel.resizeToFitContent(animated: false)
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.04) {
                    self?.panel.resizeToFitContent(animated: false)
                }
            }
        }

        store.onAppearanceChanged = { [weak self] in
            guard let self else { return }
            self.panel.applyWindowSettings(
                floatAboveFullScreen: self.store.floatAboveFullScreen,
                opacity: self.store.opacityPreset.rawValue
            )
            if self.taskPopoverPanel.isVisible {
                self.updateTaskPopover(providerID: self.store.activePopoverProviderID)
            }
        }

        store.onPopoverStateChanged = { [weak self] providerID in
            DispatchQueue.main.async {
                self?.updateTaskPopover(providerID: providerID)
            }
        }

        panel.applyWindowSettings(
            floatAboveFullScreen: store.floatAboveFullScreen,
            opacity: store.opacityPreset.rawValue
        )
        panel.restoreOrPlaceDefaultPosition()
        panel.orderFrontRegardless()

        setupStatusItem()
    }

    private func updateTaskPopover(providerID: String?) {
        guard let providerID,
              panel.isVisible,
              !store.activeTasks(for: providerID).isEmpty else {
            taskPopoverPanel.orderOut(nil)
            return
        }

        taskPopoverPanel.showAdjacent(
            to: panel.frame,
            mouseLocation: store.lastHoverMouseLocation,
            preferSidePlacement: store.layoutMode == .card,
            floatAboveFullScreen: store.floatAboveFullScreen,
            opacity: min(1.0, store.opacityPreset.rawValue + 0.04)
        )
    }

    private func setupStatusItem() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        if let button = statusItem.button {
            if let url = Bundle.main.url(forResource: "Brand-ProviderIcon-quotabar", withExtension: "png", subdirectory: "Icons"),
               let mark = NSImage(contentsOf: url) {
                mark.size = NSSize(width: 18, height: 18)
                mark.isTemplate = true
                button.image = mark
            } else {
                button.title = "Q"
            }
            button.setAccessibilityLabel("QuotaBar")
        }
        let menu = NSMenu()
        menu.delegate = self
        statusItem.menu = menu
    }

    @objc private func toggleHUDVisibility() {
        if panel.isVisible {
            taskPopoverPanel.orderOut(nil)
            panel.orderOut(nil)
        } else {
            panel.orderFrontRegardless()
        }
    }

    @objc private func toggleLayoutMode() {
        store.toggleLayoutMode()
    }

    @objc private func refreshNow() {
        store.triggerManualRefresh()
    }

    @objc private func resetPosition() {
        UserDefaults.standard.removeObject(forKey: "QuotaBar.windowOrigin")
        taskPopoverPanel.orderOut(nil)
        panel.restoreOrPlaceDefaultPosition()
        panel.orderFrontRegardless()
    }

    @objc private func toggleFiveHour() {
        store.showFiveHour.toggle()
    }

    @objc private func toggleCodexBarShortcut() {
        store.useCodexBarShortcut.toggle()
    }

    @objc private func toggleLaunchAtLogin() {
        store.setLaunchAtLogin(!store.launchAtLogin)
    }

    @objc private func quitApp() {
        NSApp.terminate(nil)
    }
}

extension AppDelegate: NSMenuDelegate {
    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()

        let showTitle = panel.isVisible ? "Hide Floating HUD" : "Show Floating HUD"
        menu.addItem(withTitle: showTitle, action: #selector(toggleHUDVisibility), keyEquivalent: "")

        let modeTitle = store.layoutMode == .pill ? "Switch to Card View" : "Switch to Pill View"
        menu.addItem(withTitle: modeTitle, action: #selector(toggleLayoutMode), keyEquivalent: "")

        menu.addItem(withTitle: "Refresh Quotas & Tasks", action: #selector(refreshNow), keyEquivalent: "r")
        menu.addItem(withTitle: "Reset Position (Top-Right)", action: #selector(resetPosition), keyEquivalent: "")

        let quotaItem = NSMenuItem(title: "Show 5h alongside Weekly", action: #selector(toggleFiveHour), keyEquivalent: "")
        quotaItem.state = store.showFiveHour ? .on : .off
        menu.addItem(quotaItem)

        let petItem = NSMenuItem(title: "Pet", action: nil, keyEquivalent: "")
        petItem.submenu = store.makePetMenu()
        menu.addItem(petItem)

        let shortcutItem = NSMenuItem(title: "Use CodexBar Optional Shortcut", action: #selector(toggleCodexBarShortcut), keyEquivalent: "")
        shortcutItem.state = store.useCodexBarShortcut ? .on : .off
        menu.addItem(shortcutItem)

        menu.addItem(.separator())

        let loginItem = NSMenuItem(title: "Launch at Login", action: #selector(toggleLaunchAtLogin), keyEquivalent: "")
        loginItem.state = store.launchAtLogin ? .on : .off
        menu.addItem(loginItem)

        menu.addItem(.separator())
        menu.addItem(withTitle: "Quit QuotaBar", action: #selector(quitApp), keyEquivalent: "q")
    }
}

// MARK: - Entry Point

MainActor.assumeIsolated {
    let app = NSApplication.shared
    let delegate = AppDelegate()
    app.delegate = delegate
    app.run()
}
