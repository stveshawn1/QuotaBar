import Foundation

/// Optional shortcut provider that reads live snapshots maintained by CodexBar when installed.
/// Can be toggled OFF at any time so QuotaBar runs 100% standalone.
final class CodexBarSnapshotProvider: QuotaDataSource, @unchecked Sendable {
    let name = "CodexBar Shortcut"
    let kind: QuotaSourceKind = .codexBarShortcut

    private let isoFormatterWithFractional: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return f
    }()

    private let isoFormatterStandard: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime]
        return f
    }()

    func isAvailable() -> Bool {
        latestSnapshotURL() != nil
    }

    func latestSnapshotURL() -> URL? {
        let groupContainers = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Group Containers", isDirectory: true)
        guard let dirs = try? FileManager.default.contentsOfDirectory(
            at: groupContainers,
            includingPropertiesForKeys: [.isDirectoryKey],
            options: [.skipsHiddenFiles]
        ) else {
            return nil
        }

        var candidates: [(URL, Date)] = []
        for dir in dirs where dir.lastPathComponent.lowercased().contains("codexbar") {
            let snap = dir.appendingPathComponent("widget-snapshot.json")
            if let attrs = try? FileManager.default.attributesOfItem(atPath: snap.path),
               let mtime = attrs[.modificationDate] as? Date {
                candidates.append((snap, mtime))
            }
        }
        return candidates.sorted(by: { $0.1 > $1.1 }).first?.0
    }

    func fetchQuotas() -> [ProviderQuota] {
        guard let url = latestSnapshotURL(),
              let data = try? Data(contentsOf: url),
              let raw = try? JSONDecoder().decode(RawSnapshot.self, from: data) else {
            return []
        }

        let entries = raw.entries ?? []
        return entries.compactMap { entry -> ProviderQuota? in
            let id = entry.provider.lowercased()
            let meta = ProviderRegistry.metadata(for: id)
            let (shortWin, longWin) = extractWindows(from: entry)
            guard shortWin != nil || longWin != nil else { return nil }

            let cost: UsageCostSummary? = entry.tokenUsage.map {
                UsageCostSummary(
                    todayCostUSD: $0.sessionCostUSD,
                    last30DaysCostUSD: $0.last30DaysCostUSD,
                    last30DaysTokens: $0.last30DaysTokens
                )
            }

            return ProviderQuota(
                id: id,
                displayName: meta.displayName,
                shortName: meta.shortName,
                accentHex: meta.accentHex,
                shortWindow: shortWin,
                longWindow: longWin,
                costSummary: cost,
                updatedAt: parseDate(entry.updatedAt),
                sourceKind: .codexBarShortcut,
                taskBadge: nil
            )
        }
    }

    private func extractWindows(from entry: RawEntry) -> (QuotaWindow?, QuotaWindow?) {
        var shortWin: QuotaWindow?
        var longWin: QuotaWindow?

        if let rows = entry.usageRows, !rows.isEmpty {
            for row in rows {
                let mins = row.window?.windowMinutes ?? 0
                let left = row.percentLeft ?? (row.window?.usedPercent.map { max(0, 100 - $0) } ?? 100)
                let idLower = row.id.lowercased()
                let titleLower = (row.title ?? "").lowercased()

                let isShort = (mins > 0 && mins <= 480)
                    || idLower.contains("5h")
                    || idLower.contains("session")
                    || titleLower.contains("5-hour")
                    || titleLower.contains("session")
                let isLong = (mins >= 1440)
                    || idLower.contains("weekly")
                    || titleLower.contains("weekly")

                let win = QuotaWindow(
                    id: row.id,
                    label: isShort ? "5h" : "W",
                    fullTitle: row.title ?? (isShort ? "5-hour" : "Weekly"),
                    percentLeft: left,
                    windowMinutes: mins,
                    resetsAt: parseDate(row.window?.resetsAt),
                    resetFallbackText: row.window?.resetDescription
                )

                if isShort && shortWin == nil { shortWin = win }
                else if isLong && longWin == nil { longWin = win }
            }
        }

        for (idx, rawWin) in [entry.primary, entry.secondary].enumerated() {
            guard let rawWin, let used = rawWin.usedPercent else { continue }
            let mins = rawWin.windowMinutes ?? (idx == 0 ? 300 : 10080)
            let isShort = mins <= 480
            let win = QuotaWindow(
                id: isShort ? "fallback-short" : "fallback-long",
                label: isShort ? "5h" : "W",
                fullTitle: isShort ? "5-hour" : "Weekly",
                percentLeft: max(0, 100 - used),
                windowMinutes: mins,
                resetsAt: parseDate(rawWin.resetsAt),
                resetFallbackText: rawWin.resetDescription
            )
            if isShort && shortWin == nil { shortWin = win }
            else if !isShort && longWin == nil { longWin = win }
        }

        return (shortWin, longWin)
    }

    private func parseDate(_ raw: String?) -> Date? {
        guard let raw else { return nil }
        return isoFormatterWithFractional.date(from: raw) ?? isoFormatterStandard.date(from: raw)
    }

    private struct RawSnapshot: Decodable {
        let generatedAt: String?
        let entries: [RawEntry]?
    }

    private struct RawEntry: Decodable {
        let provider: String
        let updatedAt: String?
        let primary: RawWindow?
        let secondary: RawWindow?
        let usageRows: [RawUsageRow]?
        let tokenUsage: RawTokenUsage?
    }

    private struct RawUsageRow: Decodable {
        let id: String
        let title: String?
        let percentLeft: Double?
        let window: RawWindow?
    }

    private struct RawWindow: Decodable {
        let usedPercent: Double?
        let windowMinutes: Int?
        let resetsAt: String?
        let resetDescription: String?
    }

    private struct RawTokenUsage: Decodable {
        let sessionCostUSD: Double?
        let last30DaysCostUSD: Double?
        let last30DaysTokens: Int?
    }
}
