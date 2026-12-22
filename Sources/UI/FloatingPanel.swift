import AppKit
import SwiftUI

/// Non-activating always-on-top floating HUD panel with native vibrancy and persistent screen position.
final class FloatingPanel: NSPanel {
    private let positionKey = "QuotaBar.windowOrigin"

    init(rootView: some View) {
        super.init(
            contentRect: NSRect(x: 0, y: 0, width: 340, height: 42),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )

        isOpaque = false
        backgroundColor = .clear
        hasShadow = true
        isFloatingPanel = true
        isMovableByWindowBackground = true
        hidesOnDeactivate = false
        acceptsMouseMovedEvents = true
        titleVisibility = .hidden
        titlebarAppearsTransparent = true
        animationBehavior = .none

        collectionBehavior = [
            .canJoinAllSpaces,
            .fullScreenAuxiliary,
            .stationary,
            .ignoresCycle
        ]

        let hostingView = NSHostingView(rootView: rootView)
        hostingView.translatesAutoresizingMaskIntoConstraints = false
        contentView = hostingView

        NotificationCenter.default.addObserver(
            self,
            selector: #selector(windowDidMoveNotification),
            name: NSWindow.didMoveNotification,
            object: self
        )
    }

    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }

    func applyWindowSettings(floatAboveFullScreen: Bool, opacity: Double) {
        level = floatAboveFullScreen ? .statusBar : .floating
        alphaValue = opacity
    }

    func resizeToFitContent(animated: Bool = false) {
        guard let contentView else { return }
        contentView.invalidateIntrinsicContentSize()
        contentView.layoutSubtreeIfNeeded()
        let fitting = contentView.fittingSize
        guard fitting.width > 10, fitting.height > 10 else { return }

        let oldFrame = frame
        let newOrigin = NSPoint(
            x: oldFrame.maxX - fitting.width,
            y: oldFrame.maxY - fitting.height
        )
        var target = NSRect(origin: newOrigin, size: fitting)
        target = clampToVisibleScreen(target)
        setFrame(target, display: true, animate: animated)
    }

    func restoreOrPlaceDefaultPosition() {
        resizeToFitContent(animated: false)
        if let saved = UserDefaults.standard.string(forKey: positionKey) {
            let pt = NSPointFromString(saved)
            var candidate = NSRect(origin: pt, size: frame.size)
            candidate = clampToVisibleScreen(candidate)
            setFrameOrigin(candidate.origin)
            return
        }

        if let screen = NSScreen.main ?? NSScreen.screens.first {
            let vis = screen.visibleFrame
            let margin: CGFloat = 18
            let x = vis.maxX - frame.width - margin
            let y = vis.maxY - frame.height - margin
            setFrameOrigin(NSPoint(x: x, y: y))
        }
    }

    private func clampToVisibleScreen(_ rect: NSRect) -> NSRect {
        let screen = NSScreen.screens.first(where: { $0.frame.intersects(rect) })
            ?? NSScreen.main
            ?? NSScreen.screens.first
        guard let vis = screen?.visibleFrame else { return rect }
        var out = rect
        let pad: CGFloat = 6
        out.origin.x = min(max(out.origin.x, vis.minX + pad), vis.maxX - out.width - pad)
        out.origin.y = min(max(out.origin.y, vis.minY + pad), vis.maxY - out.height - pad)
        return out
    }

    @objc private func windowDidMoveNotification() {
        UserDefaults.standard.set(NSStringFromPoint(frame.origin), forKey: positionKey)
    }
}

/// Independent floating popover layer that appears adjacent to the hovered status pill
/// without ever shifting or resizing the main HUD panel.
final class TaskPopoverPanel: NSPanel {
    init(rootView: some View) {
        super.init(
            contentRect: NSRect(x: 0, y: 0, width: 296, height: 120),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )

        isOpaque = false
        backgroundColor = .clear
        hasShadow = true
        isFloatingPanel = true
        hidesOnDeactivate = false
        acceptsMouseMovedEvents = true
        animationBehavior = .utilityWindow

        collectionBehavior = [
            .canJoinAllSpaces,
            .fullScreenAuxiliary,
            .stationary,
            .ignoresCycle
        ]

        let hostingView = NSHostingView(rootView: rootView)
        hostingView.translatesAutoresizingMaskIntoConstraints = false
        contentView = hostingView
    }

    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }

    func showAdjacent(
        to parentFrame: NSRect,
        mouseLocation: NSPoint,
        preferSidePlacement: Bool,
        floatAboveFullScreen: Bool,
        opacity: Double
    ) {
        level = floatAboveFullScreen ? .popUpMenu : .floating
        alphaValue = opacity

        guard let contentView else { return }
        contentView.invalidateIntrinsicContentSize()
        contentView.layoutSubtreeIfNeeded()
        let size = contentView.fittingSize
        guard size.width > 10, size.height > 10 else { return }

        let screen = NSScreen.screens.first(where: { $0.frame.intersects(parentFrame) })
            ?? NSScreen.main
            ?? NSScreen.screens.first
        let vis = screen?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)
        let gap: CGFloat = 8
        let pad: CGFloat = 8

        var origin: NSPoint

        if preferSidePlacement {
            // Card mode: pop neatly beside the card (prefer left when card sits on right half of screen)
            let spaceLeft = parentFrame.minX - vis.minX
            let spaceRight = vis.maxX - parentFrame.maxX
            let x: CGFloat
            if spaceLeft >= size.width + gap + pad {
                x = parentFrame.minX - size.width - gap
            } else if spaceRight >= size.width + gap + pad {
                x = parentFrame.maxX + gap
            } else {
                x = min(max(parentFrame.maxX - size.width, vis.minX + pad), vis.maxX - size.width - pad)
            }
            // Align vertically near the mouse cursor, clamped to visible screen
            let rawY = mouseLocation.y - size.height * 0.5
            let y = min(max(rawY, vis.minY + pad), vis.maxY - size.height - pad)
            origin = NSPoint(x: x, y: y)
        } else {
            // Pill mode: pop directly below (or above if near screen bottom) centered around the hovered pill
            let spaceBelow = parentFrame.minY - vis.minY
            let y: CGFloat
            if spaceBelow >= size.height + gap + pad {
                y = parentFrame.minY - size.height - gap
            } else {
                y = parentFrame.maxY + gap
            }
            let rawX = mouseLocation.x - size.width * 0.5
            let x = min(max(rawX, vis.minX + pad), vis.maxX - size.width - pad)
            origin = NSPoint(x: x, y: y)
        }

        setFrame(NSRect(origin: origin, size: size), display: true, animate: false)
        orderFrontRegardless()
    }
}
