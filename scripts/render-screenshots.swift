import AppKit
import SwiftUI

/// Renders authentic 2x Retina screenshots of the actual QuotaBar SwiftUI views
/// seeded with realistic, sanitized demo data (never personal user transcripts).
@MainActor
@main
struct ScreenshotGenerator {
    static func main() {
        let app = NSApplication.shared
        app.setActivationPolicy(.prohibited)

        let outDir = URL(fileURLWithPath: CommandLine.arguments.dropFirst().first ?? "docs/assets", isDirectory: true)
        try? FileManager.default.createDirectory(at: outDir, withIntermediateDirectories: true)

        let now = Date()

        let demoTasks: [AgentTask] = [
            AgentTask(
                id: "antigravity:demo-1",
                providerID: "antigravity",
                threadID: "demo-1",
                title: "Refactor OAuth refresh flow",
                workspaceName: "api-core",
                status: .running,
                updatedAt: now.addingTimeInterval(-12),
                tokensUsed: nil,
                deepLinkURL: nil
            ),
            AgentTask(
                id: "antigravity:demo-2",
                providerID: "antigravity",
                threadID: "demo-2",
                title: "Fix Safari pricing grid",
                workspaceName: "web-app",
                status: .completedUnread,
                updatedAt: now.addingTimeInterval(-95),
                tokensUsed: nil,
                deepLinkURL: nil
            ),
            AgentTask(
                id: "codex:demo-3",
                providerID: "codex",
                threadID: "demo-3",
                title: "Add SQLite WAL fallback unit tests",
                workspaceName: "quotabar",
                status: .running,
                updatedAt: now.addingTimeInterval(-24),
                tokensUsed: 184_000,
                deepLinkURL: nil
            )
        ]

        let demoProviders: [ProviderQuota] = [
            ProviderQuota(
                id: "codex",
                displayName: "Codex",
                shortName: "Codex",
                accentHex: 0x10A37F,
                shortWindow: QuotaWindow(
                    id: "codex-5h", label: "5h", fullTitle: "Session",
                    percentLeft: 92, windowMinutes: 300,
                    resetsAt: now.addingTimeInterval(2 * 3600 + 44 * 60),
                    resetFallbackText: nil
                ),
                longWindow: QuotaWindow(
                    id: "codex-w", label: "W", fullTitle: "Weekly",
                    percentLeft: 64, windowMinutes: 10080,
                    resetsAt: now.addingTimeInterval(4 * 86400 + 6 * 3600),
                    resetFallbackText: nil
                ),
                costSummary: UsageCostSummary(todayCostUSD: nil, last30DaysCostUSD: nil, last30DaysTokens: 1_240_000_000),
                updatedAt: now.addingTimeInterval(-20),
                sourceKind: .direct,
                taskBadge: AgentTaskBadge(runningCount: 1, unreadCompletedCount: 0)
            ),
            ProviderQuota(
                id: "antigravity",
                displayName: "Antigravity",
                shortName: "AGY",
                accentHex: 0x4C8DF6,
                shortWindow: QuotaWindow(
                    id: "agy-5h", label: "5h", fullTitle: "Gemini 5h",
                    percentLeft: 78, windowMinutes: 300,
                    resetsAt: now.addingTimeInterval(3 * 3600 + 52 * 60),
                    resetFallbackText: nil
                ),
                longWindow: QuotaWindow(
                    id: "agy-w", label: "W", fullTitle: "Gemini Weekly",
                    percentLeft: 34, windowMinutes: 10080,
                    resetsAt: now.addingTimeInterval(15 * 3600 + 20 * 60),
                    resetFallbackText: nil
                ),
                costSummary: UsageCostSummary(todayCostUSD: 4.20, last30DaysCostUSD: 142, last30DaysTokens: nil),
                updatedAt: now.addingTimeInterval(-20),
                sourceKind: .direct,
                taskBadge: AgentTaskBadge(runningCount: 1, unreadCompletedCount: 1)
            )
        ]

        // 1. Pill Mode Screenshot (with hovering Task Popover floating cleanly below)
        let pillStore = HUDStore(
            demoProviders: demoProviders,
            demoTasks: demoTasks,
            layoutMode: .pill,
            activePopoverProviderID: "antigravity",
            petEnabled: false
        )
        let pillStage = ScreenshotBackdrop(width: 820, height: 340, lineCount: 8, label: "Floating Pill Mode · Hover Active Badge for Independent Task Layer") {
            VStack(alignment: .trailing, spacing: 10) {
                HUDRootView(store: pillStore)
                    .shadow(color: .black.opacity(0.45), radius: 22, y: 10)

                TaskPopoverContentView(store: pillStore)
                    .shadow(color: .black.opacity(0.55), radius: 24, y: 12)
                    .padding(.trailing, 38)
            }
        }
        render(view: pillStage, size: CGSize(width: 820, height: 340), to: outDir.appendingPathComponent("screenshot-pill.png"))

        // 2. Expanded Card + Side Popover Screenshot (shows Card + adjacent Layer 2 Task Overlay)
        let cardStore = HUDStore(
            demoProviders: demoProviders,
            demoTasks: demoTasks,
            layoutMode: .card,
            activePopoverProviderID: "antigravity",
            petEnabled: false
        )
        let cardStage = ScreenshotBackdrop(width: 820, height: 420, label: "Expanded Card Mode  ·  Adjacent Hover Overlay (Main Card Never Shifts)") {
            HStack(alignment: .bottom, spacing: 14) {
                HUDRootView(store: cardStore)
                    .shadow(color: .black.opacity(0.48), radius: 24, y: 12)

                TaskPopoverContentView(store: cardStore)
                    .shadow(color: .black.opacity(0.55), radius: 24, y: 12)
                    .padding(.bottom, 16)
            }
        }
        render(view: cardStage, size: CGSize(width: 820, height: 420), to: outDir.appendingPathComponent("screenshot-card-popover.png"))

        print("Screenshots rendered successfully to \(outDir.path)")
    }

    private static func render<V: View>(view: V, size: CGSize, to url: URL) {
        let hosting = NSHostingView(rootView: view.frame(width: size.width, height: size.height))
        hosting.frame = NSRect(origin: .zero, size: size)
        hosting.wantsLayer = true
        hosting.layoutSubtreeIfNeeded()

        // Create a 2x Retina bitmap representation directly from the live AppKit view hierarchy.
        let scale: CGFloat = 2.0
        let pixelW = Int(size.width * scale)
        let pixelH = Int(size.height * scale)

        guard let rep = NSBitmapImageRep(
            bitmapDataPlanes: nil,
            pixelsWide: pixelW,
            pixelsHigh: pixelH,
            bitsPerSample: 8,
            samplesPerPixel: 4,
            hasAlpha: true,
            isPlanar: false,
            colorSpaceName: .deviceRGB,
            bytesPerRow: 0,
            bitsPerPixel: 0
        ) else {
            fatalError("Failed to allocate bitmap")
        }
        rep.size = size

        NSGraphicsContext.saveGraphicsState()
        if let ctx = NSGraphicsContext(bitmapImageRep: rep) {
            NSGraphicsContext.current = ctx
            hosting.cacheDisplay(in: hosting.bounds, to: rep)
        }
        NSGraphicsContext.restoreGraphicsState()

        if let png = rep.representation(using: .png, properties: [:]) {
            try? png.write(to: url)
        }
    }
}

/// Subtle simulated macOS dark editor workspace backdrop so frosted glass HUDs look authentic.
private struct ScreenshotBackdrop<Content: View>: View {
    let width: CGFloat
    let height: CGFloat
    var lineCount: Int = 10
    let label: String
    @ViewBuilder let content: () -> Content

    var body: some View {
        ZStack {
            // Deep atmospheric macOS desktop gradient
            LinearGradient(
                colors: [
                    Color(red: 0.06, green: 0.09, blue: 0.16),
                    Color(red: 0.09, green: 0.13, blue: 0.22),
                    Color(red: 0.06, green: 0.10, blue: 0.17)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            // Smooth RadialGradient ambient glows (renders cleanly in bitmap capture)
            RadialGradient(
                colors: [Color(hex: 0x3B82F6).opacity(0.22), Color(hex: 0x3B82F6).opacity(0.0)],
                center: UnitPoint(x: 0.24, y: 0.26),
                startRadius: 10,
                endRadius: 240
            )

            RadialGradient(
                colors: [Color(hex: 0x10B981).opacity(0.18), Color(hex: 0x10B981).opacity(0.0)],
                center: UnitPoint(x: 0.78, y: 0.74),
                startRadius: 10,
                endRadius: 230
            )

            // Faux dimmed code editor lines in the background to show "Always on Top" context
            VStack(alignment: .leading, spacing: 11) {
                HStack(spacing: 7) {
                    Circle().fill(Color.red.opacity(0.45)).frame(width: 9, height: 9)
                    Circle().fill(Color.yellow.opacity(0.45)).frame(width: 9, height: 9)
                    Circle().fill(Color.green.opacity(0.45)).frame(width: 9, height: 9)
                    Text("main.swift — Workspace")
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundStyle(.white.opacity(0.22))
                        .padding(.leading, 8)
                    Spacer()
                }
                .padding(.bottom, 6)

                ForEach(0..<lineCount, id: \.self) { idx in
                    HStack(spacing: 10) {
                        Text(String(format: "%02d", idx + 12))
                            .font(.system(size: 11, design: .monospaced))
                            .foregroundStyle(.white.opacity(0.10))
                        RoundedRectangle(cornerRadius: 3)
                            .fill(Color.white.opacity(idx % 3 == 0 ? 0.08 : 0.045))
                            .frame(width: CGFloat([190, 310, 240, 140, 280, 340, 210, 160, 260, 195][idx]), height: 8)
                    }
                }
                Spacer()
            }
            .padding(24)
            .opacity(0.85)

            // Foreground real QuotaBar SwiftUI views
            content()
                .padding(.bottom, 16)

            // Crisp bottom caption
            VStack {
                Spacer()
                Text(label)
                    .font(.system(size: 11, weight: .medium, design: .rounded))
                    .foregroundStyle(.white.opacity(0.50))
                    .padding(.bottom, 14)
            }
        }
        .frame(width: width, height: height)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(Color.white.opacity(0.12), lineWidth: 1)
        )
        .preferredColorScheme(.dark)
    }
}
