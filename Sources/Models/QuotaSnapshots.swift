import Foundation

/// Each source publishes independently. A slow CLI must not delay local snapshots.
struct QuotaSnapshots {
    struct SourceKey: Hashable {
        let id: String
        let kind: QuotaSourceKind
    }

    private var snapshots: [SourceKey: (rows: [ProviderQuota], fetchedAt: Date)] = [:]
    private var sourceOrder: [SourceKey] = []

    mutating func update(_ source: SourceKey, rows: [ProviderQuota], now: Date = Date()) {
        if !sourceOrder.contains(source) {
            sourceOrder.append(source)
        }
        // Briefly retain valid data during transient read failures.
        if rows.isEmpty, let previous = snapshots[source], now.timeIntervalSince(previous.fetchedAt) < 60 {
            return
        }
        snapshots[source] = (rows, now)
    }

    func merged(includeShortcut: Bool) -> [String: ProviderQuota] {
        var result: [String: ProviderQuota] = [:]
        for source in sourceOrder where source.kind == .direct {
            for row in snapshots[source]?.rows ?? [] {
                if let existing = result[row.id],
                   (existing.updatedAt ?? .distantPast) > (row.updatedAt ?? .distantPast) {
                    continue
                }
                result[row.id] = row
            }
        }
        guard includeShortcut else { return result }
        for source in sourceOrder where source.kind == .codexBarShortcut {
            for row in snapshots[source]?.rows ?? [] {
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
        }
        return result
    }
}
