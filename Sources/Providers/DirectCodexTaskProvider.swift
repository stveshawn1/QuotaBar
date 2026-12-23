import Foundation
import SQLite3

/// Monitors active and native unread Codex threads from `~/.codex/state_5.sqlite`, rollout tail events,
/// and Codex Desktop's own `electron-thread-read-state-v1` unread set in `.codex-global-state.json`.
final class DirectCodexTaskProvider: TaskDataSource, @unchecked Sendable {
    let name = "Direct Codex Tasks"

    private let codexDir: URL

    init(codexDir: URL = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".codex")) {
        self.codexDir = codexDir
    }

    private let activeTailEventTypes: Set<String> = [
        "task_started",
        "turn_started",
        "exec_command_begin",
        "agent_reasoning",
        "agent_message_delta",
        "item_started",
        "mcp_tool_call_begin",
        "web_search_begin",
        "custom_tool_call",
        "custom_tool_call_output",
        "function_call",
        "function_call_output",
        "reasoning"
    ]

    private let terminalTailEventTypes: Set<String> = [
        "turn_aborted",
        "shutdown_complete"
    ]

    func fetchTasks(limit: Int = 12) -> [AgentTask] {
        let dbPath = codexDir.appendingPathComponent("state_5.sqlite").path
        guard FileManager.default.fileExists(atPath: dbPath) else { return [] }

        guard let db = openReadOnlySQLite(path: dbPath) else { return [] }
        defer { sqlite3_close(db) }

        let history = openReadOnlySQLite(path: codexDir.appendingPathComponent("thread_history_1.sqlite").path)
        let latestTurn = history.flatMap(prepareLatestTurn)
        defer {
            sqlite3_finalize(latestTurn)
            if let history { sqlite3_close(history) }
        }

        let nativeUnreadIDs = readNativeUnreadThreadIDs(in: codexDir)
        let now = Date()

        var tasks: [AgentTask] = []
        var stmt: OpaquePointer?
        // Older Codex versions predate custom names and attached threads.
        func hasColumn(_ column: String, in table: String = "threads") -> Bool {
            sqlite3_table_column_metadata(db, nil, table, column, nil, nil, nil, nil, nil) == SQLITE_OK
        }
        let name = hasColumn("name") ? "NULLIF(name, '')," : ""
        // Noninteractive exec jobs also get unread receipts. Exclude them before LIMIT
        // so bursts of background work never displace interactive conversations.
        var filters = ["COALESCE(archived, 0) = 0"]
        if hasColumn("attached_thread_parent_id") {
            filters.append("COALESCE(attached_thread_parent_id, '') = ''")
        }
        if hasColumn("source") {
            filters.append("COALESCE(source, '') <> 'exec' AND COALESCE(source, '') NOT LIKE '{%subagent%'")
        }
        if hasColumn("thread_source") {
            filters.append("COALESCE(thread_source, '') NOT IN ('subagent', 'automation')")
        }
        let receipt = hasColumn("first_unread_turn", in: "thread_read_receipts")
            ? "(SELECT first_unread_turn IS NOT NULL FROM thread_read_receipts WHERE thread_id = threads.id)"
            : "NULL"
        let sql = """
        SELECT id, COALESCE(\(name) title, first_user_message, ''), COALESCE(cwd, ''), updated_at, COALESCE(tokens_used, 0), COALESCE(rollout_path, ''), \(receipt)
        FROM threads
        WHERE \(filters.joined(separator: " AND "))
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

                let workspace = cwd.isEmpty ? nil : URL(fileURLWithPath: cwd).lastPathComponent
                let unread = sqlite3_column_type(stmt, 6) == SQLITE_NULL
                    ? nativeUnreadIDs.contains(threadID) : sqlite3_column_int(stmt, 6) != 0
                let state = taskState(
                    threadID: threadID, latestTurn: latestTurn, rolloutPath: rolloutPath,
                    updatedAt: updatedAt, unread: unread, now: now
                )

                tasks.append(AgentTask(
                    id: "codex:\(threadID)",
                    providerID: "codex",
                    threadID: threadID,
                    title: cleanTitle.isEmpty ? "Codex" : cleanTitle,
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

    private func prepareLatestTurn(_ history: OpaquePointer) -> OpaquePointer? {
        var statement: OpaquePointer?
        let completion = sqlite3_table_column_metadata(history, nil, "thread_turns", "completed_at", nil, nil, nil, nil, nil) == SQLITE_OK
            ? "completed_at" : "NULL"
        let sql = """
        SELECT status, \(completion) FROM thread_turns WHERE thread_id = ?
        ORDER BY rollout_ordinal DESC LIMIT 1
        """
        guard sqlite3_prepare_v2(history, sql, -1, &statement, nil) == SQLITE_OK else { return nil }
        return statement
    }

    private func taskState(
        threadID: String, latestTurn: OpaquePointer?, rolloutPath: String, updatedAt: Date, unread: Bool, now: Date
    ) -> AgentTaskState {
        let fallback: AgentTaskState = unread ? .finished(at: updatedAt, unread: true, now: now) : .idle
        let mtime = (try? FileManager.default.attributesOfItem(atPath: rolloutPath)[.modificationDate] as? Date) ?? updatedAt
        // Interrupted clients can leave inProgress rows behind indefinitely.
        if let latestTurn {
            defer { sqlite3_reset(latestTurn) }
            sqlite3_bind_text(latestTurn, 1, threadID, -1, unsafeBitCast(-1, to: sqlite3_destructor_type.self))
            if sqlite3_step(latestTurn) == SQLITE_ROW, let status = sqlite3_column_text(latestTurn, 0) {
                switch String(cString: status) {
                case "inProgress": return now.timeIntervalSince(max(mtime, updatedAt)) < 600 ? .running : .idle
                case "completed":
                    let epoch = sqlite3_column_double(latestTurn, 1)
                    let completedAt = epoch > 0 ? Date(timeIntervalSince1970: epoch) : updatedAt
                    return .finished(at: completedAt, unread: unread, now: now)
                case "failed", "interrupted": return .idle
                default: break
                }
            }
        }

        guard !rolloutPath.isEmpty, now.timeIntervalSince(mtime) < 600 else { return fallback }
        guard let fh = try? FileHandle(forReadingFrom: URL(fileURLWithPath: rolloutPath)) else { return fallback }
        defer { try? fh.close() }

        let size = fh.seekToEndOfFile()
        let chunk: UInt64 = min(size, 32_768)
        fh.seek(toFileOffset: size - chunk)
        let data = fh.readDataToEndOfFile()
        // The first byte may be in the middle of a UTF-8 character.
        for line in data.split(separator: 0x0A).reversed() {
            guard let obj = try? JSONSerialization.jsonObject(with: line) as? [String: Any],
                  let payload = obj["payload"] as? [String: Any],
                  let pType = payload["type"] as? String else {
                continue
            }
            if pType == "task_complete" || pType == "turn_completed" {
                return .finished(at: mtime, unread: unread, now: now)
            }
            if terminalTailEventTypes.contains(pType) { return .idle }
            if activeTailEventTypes.contains(pType) { return .running }
        }
        return fallback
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
