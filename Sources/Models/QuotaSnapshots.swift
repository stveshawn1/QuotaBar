import Foundation

/// Each source publishes independently. A slow CLI must not delay local snapshots.
struct QuotaSnapshots {
    enum Source { case codex, antigravity, shortcut }

    private var snapshots: [Source: (rows: [ProviderQuota], fetchedAt: Date)] = [:]

    mutating func update(_ source: Source, rows: [ProviderQuota], now: Date = Date()) {
        // Briefly retain valid data during transient read failures.
        if rows.isEmpty, let previous = snapshots[source], now.timeIntervalSince(previous.fetchedAt) < 60 {
            return
        }
        snapshots[source] = (rows, now)
    }

    func merged(includeShortcut: Bool) -> [String: ProviderQuota] {
        var result: [String: ProviderQuota] = [:]
        for source in [Source.codex, .antigravity] {
            for row in snapshots[source]?.rows ?? [] { result[row.id] = row }
        }
        guard includeShortcut else { return result }
        for row in snapshots[.shortcut]?.rows ?? [] {
            guard let direct = result[row.id],
                  (direct.updatedAt ?? .distantPast) >= (row.updatedAt ?? .distantPast) else {
                result[row.id] = row
                continue
            }
            if direct.costSummary == nil, let cost = row.costSummary {
                result[row.id] = ProviderQuota(
                    id: direct.id, displayName: direct.displayName, shortName: direct.shortName,
                    accentHex: direct.accentHex, shortWindow: direct.shortWindow, longWindow: direct.longWindow,
                    costSummary: cost, updatedAt: direct.updatedAt, sourceKind: direct.sourceKind, taskBadge: nil
                )
            }
        }
        return result
    }
}
