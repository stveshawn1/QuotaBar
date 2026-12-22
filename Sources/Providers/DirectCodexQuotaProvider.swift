import Foundation
import SQLite3

/// 100% standalone Codex quota provider — reads live `rate_limits` directly from `~/.codex/sessions/**/*.jsonl`
/// and 30-day token totals from `~/.codex/state_5.sqlite`, with zero external dependencies or API calls.
final class DirectCodexQuotaProvider: QuotaDataSource, @unchecked Sendable {
    let name = "Direct Codex Local Logs"
    let kind: QuotaSourceKind = .direct

    func fetchQuotas() -> [ProviderQuota] {
        let codexDir = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".codex", isDirectory: true)
        guard FileManager.default.fileExists(atPath: codexDir.path) else { return [] }

        let rolloutFiles = findRecentRolloutFiles(in: codexDir.appendingPathComponent("sessions", isDirectory: true), limit: 10)
        var bestRateLimits: [String: Any]?
        var bestTimestamp: Date = .distantPast

        for (url, mtime) in rolloutFiles {
            if let rl = extractLatestRateLimits(from: url) {
                if mtime > bestTimestamp {
                    bestTimestamp = mtime
                    bestRateLimits = rl
                }
                break // rolloutFiles is sorted newest first
            }
        }

        guard let rl = bestRateLimits else { return [] }

        let shortWin = parseRateLimitWindow(rl["primary"] as? [String: Any], id: "codex-direct-5h", defaultMinutes: 300)
        let longWin = parseRateLimitWindow(rl["secondary"] as? [String: Any], id: "codex-direct-weekly", defaultMinutes: 10080)
        guard shortWin != nil || longWin != nil else { return [] }

        let last30dTokens = readRecent30dTokens(dbPath: codexDir.appendingPathComponent("state_5.sqlite").path)
        let costSummary = last30dTokens > 0
            ? UsageCostSummary(todayCostUSD: nil, last30DaysCostUSD: nil, last30DaysTokens: last30dTokens)
            : nil

        let meta = ProviderRegistry.metadata(for: "codex")
        return [
            ProviderQuota(
                id: "codex",
                displayName: meta.displayName,
                shortName: meta.shortName,
                accentHex: meta.accentHex,
                shortWindow: shortWin,
                longWindow: longWin,
                costSummary: costSummary,
                updatedAt: bestTimestamp,
                sourceKind: .direct,
                taskBadge: nil
            )
        ]
    }

    private func parseRateLimitWindow(_ dict: [String: Any]?, id: String, defaultMinutes: Int) -> QuotaWindow? {
        guard let dict, let usedPercent = dict["used_percent"] as? Double else { return nil }
        let mins = (dict["window_minutes"] as? Int) ?? defaultMinutes
        let isShort = mins <= 480

        var resetsAt: Date?
        if let ts = dict["resets_at"] as? Double {
            resetsAt = Date(timeIntervalSince1970: ts)
        } else if let ts = dict["resets_at"] as? Int {
            resetsAt = Date(timeIntervalSince1970: Double(ts))
        }

        // If the recorded window reset time has already passed, the window has refreshed to 100% remaining.
        let percentLeft: Double
        if let resetsAt, resetsAt <= Date() {
            percentLeft = 100.0
        } else {
            percentLeft = min(max(100.0 - usedPercent, 0), 100)
        }

        return QuotaWindow(
            id: id,
            label: isShort ? "5h" : "W",
            fullTitle: isShort ? "Session (5h)" : "Weekly",
            percentLeft: percentLeft,
            windowMinutes: mins,
            resetsAt: (resetsAt != nil && resetsAt! > Date()) ? resetsAt : nil,
            resetFallbackText: (resetsAt != nil && resetsAt! <= Date()) ? "Reset" : nil
        )
    }

    private func findRecentRolloutFiles(in sessionsDir: URL, limit: Int) -> [(URL, Date)] {
        guard let enumerator = FileManager.default.enumerator(
            at: sessionsDir,
            includingPropertiesForKeys: [.contentModificationDateKey, .isRegularFileKey],
            options: [.skipsHiddenFiles]
        ) else {
            return []
        }

        var found: [(URL, Date)] = []
        for case let url as URL in enumerator {
            guard url.pathExtension == "jsonl" else { continue }
            if let values = try? url.resourceValues(forKeys: [.contentModificationDateKey, .isRegularFileKey]),
               values.isRegularFile == true,
               let mtime = values.contentModificationDate {
                found.append((url, mtime))
            }
        }
        return Array(found.sorted { $0.1 > $1.1 }.prefix(limit))
    }

    /// Reads the tail ~128KB of a rollout file to find the most recent `token_count` event with `rate_limits`.
    private func extractLatestRateLimits(from url: URL) -> [String: Any]? {
        guard let fh = try? FileHandle(forReadingFrom: url) else { return nil }
        defer { try? fh.close() }

        let fileSize = fh.seekToEndOfFile()
        let readBytes: UInt64 = min(fileSize, 131_072)
        fh.seek(toFileOffset: fileSize - readBytes)
        let data = fh.readDataToEndOfFile()
        guard let text = String(data: data, encoding: .utf8) else { return nil }

        for line in text.split(separator: "\n").reversed() {
            guard line.contains("rate_limits"),
                  let lineData = line.data(using: .utf8),
                  let obj = try? JSONSerialization.jsonObject(with: lineData) as? [String: Any],
                  let payload = obj["payload"] as? [String: Any],
                  let rl = payload["rate_limits"] as? [String: Any],
                  (rl["primary"] != nil || rl["secondary"] != nil) else {
                continue
            }
            return rl
        }
        return nil
    }

    private func readRecent30dTokens(dbPath: String) -> Int {
        guard FileManager.default.fileExists(atPath: dbPath) else { return 0 }
        var db: OpaquePointer?
        let uri = "file:\(dbPath)?mode=ro"
        guard sqlite3_open_v2(uri, &db, SQLITE_OPEN_READONLY | SQLITE_OPEN_URI, nil) == SQLITE_OK,
              let db else {
            if let db { sqlite3_close(db) }
            return 0
        }
        defer { sqlite3_close(db) }

        let cutoff = Int64(Date().timeIntervalSince1970) - 30 * 86400
        var total = 0
        var stmt: OpaquePointer?
        let sql = "SELECT COALESCE(SUM(tokens_used), 0) FROM threads WHERE updated_at >= ?"
        if sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK {
            sqlite3_bind_int64(stmt, 1, cutoff)
            if sqlite3_step(stmt) == SQLITE_ROW {
                total = Int(sqlite3_column_int64(stmt, 0))
            }
        }
        sqlite3_finalize(stmt)
        return total
    }
}
