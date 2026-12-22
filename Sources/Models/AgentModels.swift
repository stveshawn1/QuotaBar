import Foundation

/// A single rolling rate-limit window (e.g. 5-hour session or 7-day weekly).
struct QuotaWindow: Identifiable, Equatable {
    let id: String
    let label: String           // Short display label, e.g. "5h" or "W"
    let fullTitle: String       // Detailed title, e.g. "Session (5h)" or "Weekly"
    let percentLeft: Double     // 0...100
    let windowMinutes: Int
    let resetsAt: Date?
    let resetFallbackText: String?

    var clampedPercentLeft: Double {
        min(max(percentLeft, 0), 100)
    }

    var formattedCountdown: String {
        guard let resetsAt else {
            return resetFallbackText ?? ""
        }
        let remaining = Int(resetsAt.timeIntervalSinceNow)
        if remaining <= 0 { return "Resetting soon" }
        let days = remaining / 86400
        let hours = (remaining % 86400) / 3600
        let minutes = (remaining % 3600) / 60
        if days > 0 {
            return "\(days)d \(hours)h"
        } else if hours > 0 {
            return "\(hours)h \(minutes)m"
        } else {
            return "\(max(minutes, 1))m"
        }
    }
}

/// Optional cost / token summary for expanded card mode.
struct UsageCostSummary: Equatable {
    let todayCostUSD: Double?
    let last30DaysCostUSD: Double?
    let last30DaysTokens: Int?

    var formattedLine: String? {
        var parts: [String] = []
        if let today = todayCostUSD {
            parts.append(String(format: "Today $%.2f", today))
        }
        if let m30 = last30DaysCostUSD {
            parts.append(String(format: "30d $%.0f", m30))
        } else if let toks = last30DaysTokens, toks > 0 {
            parts.append("30d \(Self.formatTokens(toks))")
        }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }

    static func formatTokens(_ count: Int) -> String {
        if count >= 1_000_000_000 {
            return String(format: "%.1fB tok", Double(count) / 1_000_000_000)
        } else if count >= 1_000_000 {
            return String(format: "%.1fM tok", Double(count) / 1_000_000)
        } else if count >= 1_000 {
            return "\(count / 1_000)K tok"
        }
        return "\(count) tok"
    }
}

/// Live task run state across supported agents.
enum AgentTaskState: String, Equatable, Comparable {
    case running
    case completedUnread
    case idle

    private var sortRank: Int {
        switch self {
        case .running: return 0
        case .completedUnread: return 1
        case .idle: return 2
        }
    }

    static func < (lhs: AgentTaskState, rhs: AgentTaskState) -> Bool {
        lhs.sortRank < rhs.sortRank
    }

    var badgeText: String {
        switch self {
        case .running: return "Running"
        case .completedUnread: return "Unread"
        case .idle: return "Recent"
        }
    }
}

/// A concrete agent task / conversation that can be monitored and jumped to in one click.
struct AgentTask: Identifiable, Equatable {
    let id: String                  // e.g. "codex:<uuid>" or "antigravity:<uuid>"
    let providerID: String          // "codex", "antigravity", etc.
    let threadID: String            // Underlying thread / conversation UUID
    let title: String
    let workspaceName: String?
    var status: AgentTaskState
    let updatedAt: Date
    let tokensUsed: Int?
    let deepLinkURL: URL?           // e.g. codex://threads/<uuid>

    var supportsExactDeepLink: Bool {
        deepLinkURL != nil
    }

    var formattedTokens: String? {
        guard let tokensUsed, tokensUsed > 0 else { return nil }
        return UsageCostSummary.formatTokens(tokensUsed)
    }

    func relativeAgeText(now: Date) -> String {
        let sec = max(0, Int(now.timeIntervalSince(updatedAt)))
        if sec < 60 { return "just now" }
        let mins = sec / 60
        if mins < 60 { return "\(mins)m ago" }
        let hrs = mins / 60
        if hrs < 24 { return "\(hrs)h ago" }
        return "\(hrs / 24)d ago"
    }
}

/// Per-provider task summary badge.
struct AgentTaskBadge: Equatable {
    let runningCount: Int
    let unreadCompletedCount: Int
}

/// Identifies where a quota record was sourced from.
enum QuotaSourceKind: String, Equatable {
    case direct = "Direct"
    case codexBarShortcut = "CodexBar"
}

/// Unified UI model for any AI coding harness or model subscription.
struct ProviderQuota: Identifiable, Equatable {
    let id: String
    let displayName: String
    let shortName: String
    let accentHex: UInt32
    let shortWindow: QuotaWindow?
    let longWindow: QuotaWindow?
    let costSummary: UsageCostSummary?
    let updatedAt: Date?
    let sourceKind: QuotaSourceKind
    var taskBadge: AgentTaskBadge?

    var headlineWindow: QuotaWindow? {
        shortWindow ?? longWindow
    }

    var criticalPercentLeft: Double {
        let vals = [shortWindow?.clampedPercentLeft, longWindow?.clampedPercentLeft].compactMap { $0 }
        return vals.min() ?? 100
    }
}

enum HUDLayoutMode: String, CaseIterable {
    case pill
    case card
}

enum HUDOpacityPreset: Double, CaseIterable {
    case solid = 1.0
    case balanced = 0.92
    case subtle = 0.78

    var title: String {
        switch self {
        case .solid: return "Solid (100%)"
        case .balanced: return "Balanced (92%)"
        case .subtle: return "Subtle (78%)"
        }
    }
}
