import Foundation
import SQLite3

/// Monitors active and native unread Codex threads from `~/.codex/state_5.sqlite`, rollout tail events,
/// and Codex Desktop's own `electron-thread-read-state-v1` unread set in `.codex-global-state.json`.
final class DirectCodexTaskProvider: TaskDataSource, @unchecked Sendable {
    let name = "Direct Codex Tasks"

    private let activeTailEventTypes: Set<String> = [
        "task_started",
        "turn_started",
        "exec_command_begin",
        "agent_reasoning",
        "agent_message_delta",
        "item_started",
        "mcp_tool_call_begin",
        "web_search_begin"
    ]

    private let terminalTailEventTypes: Set<String> = [
        "task_complete",
        "turn_aborted",
        "thread_settings_applied",
        "shutdown_complete"
    ]

    func fetchTasks(limit: Int = 12) -> [AgentTask] {
        let codexDir = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".codex", isDirectory: true)
        let dbPath = codexDir.appendingPathComponent("state_5.sqlite").path
        guard FileManager.default.fileExists(atPath: dbPath) else { return [] }

        guard let db = openReadOnlySQLite(path: dbPath) else { return [] }
        defer { sqlite3_close(db) }

        let nativeUnreadIDs = readNativeUnreadThreadIDs(in: codexDir)
        let unreadLookbackSeconds: TimeInterval = 7 * 86400
        let now = Date()

        var tasks: [AgentTask] = []
        var stmt: OpaquePointer?
        let sql = """
        SELECT id, COALESCE(NULLIF(name, ''), title, first_user_message, ''), COALESCE(cwd, ''), updated_at, COALESCE(tokens_used, 0), COALESCE(rollout_path, '')
        FROM threads
        WHERE COALESCE(archived, 0) = 0
          AND (attached_thread_parent_id IS NULL OR attached_thread_parent_id = '')
        ORDER BY updated_at DESC
        LIMIT ?
        """

        if sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK {
            sqlite3_bind_int(stmt, 1, Int32(limit))
            while sqlite3_step(stmt) == SQLITE_ROW {
                let threadID = String(cString: sqlite3_column_text(stmt, 0))
                let rawTitle = String(cString: sqlite3_column_text(stmt, 1))
                let cwd = String(cString: sqlite3_column_text(stmt, 2))
                let updatedAtEpoch = sqlite3_column_int64(stmt, 3)
                let tokensUsed = Int(sqlite3_column_int64(stmt, 4))
                let rolloutPath = String(cString: sqlite3_column_text(stmt, 5))

                let updatedAt = Date(timeIntervalSince1970: TimeInterval(updatedAtEpoch))
                let cleanTitle = Self.sanitizeTitle(rawTitle)
                guard !cleanTitle.isEmpty else { continue }

                let workspace = cwd.isEmpty ? nil : URL(fileURLWithPath: cwd).lastPathComponent
                let isRunning = detectIsRunning(rolloutPath: rolloutPath, updatedAt: updatedAt)

                let state: AgentTaskState
                if isRunning {
                    state = .running
                } else if nativeUnreadIDs.contains(threadID), now.timeIntervalSince(updatedAt) <= unreadLookbackSeconds {
                    state = .completedUnread
                } else {
                    state = .idle
                }

                tasks.append(AgentTask(
                    id: "codex:\(threadID)",
                    providerID: "codex",
                    threadID: threadID,
                    title: cleanTitle,
                    workspaceName: workspace,
                    status: state,
                    updatedAt: updatedAt,
                    tokensUsed: tokensUsed > 0 ? tokensUsed : nil,
                    deepLinkURL: URL(string: "codex://threads/\(threadID)")
                ))
            }
        }
        sqlite3_finalize(stmt)
        return tasks
    }

    /// Reads Codex Desktop's authoritative unread thread ID set from `.codex-global-state.json`.
    private func readNativeUnreadThreadIDs(in codexDir: URL) -> Set<String> {
        let stateURL = codexDir.appendingPathComponent(".codex-global-state.json")
        guard let data = try? Data(contentsOf: stateURL) else { return [] }
        return Self.parseNativeUnreadThreadIDs(from: data)
    }

    static func parseNativeUnreadThreadIDs(from data: Data) -> Set<String> {
        guard let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let readState = root["electron-thread-read-state-v1"] as? [String: Any],
              let unreadByIdentity = readState["unreadByIdentity"] as? [String: Any] else {
            return []
        }

        var ids = Set<String>()
        for (_, hostMapAny) in unreadByIdentity {
            guard let hostMap = hostMapAny as? [String: Any] else { continue }
            for (_, listAny) in hostMap {
                if let list = listAny as? [String] {
                    ids.formUnion(list)
                }
            }
        }
        return ids
    }

    private func openReadOnlySQLite(path: String) -> OpaquePointer? {
        var db: OpaquePointer?
        let uri = "file:\(path)?mode=ro"
        if sqlite3_open_v2(uri, &db, SQLITE_OPEN_READONLY | SQLITE_OPEN_URI, nil) == SQLITE_OK, let db {
            sqlite3_busy_timeout(db, 150)
            return db
        }
        if let db { sqlite3_close(db) }

        var fallbackDB: OpaquePointer?
        let immURI = "file:\(path)?mode=ro&immutable=1"
        if sqlite3_open_v2(immURI, &fallbackDB, SQLITE_OPEN_READONLY | SQLITE_OPEN_URI, nil) == SQLITE_OK, let fallbackDB {
            return fallbackDB
        }
        if let fallbackDB { sqlite3_close(fallbackDB) }
        return nil
    }

    private func detectIsRunning(rolloutPath: String, updatedAt: Date) -> Bool {
        guard !rolloutPath.isEmpty, FileManager.default.fileExists(atPath: rolloutPath) else {
            return false
        }
        let mtime = (try? FileManager.default.attributesOfItem(atPath: rolloutPath)[.modificationDate] as? Date) ?? updatedAt
        guard Date().timeIntervalSince(mtime) < 600 else { return false }

        guard let fh = try? FileHandle(forReadingFrom: URL(fileURLWithPath: rolloutPath)) else { return false }
        defer { try? fh.close() }

        let size = fh.seekToEndOfFile()
        let chunk: UInt64 = min(size, 32_768)
        fh.seek(toFileOffset: size - chunk)
        let data = fh.readDataToEndOfFile()
        guard let text = String(data: data, encoding: .utf8) else { return false }

        for line in text.split(separator: "\n").reversed() {
            guard let lineData = line.data(using: .utf8),
                  let obj = try? JSONSerialization.jsonObject(with: lineData) as? [String: Any],
                  let payload = obj["payload"] as? [String: Any],
                  let pType = payload["type"] as? String else {
                continue
            }
            if terminalTailEventTypes.contains(pType) { return false }
            if activeTailEventTypes.contains(pType) { return true }
        }
        return false
    }

    private static func sanitizeTitle(_ raw: String) -> String {
        let lines = raw
            .replacingOccurrences(of: "\r", with: "\n")
            .split(separator: "\n")
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty && !$0.hasPrefix("#") && !$0.hasPrefix("## ") }

        let picked = lines.first ?? raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if picked.count > 44 {
            return String(picked.prefix(43)) + "…"
        }
        return picked
    }
}
