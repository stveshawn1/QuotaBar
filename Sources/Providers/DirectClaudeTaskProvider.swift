import Foundation

/// A Claude Code process can sit idle at a prompt. Require a live session and
/// an unfinished turn, and keep successful replies visible after the CLI exits.
struct DirectClaudeTaskProvider: TaskDataSource {
    let name = "Direct Claude Code Tasks"
    var claudeDir = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".claude")

    func fetchTasks(limit: Int = 12) -> [AgentTask] {
        let now = Date()
        var live = Set<String>()
        for file in children(claudeDir.appendingPathComponent("sessions")) where file.pathExtension == "json" {
            guard let data = try? Data(contentsOf: file),
                  let session = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let pid = session["pid"] as? Int32, pid > 0, kill(pid, 0) == 0,
                  let id = session["sessionId"] as? String else { continue }
            live.insert(id)
        }

        var tasks: [AgentTask] = []
        for project in children(claudeDir.appendingPathComponent("projects")) {
            for log in children(project) where log.pathExtension == "jsonl" {
                let id = log.deletingPathExtension().lastPathComponent
                let isLive = live.contains(id)
                guard let modified = try? log.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate,
                      now.timeIntervalSince(modified) < (isLive ? 600 : 120),
                      let task = latestTurn(log, id: id, isLive: isLive, modified: modified, now: now) else { continue }
                tasks.append(task)
            }
        }
        return Array(tasks.sorted { $0.updatedAt > $1.updatedAt }.prefix(limit))
    }

    private func children(_ dir: URL) -> [URL] {
        (try? FileManager.default.contentsOfDirectory(
            at: dir, includingPropertiesForKeys: [.contentModificationDateKey], options: .skipsHiddenFiles
        )) ?? []
    }

    private func latestTurn(_ url: URL, id: String, isLive: Bool, modified: Date, now: Date) -> AgentTask? {
        guard let file = try? FileHandle(forReadingFrom: url) else { return nil }
        defer { try? file.close() }
        guard let size = try? file.seekToEnd(),
              (try? file.seek(toOffset: size - min(size, 131072))) != nil,
              let data = try? file.readToEnd() else { return nil }
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        for line in data.split(separator: 0x0A).reversed() {
            guard let event = try? JSONSerialization.jsonObject(with: line) as? [String: Any],
                  event["isSidechain"] as? Bool != true,
                  let type = event["type"] as? String else { continue }
            let updated = (event["timestamp"] as? String).flatMap(formatter.date(from:)) ?? modified
            let status: AgentTaskState
            switch type {
            case "user":
                if event["isMeta"] as? Bool == true { continue }
                if Self.isNonRunningUserEvent(event) { return nil }
                guard isLive else { return nil }
                status = .running
            case "progress":
                if (event["data"] as? [String: Any])?["hookEvent"] as? String == "Stop" { continue }
                guard isLive else { return nil }
                status = .running
            case "assistant":
                guard event["isApiErrorMessage"] as? Bool != true,
                      let message = event["message"] as? [String: Any] else { return nil }
                switch message["stop_reason"] as? String {
                case "end_turn", "stop_sequence":
                    status = .finished(at: updated, unread: false, now: now)
                case "tool_use", "pause_turn", nil:
                    guard isLive else { return nil }
                    status = .running
                default: return nil
                }
            default: continue
            }
            guard status != .idle else { return nil }
            let cwd = (event["cwd"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            let workspace = cwd.isEmpty ? nil : URL(fileURLWithPath: cwd).lastPathComponent
            return AgentTask(
                id: "claude:\(id)", providerID: "claude", threadID: id,
                title: "Claude Code · \(id.prefix(8))", workspaceName: workspace,
                status: status, updatedAt: updated, tokensUsed: nil, deepLinkURL: nil
            )
        }
        return nil
    }

    /// Esc interrupts and local slash commands append `user` events while the CLI returns to an idle prompt.
    private static func isNonRunningUserEvent(_ event: [String: Any]) -> Bool {
        guard let message = event["message"] as? [String: Any],
              let content = message["content"] else { return false }
        let texts: [String]
        if let text = content as? String {
            texts = [text]
        } else if let blocks = content as? [[String: Any]] {
            texts = blocks.compactMap { block in
                block["type"] as? String == "text" ? block["text"] as? String : nil
            }
        } else {
            return false
        }
        return texts.contains { raw in
            let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            return trimmed.hasPrefix("[Request interrupted by user")
                || trimmed.hasPrefix("<local-command-stdout>")
                || trimmed.hasPrefix("<command-name>")
        }
    }
}
