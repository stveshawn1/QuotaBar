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
            button.image = NSImage(systemSymbolName: "gauge.with.dots.needle.67percent", accessibilityDescription: "QuotaBar")
            button.image?.isTemplate = true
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

    @objc private func togglePet() {
        store.petEnabled.toggle()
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

        let showTitle = panel.isVisible ? "隐藏悬浮窗" : "显示悬浮窗"
        menu.addItem(withTitle: showTitle, action: #selector(toggleHUDVisibility), keyEquivalent: "")

        let modeTitle = store.layoutMode == .pill ? "切换为详细卡片" : "切换为极简胶囊条"
        menu.addItem(withTitle: modeTitle, action: #selector(toggleLayoutMode), keyEquivalent: "")

        menu.addItem(withTitle: "立即刷新额度与任务", action: #selector(refreshNow), keyEquivalent: "r")
        menu.addItem(withTitle: "重置悬浮窗位置（右上角）", action: #selector(resetPosition), keyEquivalent: "")

        let petItem = NSMenuItem(title: "显示桌面宠物", action: #selector(togglePet), keyEquivalent: "")
        petItem.state = store.petEnabled ? .on : .off
        menu.addItem(petItem)

        let shortcutItem = NSMenuItem(title: "使用 CodexBar 可选快捷数据", action: #selector(toggleCodexBarShortcut), keyEquivalent: "")
        shortcutItem.state = store.useCodexBarShortcut ? .on : .off
        menu.addItem(shortcutItem)

        menu.addItem(.separator())

        let loginItem = NSMenuItem(title: "开机自动启动", action: #selector(toggleLaunchAtLogin), keyEquivalent: "")
        loginItem.state = store.launchAtLogin ? .on : .off
        menu.addItem(loginItem)

        menu.addItem(.separator())
        menu.addItem(withTitle: "退出 QuotaBar", action: #selector(quitApp), keyEquivalent: "q")
    }
}

// MARK: - Entry Point

MainActor.assumeIsolated {
    let app = NSApplication.shared
    let delegate = AppDelegate()
    app.delegate = delegate
    app.run()
}
