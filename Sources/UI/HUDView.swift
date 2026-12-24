import AppKit
import SwiftUI

struct VisualEffectBackdrop: NSViewRepresentable {
    var material: NSVisualEffectView.Material = .hudWindow
    var blendingMode: NSVisualEffectView.BlendingMode = .behindWindow

    func makeNSView(context: Context) -> NSVisualEffectView {
        let v = NSVisualEffectView()
        v.material = material
        v.blendingMode = blendingMode
        v.state = .active
        v.isEmphasized = true
        return v
    }

    func updateNSView(_ nsView: NSVisualEffectView, context: Context) {
        nsView.material = material
        nsView.blendingMode = blendingMode
    }
}

/// Uses AppKit vibrancy at runtime and a pure SwiftUI frosted surface during high-DPI vector screenshot capture.
struct HUDGlassBackground: View {
    var tintOpacity: Double = 0.44

    private var isScreenshotMode: Bool {
        ProcessInfo.processInfo.environment["QUOTABAR_SCREENSHOT_MODE"] == "1"
    }

    var body: some View {
        ZStack {
            if isScreenshotMode {
                LinearGradient(
                    colors: [
                        Color(red: 0.11, green: 0.13, blue: 0.18).opacity(0.92),
                        Color(red: 0.08, green: 0.10, blue: 0.14).opacity(0.94)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
            } else {
                VisualEffectBackdrop(material: .hudWindow)
                Color.black.opacity(tintOpacity)
            }
        }
    }
}

extension Color {
    init(hex: UInt32) {
        let r = Double((hex >> 16) & 0xFF) / 255.0
        let g = Double((hex >> 8) & 0xFF) / 255.0
        let b = Double(hex & 0xFF) / 255.0
        self.init(red: r, green: g, blue: b)
    }

    static func quotaHealth(_ percentLeft: Double) -> Color {
        if percentLeft >= 45 {
            return Color(red: 0.24, green: 0.84, blue: 0.56) // Crisp Emerald
        } else if percentLeft >= 20 {
            return Color(red: 0.98, green: 0.72, blue: 0.22) // Warm Amber
        } else {
            return Color(red: 0.98, green: 0.38, blue: 0.38) // Alert Coral
        }
    }
}

// MARK: - Tactile Interactive Control Button

enum TactileHoverEffect {
    case rotateClockwise
    case nudgeDown
    case nudgeUp
    case subtleLift
}

struct TactileIconButton: View {
    let icon: Image
    let tooltip: String
    var size: CGFloat = 24
    var iconSize: CGFloat = 10.5
    var tint: Color = .white
    var isActive: Bool = false
    var hoverEffect: TactileHoverEffect = .subtleLift
    var isSpinning: Bool = false
    var action: () -> Void

    @State private var isHovered = false
    @State private var isPressed = false

    var body: some View {
        Button(action: action) {
            icon
                .font(.system(size: iconSize, weight: .semibold))
                .frame(width: iconSize, height: iconSize)
                .foregroundStyle(iconColor)
                .rotationEffect(rotationAngle)
                .offset(y: hoverOffsetY)
                .frame(width: size, height: size)
                .background(Circle().fill(bgColor))
                .overlay(Circle().strokeBorder(borderColor, lineWidth: isHovered ? 0.9 : 0.5))
                .shadow(color: isHovered ? tint.opacity(0.24) : .clear, radius: isHovered ? 5 : 0)
                .scaleEffect(scaleValue)
                .animation(.spring(response: 0.22, dampingFraction: 0.68), value: isHovered)
                .animation(.spring(response: 0.14, dampingFraction: 0.6), value: isPressed)
                .animation(spinAnimation, value: isSpinning)
                .contentShape(Circle())
        }
        .buttonStyle(PressTrackingButtonStyle(isPressed: $isPressed))
        .onHover { hovering in
            isHovered = hovering
            if hovering {
                NSCursor.pointingHand.push()
            } else {
                NSCursor.pop()
            }
        }
        .accessibilityLabel(tooltip)
        .help(tooltip)
    }

    private var iconColor: Color {
        (isHovered || isActive) ? tint : tint.opacity(0.62)
    }

    private var bgColor: Color {
        if isPressed { return Color.white.opacity(0.24) }
        if isHovered { return Color.white.opacity(0.18) }
        if isActive  { return tint.opacity(0.16) }
        return Color.white.opacity(0.05)
    }

    private var borderColor: Color {
        if isHovered { return tint.opacity(0.48) }
        if isActive  { return tint.opacity(0.28) }
        return Color.white.opacity(0.10)
    }

    private var scaleValue: CGFloat {
        if isPressed { return 0.88 }
        if isHovered { return 1.12 }
        return 1.0
    }

    private var spinAnimation: Animation {
        isSpinning
            ? .linear(duration: 0.85).repeatForever(autoreverses: false)
            : .spring(response: 0.26, dampingFraction: 0.7)
    }

    private var rotationAngle: Angle {
        if isSpinning { return .degrees(360) }
        if isHovered && hoverEffect == .rotateClockwise { return .degrees(36) }
        return .zero
    }

    private var hoverOffsetY: CGFloat {
        guard isHovered else { return 0 }
        switch hoverEffect {
        case .nudgeDown: return 1.5
        case .nudgeUp: return -1.5
        case .subtleLift: return -0.8
        case .rotateClockwise: return 0
        }
    }
}

// MARK: - Hover Status Pill (Running + Completed Unread)

private struct StatusPillsCluster: View {
    let badge: AgentTaskBadge
    let isActivePopover: Bool
    var compact: Bool = false
    let onHover: (Bool) -> Void

    @State private var isHovered = false

    var body: some View {
        let runningCount = badge.runningCount
        let finishedCount = badge.completedCount + badge.unreadCompletedCount
        HStack(spacing: 4) {
            if runningCount > 0 {
                SingleStatusPill(
                    isRunning: true,
                    text: compact ? "\(runningCount)" : "\(runningCount) running",
                    highlighted: isHovered || isActivePopover
                )
            }
            if finishedCount > 0 {
                SingleStatusPill(
                    isRunning: false,
                    text: compact ? "\(finishedCount)" : "\(finishedCount) done",
                    highlighted: isHovered || isActivePopover
                )
            }
        }
        .scaleEffect(isHovered ? 1.05 : 1.0)
        .animation(.spring(response: 0.2, dampingFraction: 0.7), value: isHovered)
        .contentShape(Rectangle())
        .onHover { hovering in
            isHovered = hovering
            onHover(hovering)
        }
        .fixedSize()
    }
}

private struct SingleStatusPill: View {
    let isRunning: Bool
    let text: String
    let highlighted: Bool

    var body: some View {
        let accent = isRunning
            ? Color(red: 0.38, green: 0.78, blue: 1.0)
            : Color(red: 0.26, green: 0.88, blue: 0.58)
        let fg = isRunning
            ? Color(red: 0.66, green: 0.90, blue: 1.0)
            : Color(red: 0.38, green: 0.94, blue: 0.68)

        HStack(spacing: 3) {
            if isRunning {
                Circle()
                    .fill(accent)
                    .frame(width: 5.5, height: 5.5)
                    .shadow(color: accent.opacity(0.8), radius: 3)
            } else {
                Image(systemName: "checkmark")
                    .font(.system(size: 7.5, weight: .bold))
                    .foregroundStyle(fg)
            }
            Text(text)
                .font(.system(size: 9.5, weight: .semibold, design: .rounded))
                .foregroundStyle(fg)
                .lineLimit(1)
                .fixedSize()
        }
        .padding(.horizontal, 5.5)
        .padding(.vertical, 2)
        .background(Capsule().fill(accent.opacity(highlighted ? 0.30 : 0.16)))
        .overlay(Capsule().strokeBorder(accent.opacity(highlighted ? 0.60 : 0.26), lineWidth: 0.7))
        .fixedSize()
    }
}

// MARK: - Dedicated Floating Layer Content for Task Details Popover

struct TaskPopoverContentView: View {
    @ObservedObject var store: HUDStore

    var body: some View {
        let filterID = store.activePopoverProviderID ?? "all"
        let items = store.activeTasks(for: filterID)
        let unreadInScope = items.filter { $0.status == .completedUnread }.count

        VStack(alignment: .leading, spacing: 7) {
            HStack(spacing: 6) {
                if filterID != "all" {
                    BrandIconView(providerID: filterID, size: 13)
                }
                Text(titleText(for: filterID))
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.88))
                    .lineLimit(1)

                Spacer()

                if unreadInScope > 0 {
                    Button("Mark all read") {
                        store.markAllTasksRead(for: filterID)
                    }
                    .buttonStyle(.plain)
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(Color(red: 0.32, green: 0.92, blue: 0.64))
                }
            }

            if items.isEmpty {
                Text("No recent tasks")
                    .font(.system(size: 10.5))
                    .foregroundStyle(.white.opacity(0.5))
                    .padding(.vertical, 4)
            } else if items.count > 5 {
                ScrollView {
                    taskRows(items)
                }
                .frame(height: 234)
            } else {
                taskRows(items)
            }
        }
        .padding(11)
        .frame(width: 360)
        .background(HUDGlassBackground(tintOpacity: 0.52))
        .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 13, style: .continuous)
                .strokeBorder(
                    LinearGradient(
                        colors: [Color.white.opacity(0.28), Color.white.opacity(0.10)],
                        startPoint: .top,
                        endPoint: .bottom
                    ),
                    lineWidth: 0.8
                )
        )
        .preferredColorScheme(.dark)
        .onHover { hovering in
            store.hoverTaskPopover(hovering: hovering)
        }
        .fixedSize()
    }

    private func taskRows(_ items: [AgentTask]) -> some View {
        VStack(spacing: 7) {
            ForEach(items) { task in
                TaskDetailRowView(task: task, now: store.tick) {
                    store.markTaskRead(task)
                }
            }
        }
    }

    private func titleText(for filterID: String) -> String {
        if filterID == "all" { return "Tasks" }
        return "\(ProviderRegistry.metadata(for: filterID).displayName) Tasks"
    }
}

private struct TaskDetailRowView: View {
    let task: AgentTask
    let now: Date
    let onMarkRead: () -> Void

    var body: some View {
        HStack(spacing: 7) {
            BrandIconView(providerID: task.providerID, size: 14)

            Circle()
                .fill(statusColor)
                .frame(width: 6, height: 6)
                .shadow(color: statusColor.opacity(0.6), radius: 2.5)

            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(task.title)
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.95))
                        .lineLimit(1)
                    if task.status.isFinished {
                        Spacer(minLength: 0)
                        Text(task.updatedAt, format: .dateTime.hour().minute().second())
                            .font(.system(size: 9, design: .rounded).monospacedDigit())
                            .foregroundStyle(.white.opacity(0.62))
                            .fixedSize()
                    }
                }

                HStack(spacing: 5) {
                    Text(task.status.badgeText)
                        .foregroundStyle(statusColor)
                        .fixedSize(horizontal: true, vertical: false)

                    if let ws = task.workspaceName, !ws.isEmpty {
                        Text("· \(ws)")
                            .foregroundStyle(.white.opacity(0.46))
                    }

                    if let tok = task.formattedTokens {
                        Text("· \(tok)")
                            .fixedSize()
                            .foregroundStyle(.white.opacity(0.46))
                    } else if !task.status.isFinished {
                        Text("· \(task.relativeAgeText(now: now))")
                            .foregroundStyle(.white.opacity(0.46))
                    }
                }
                .font(.system(size: 9.5, design: .rounded))
                .lineLimit(1)
            }

            .frame(maxWidth: .infinity, alignment: .leading)
            .help("\(task.title)\n\(task.updatedAt.formatted(date: .abbreviated, time: .standard)) · \(task.threadID.suffix(6))")

            if task.status.isFinished {
                Button(action: onMarkRead) {
                    HStack(spacing: 2.5) {
                        Image(systemName: "checkmark")
                            .font(.system(size: 8, weight: .bold))
                        Text(task.status == .completed ? "Dismiss" : "Mark read")
                            .font(.system(size: 9.5, weight: .medium))
                    }
                    .foregroundStyle(.white.opacity(0.72))
                    .padding(.horizontal, 6.5)
                    .padding(.vertical, 3)
                    .background(Capsule().fill(Color.white.opacity(0.09)))
                    .overlay(Capsule().strokeBorder(Color.white.opacity(0.18), lineWidth: 0.6))
                }
                .buttonStyle(.plain)
                .help(task.status == .completed ? "Dismiss this task" : "Mark this task as read")
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 6.5)
        .background(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(statusColor.opacity(0.09))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .strokeBorder(statusColor.opacity(0.24), lineWidth: 0.6)
        )
    }

    private var statusColor: Color {
        task.status == .running
            ? Color(red: 0.35, green: 0.78, blue: 1.0)
            : Color(red: 0.26, green: 0.88, blue: 0.58)
    }
}

// MARK: - Root HUD View

struct HUDRootView: View {
    @ObservedObject var store: HUDStore

    var body: some View {
        Group {
            switch store.layoutMode {
            case .pill:
                PillHUDView(store: store)
            case .card:
                CardHUDView(store: store)
            }
        }
        .preferredColorScheme(.dark)
        .contextMenu {
            HUDContextMenu(store: store)
        }
    }
}

// Draw the small HUD mark at display resolution using the 100-unit grid in docs/assets/quotabar.svg.
struct QuotaBarMark: View {
    var body: some View {
        Canvas { context, size in
            let scale = min(size.width, size.height) / 100
            context.scaleBy(x: scale, y: scale)
            let center = CGPoint(x: 48, y: 46)
            var q = Path()
            q.addArc(center: center, radius: 41, startAngle: .degrees(76), endAngle: .degrees(35), clockwise: false)
            q.addLine(to: CGPoint(x: 74.4, y: 61.5))
            q.addArc(center: center, radius: 26.5, startAngle: .degrees(36), endAngle: .degrees(91), clockwise: true)
            q.closeSubpath()
            q.move(to: CGPoint(x: 52.5, y: 65))
            q.addLine(to: CGPoint(x: 72, y: 65))
            q.addLine(to: CGPoint(x: 94, y: 91))
            q.addLine(to: CGPoint(x: 74.5, y: 91))
            q.closeSubpath()

            let sea = Gradient(colors: [Color(hex: 0x6FE6DF), Color(hex: 0x29BCBC)])
            context.fill(q, with: .linearGradient(sea, startPoint: .zero, endPoint: CGPoint(x: 0, y: 91)))
            context.stroke(q, with: .color(Color(hex: 0xABFFF7).opacity(0.6)), style: StrokeStyle(lineWidth: 1, lineJoin: .round))
        }
        .shadow(color: .black.opacity(0.35), radius: 0.6, y: 0.6)
    }
}

private struct IdentitySlot: View {
    @ObservedObject var store: HUDStore
    let size: CGFloat

    var body: some View {
        Group {
            if store.petEnabled {
                PetSpriteView(
                    atlas: store.activePetAtlas,
                    state: store.petAnimationState,
                    size: CGSize(width: size - 4, height: size - 4),
                    onTap: { store.petClicked() },
                    onHoverChange: { store.isPetHovered = $0 }
                )
                .help(store.petStatusDescription)
            } else {
                QuotaBarMark()
                    .frame(width: size - 6, height: size - 6)
                    .accessibilityLabel("QuotaBar")
            }
        }
        .frame(width: size, height: size)
    }
}

// MARK: - Compact Pill Mode

private struct PillHUDView: View {
    @ObservedObject var store: HUDStore
    @State private var hoveredID: String?

    var body: some View {
        HStack(spacing: 7) {
            IdentitySlot(store: store, size: 28)
            Rectangle()
                .fill(Color.white.opacity(0.12))
                .frame(width: 1, height: 16)

            if store.providers.isEmpty {
                HStack(spacing: 6) {
                    Circle()
                        .fill(Color.secondary.opacity(0.6))
                        .frame(width: 6, height: 6)
                    Text("Loading local quotas…")
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .fixedSize()
                }
                .padding(.horizontal, 6)
            } else {
                ForEach(Array(store.providers.enumerated()), id: \.element.id) { index, item in
                    if index > 0 {
                        Rectangle()
                            .fill(Color.white.opacity(0.12))
                            .frame(width: 1, height: 16)
                    }
                    PillProviderSegment(
                        store: store,
                        item: item,
                        isHovered: hoveredID == item.id,
                        onHover: { hovering in
                            withAnimation(.easeOut(duration: 0.14)) {
                                hoveredID = hovering ? item.id : nil
                            }
                            if hovering {
                                NSCursor.pointingHand.push()
                            } else {
                                NSCursor.pop()
                            }
                        },
                        onTap: {
                            ProviderRegistry.openApp(for: item.id)
                        }
                    )
                }
            }

            Rectangle()
                .fill(Color.white.opacity(0.12))
                .frame(width: 1, height: 14)

            HStack(spacing: 4) {
                TactileIconButton(
                    icon: Image(systemName: store.justRefreshed ? "checkmark" : "arrow.clockwise"),
                    tooltip: store.justRefreshed ? "Refreshed" : "Refresh quotas & tasks",
                    size: 22,
                    iconSize: 9.5,
                    tint: store.justRefreshed ? Color(red: 0.24, green: 0.84, blue: 0.56) : .white,
                    hoverEffect: .rotateClockwise,
                    isSpinning: store.isManualRefreshing
                ) {
                    store.triggerManualRefresh()
                }

                TactileIconButton(
                    icon: Image(systemName: "chevron.down"),
                    tooltip: "Expand card view",
                    size: 22,
                    iconSize: 9.5,
                    tint: .white,
                    hoverEffect: .nudgeDown
                ) {
                    store.toggleLayoutMode()
                }
            }
        }
        .padding(.leading, 7)
        .padding(.trailing, 7)
        .padding(.vertical, 5)
        .background(HUDGlassBackground(tintOpacity: 0.38))
        .clipShape(Capsule())
        .overlay(
            Capsule()
                .strokeBorder(
                    LinearGradient(
                        colors: [Color.white.opacity(0.24), Color.white.opacity(0.08)],
                        startPoint: .top,
                        endPoint: .bottom
                    ),
                    lineWidth: 0.75
                )
        )
        .fixedSize()
    }
}

private struct PillProviderSegment: View {
    @ObservedObject var store: HUDStore
    let item: ProviderQuota
    let isHovered: Bool
    let onHover: (Bool) -> Void
    let onTap: () -> Void

    var body: some View {
        HStack(spacing: 5) {
            Button(action: onTap) {
                HStack(spacing: 6) {
                    BrandIconView(providerID: item.id, size: 15)

                    Text(item.shortName)
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.92))
                        .lineLimit(1)
                        .fixedSize()

                    if store.showFiveHour, let shortWin = item.shortWindow {
                        MetricChip(
                            prefix: "5h",
                            percent: shortWin.clampedPercentLeft,
                            prominent: true
                        )
                    }

                    if let longWin = item.longWindow {
                        MetricChip(
                            prefix: "W",
                            percent: longWin.clampedPercentLeft,
                            prominent: !store.showFiveHour || item.shortWindow == nil
                        )
                    }
                }
                .padding(.horizontal, 6)
                .padding(.vertical, 3)
                .background(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(isHovered ? Color.white.opacity(0.14) : Color.clear)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .strokeBorder(isHovered ? Color.white.opacity(0.22) : Color.clear, lineWidth: 0.6)
                )
                .scaleEffect(isHovered ? 1.03 : 1.0)
                .animation(.spring(response: 0.2, dampingFraction: 0.72), value: isHovered)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .onHover(perform: onHover)
            .help(tooltipText)

            if let badge = item.taskBadge {
                StatusPillsCluster(
                    badge: badge,
                    isActivePopover: store.activePopoverProviderID == item.id,
                    compact: true
                ) { hovering in
                    store.hoverTaskTrigger(providerID: item.id, hovering: hovering)
                }
            }
        }
        .fixedSize()
    }

    private var tooltipText: String {
        var lines = ["Click to open \(item.displayName) (source: \(item.sourceKind.rawValue))"]
        if store.showFiveHour, let s = item.shortWindow {
            lines.append("5-hour: \(Int(s.clampedPercentLeft.rounded()))% left · resets in \(s.formattedCountdown)")
        }
        if let w = item.longWindow {
            lines.append("Weekly: \(Int(w.clampedPercentLeft.rounded()))% left · resets in \(w.formattedCountdown)")
        }
        if let cost = item.costSummary?.formattedLine {
            lines.append(cost)
        }
        return lines.joined(separator: "\n")
    }
}

private struct MetricChip: View {
    let prefix: String
    let percent: Double
    let prominent: Bool

    var body: some View {
        HStack(spacing: 3) {
            Circle()
                .fill(Color.quotaHealth(percent))
                .frame(width: 5, height: 5)
            Text(prefix)
                .font(.system(size: 9.5, weight: .medium))
                .foregroundStyle(.white.opacity(0.48))
                .lineLimit(1)
                .fixedSize()
            Text("\(Int(percent.rounded()))%")
                .font(.system(size: 11.5, weight: prominent ? .semibold : .medium, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(prominent ? .white : .white.opacity(0.76))
                .lineLimit(1)
                .fixedSize()
        }
        .fixedSize()
    }
}

// MARK: - Expanded Card Mode

private struct CardHUDView: View {
    @ObservedObject var store: HUDStore

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                IdentitySlot(store: store, size: 36)

                VStack(alignment: .leading, spacing: 3) {
                    Text("QuotaBar")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.95))
                        .lineLimit(1)
                        .fixedSize()

                    Text(headerSubtitle)
                        .font(.system(size: 10))
                        .foregroundStyle(.white.opacity(0.48))
                        .lineLimit(1)
                }

                Spacer()

                HStack(spacing: 5) {
                    TactileIconButton(
                        icon: Image.companion.resizable(),
                        tooltip: store.petEnabled ? "Show QuotaBar logo" : "Show pet",
                        size: 24,
                        iconSize: 14,
                        tint: store.petEnabled ? Color(hex: 0x48D5D1) : .white,
                        isActive: store.petEnabled,
                        hoverEffect: .subtleLift
                    ) {
                        store.togglePet()
                    }
                    .disabled(store.activePetAtlas == nil)

                    TactileIconButton(
                        icon: Image(systemName: store.justRefreshed ? "checkmark" : "arrow.clockwise"),
                        tooltip: store.justRefreshed ? "Refreshed" : "Refresh quotas & tasks",
                        size: 24,
                        iconSize: 10,
                        tint: store.justRefreshed ? Color(red: 0.24, green: 0.84, blue: 0.56) : .white,
                        hoverEffect: .rotateClockwise,
                        isSpinning: store.isManualRefreshing
                    ) {
                        store.triggerManualRefresh()
                    }

                    TactileIconButton(
                        icon: Image(systemName: "chevron.up"),
                        tooltip: "Collapse to pill",
                        size: 24,
                        iconSize: 10,
                        tint: .white,
                        hoverEffect: .nudgeUp
                    ) {
                        store.toggleLayoutMode()
                    }
                }
            }

            if store.providers.isEmpty {
                VStack(alignment: .leading, spacing: 4) {
                    Text("No local quota data detected")
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundStyle(.white.opacity(0.82))
                    Text("Reads agy CLI / ~/.codex logs directly, or enable the optional CodexBar shortcut.")
                        .font(.system(size: 10.5))
                        .foregroundStyle(.white.opacity(0.5))
                }
                .padding(.vertical, 6)
            } else {
                ForEach(store.providers) { item in
                    ProviderCardRow(store: store, item: item)
                }
            }
        }
        .padding(12)
        .frame(width: 344)
        .background(HUDGlassBackground(tintOpacity: 0.44))
        .clipShape(RoundedRectangle(cornerRadius: 15, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 15, style: .continuous)
                .strokeBorder(
                    LinearGradient(
                        colors: [Color.white.opacity(0.24), Color.white.opacity(0.08)],
                        startPoint: .top,
                        endPoint: .bottom
                    ),
                    lineWidth: 0.75
                )
        )
        .fixedSize()
    }

    private var headerSubtitle: String {
        if store.petEnabled && store.isPetHovered {
            return store.petStatusDescription
        }
        return "\(store.activeDataSourceLabel) · \(store.relativeUpdatedText)"
    }
}

private struct ProviderCardRow: View {
    @ObservedObject var store: HUDStore
    let item: ProviderQuota
    @State private var isHovered = false

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack(spacing: 7) {
                Button {
                    ProviderRegistry.openApp(for: item.id)
                } label: {
                    HStack(spacing: 7) {
                        BrandIconView(providerID: item.id, size: 16)
                        Text(item.displayName)
                            .font(.system(size: 12.5, weight: .semibold))
                            .foregroundStyle(.white.opacity(0.95))
                            .lineLimit(1)
                            .fixedSize()
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)

                if let badge = item.taskBadge {
                    StatusPillsCluster(
                        badge: badge,
                        isActivePopover: store.activePopoverProviderID == item.id,
                        compact: false
                    ) { hovering in
                        store.hoverTaskTrigger(providerID: item.id, hovering: hovering)
                    }
                }

                Spacer()

                Button {
                    ProviderRegistry.openApp(for: item.id)
                } label: {
                    HStack(spacing: 2) {
                        Text("Open")
                            .font(.system(size: 10, weight: .medium))
                        Image(systemName: "arrow.up.right")
                            .font(.system(size: 8.5, weight: .semibold))
                            .offset(x: isHovered ? 1.5 : 0, y: isHovered ? -1.5 : 0)
                    }
                    .foregroundStyle(.white.opacity(isHovered ? 0.95 : 0.42))
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }

            if store.showFiveHour, let shortWin = item.shortWindow {
                QuotaProgressBarRow(window: shortWin, title: "5-hour")
            }

            if let longWin = item.longWindow {
                QuotaProgressBarRow(window: longWin, title: "Weekly")
            }

            if let costText = item.costSummary?.formattedLine {
                Text(costText)
                    .font(.system(size: 10, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(.white.opacity(0.42))
                    .padding(.top, 1)
            }
        }
        .padding(10)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(Color.white.opacity(isHovered ? 0.11 : 0.06))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .strokeBorder(Color.white.opacity(isHovered ? 0.20 : 0.06), lineWidth: 0.65)
        )
        .animation(.spring(response: 0.2, dampingFraction: 0.72), value: isHovered)
        .onHover { hovering in
            isHovered = hovering
            if hovering {
                NSCursor.pointingHand.push()
            } else {
                NSCursor.pop()
            }
        }
        .onTapGesture {
            ProviderRegistry.openApp(for: item.id)
        }
    }
}

private struct QuotaProgressBarRow: View {
    let window: QuotaWindow
    let title: String

    var body: some View {
        let pct = window.clampedPercentLeft
        let color = Color.quotaHealth(pct)

        VStack(alignment: .leading, spacing: 3.5) {
            HStack(alignment: .firstTextBaseline) {
                Text(title)
                    .font(.system(size: 10.5, weight: .medium))
                    .foregroundStyle(.white.opacity(0.62))

                Spacer()

                if !window.formattedCountdown.isEmpty {
                    Text("Resets in \(window.formattedCountdown)")
                        .font(.system(size: 10, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(.white.opacity(0.44))
                }

                Text("\(Int(pct.rounded()))%")
                    .font(.system(size: 11.5, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(color)
                    .frame(minWidth: 34, alignment: .trailing)
            }

            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(Color.white.opacity(0.11))
                    Capsule()
                        .fill(color)
                        .frame(width: max(4, geo.size.width * CGFloat(pct / 100.0)))
                }
            }
            .frame(height: 4.5)
        }
    }
}

// MARK: - Context Menu

private struct HUDContextMenu: View {
    @ObservedObject var store: HUDStore

    var body: some View {
        Button(store.layoutMode == .pill ? "Switch to Card View" : "Switch to Pill View") {
            store.toggleLayoutMode()
        }

        Button("Refresh Quotas & Tasks") {
            store.triggerManualRefresh()
        }

        if store.totalUnreadTasks > 0 {
            Button("Mark All Tasks Read") {
                store.markAllTasksRead()
            }
        }

        Divider()

        Toggle("Show 5h alongside Weekly", isOn: $store.showFiveHour)
        Menu("Pet") {
            Picker("Pet", selection: $store.petChoice) {
                Text("Default (QuotaBar)").tag(String?.none)
                ForEach(store.availablePets) { pet in
                    Text(pet.displayName).tag(Optional(pet.id))
                }
            }
            .pickerStyle(.inline)
        }

        Toggle("Use CodexBar Optional Shortcut", isOn: $store.useCodexBarShortcut)

        Divider()

        Menu("Opacity") {
            ForEach(HUDOpacityPreset.allCases, id: \.rawValue) { preset in
                Button {
                    store.opacityPreset = preset
                } label: {
                    if store.opacityPreset == preset {
                        Label(preset.title, systemImage: "checkmark")
                    } else {
                        Text(preset.title)
                    }
                }
            }
        }

        Toggle("Float Above Full-Screen Apps", isOn: $store.floatAboveFullScreen)

        Toggle("Launch at Login", isOn: Binding(
            get: { store.launchAtLogin },
            set: { store.setLaunchAtLogin($0) }
        ))

        Divider()

        Button("Open Codex (ChatGPT)") {
            ProviderRegistry.openApp(for: "codex")
        }
        Button("Open Antigravity") {
            ProviderRegistry.openApp(for: "antigravity")
        }

        Divider()

        Button("Quit QuotaBar") {
            NSApp.terminate(nil)
        }
    }
}

extension HUDStore {
    func makePetMenu() -> NSMenu {
        let menu = NSMenu(title: "Pet")
        func add(_ name: String, id: String?) {
            let item = menu.addItem(withTitle: name, action: #selector(choosePet(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = id
            item.state = petChoice == id ? .on : .off
        }
        add("Default (QuotaBar)", id: nil)
        for pet in availablePets { add(pet.displayName, id: pet.id) }
        return menu
    }

    @objc private func choosePet(_ sender: NSMenuItem) {
        petChoice = sender.representedObject as? String
    }
}
