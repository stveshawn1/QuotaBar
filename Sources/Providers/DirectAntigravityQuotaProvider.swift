import Foundation

/// 100% standalone Antigravity quota provider — queries `agy usage --json` directly with zero CodexBar dependency.
final class DirectAntigravityQuotaProvider: QuotaDataSource, @unchecked Sendable {
    let name = "Direct Antigravity CLI"
    let kind: QuotaSourceKind = .direct

    private var cachedResult: ProviderQuota?
    private var lastFetchAt: Date = .distantPast
    private let cacheTTL: TimeInterval = 180 // 3 minutes between background CLI probes
    private let lock = NSLock()

    private let isoFrac: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return f
    }()

    private let isoStd: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime]
        return f
    }()

    func invalidateCache() {
        lock.lock()
        lastFetchAt = .distantPast
        lock.unlock()
    }

    func fetchQuotas() -> [ProviderQuota] {
        lock.lock()
        if let cached = cachedResult, Date().timeIntervalSince(lastFetchAt) < cacheTTL {
            lock.unlock()
            return [cached]
        }
        lock.unlock()

        guard let cliPath = resolveAgyBinary() else {
            lock.lock()
            let fallback = cachedResult
            lock.unlock()
            return fallback.map { [$0] } ?? []
        }

        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: cliPath)
        proc.arguments = ["usage", "--json"]
        var env = ProcessInfo.processInfo.environment
        let extraPath = "\(NSHomeDirectory())/.local/bin:/usr/local/bin:/opt/homebrew/bin:/usr/bin:/bin"
        env["PATH"] = extraPath + ":" + (env["PATH"] ?? "")
        proc.environment = env

        let outPipe = Pipe()
        proc.standardOutput = outPipe
        proc.standardError = Pipe()

        do {
            try proc.run()
            let data = outPipe.fileHandleForReading.readDataToEndOfFile()
            proc.waitUntilExit()
            guard proc.terminationStatus == 0, let parsed = parseAgyJSON(data) else {
                lock.lock()
                let fallback = cachedResult
                lock.unlock()
                return fallback.map { [$0] } ?? []
            }
            lock.lock()
            cachedResult = parsed
            lastFetchAt = Date()
            lock.unlock()
            return [parsed]
        } catch {
            lock.lock()
            let fallback = cachedResult
            lock.unlock()
            return fallback.map { [$0] } ?? []
        }
    }

    private func resolveAgyBinary() -> String? {
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        let candidates = [
            "\(home)/.local/bin/agy",
            "\(home)/.gemini/antigravity/bin/agy",
            "/usr/local/bin/agy",
            "/opt/homebrew/bin/agy"
        ]
        return candidates.first { FileManager.default.isExecutableFile(atPath: $0) }
    }

    private func parseAgyJSON(_ data: Data) -> ProviderQuota? {
        guard let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let command = root["command"] as? [String: Any],
              let cmdData = command["data"] as? [String: Any],
              let groups = cmdData["groups"] as? [[String: Any]] else {
            return nil
        }

        // Prefer the primary Gemini Models group (or whichever group has active usage).
        let primaryGroup = groups.first(where: { (($0["name"] as? String) ?? "").lowercased().contains("gemini") })
            ?? groups.first
        guard let buckets = primaryGroup?["buckets"] as? [[String: Any]] else { return nil }

        var shortWin: QuotaWindow?
        var longWin: QuotaWindow?

        for b in buckets {
            guard let frac = b["remaining_fraction"] as? Double else { continue }
            let pctLeft = min(max(frac * 100.0, 0), 100)
            let winTag = ((b["window"] as? String) ?? "").lowercased()
            let id = (b["id"] as? String) ?? winTag
            let resetsAt = (b["reset_time"] as? String).flatMap { isoFrac.date(from: $0) ?? isoStd.date(from: $0) }
            let desc = b["description"] as? String

            if winTag == "5h" || id.contains("5h") {
                shortWin = QuotaWindow(
                    id: id,
                    label: "5h",
                    fullTitle: "Gemini 5-hour",
                    percentLeft: pctLeft,
                    windowMinutes: 300,
                    resetsAt: resetsAt,
                    resetFallbackText: desc
                )
            } else if winTag == "weekly" || id.contains("weekly") {
                longWin = QuotaWindow(
                    id: id,
                    label: "W",
                    fullTitle: "Gemini Weekly",
                    percentLeft: pctLeft,
                    windowMinutes: 10080,
                    resetsAt: resetsAt,
                    resetFallbackText: desc
                )
            }
        }

        guard shortWin != nil || longWin != nil else { return nil }
        let meta = ProviderRegistry.metadata(for: "antigravity")
        return ProviderQuota(
            id: "antigravity",
            displayName: meta.displayName,
            shortName: meta.shortName,
            accentHex: meta.accentHex,
            shortWindow: shortWin,
            longWindow: longWin,
            costSummary: nil,
            updatedAt: Date(),
            sourceKind: .direct,
            taskBadge: nil
        )
    }
}
