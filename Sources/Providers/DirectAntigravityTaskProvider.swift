import Foundation
import SQLite3

/// Monitors live running and native unread Antigravity conversations from
/// `~/.gemini/antigravity/conversation_summaries.db` and `~/.gemini/antigravity/annotations/<id>.pbtxt`.
final class DirectAntigravityTaskProvider: TaskDataSource, @unchecked Sendable {
    let name = "Direct Antigravity Tasks"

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

    func fetchTasks(limit: Int = 12) -> [AgentTask] {
        let agyDir = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent(".gemini/antigravity", isDirectory: true)
        let dbPath = agyDir.appendingPathComponent("conversation_summaries.db").path
        guard FileManager.default.fileExists(atPath: dbPath) else { return [] }

        guard let db = openReadOnlySQLite(path: dbPath) else { return [] }
        defer { sqlite3_close(db) }

        let annotationsDir = agyDir.appendingPathComponent("annotations", isDirectory: true)
        let unreadLookbackSeconds: TimeInterval = 48 * 3600
        let now = Date()

        var tasks: [AgentTask] = []
        var stmt: OpaquePointer?
        let sql = """
        SELECT conversation_id, COALESCE(title, ''), COALESCE(status, ''), COALESCE(not_fully_idle, 0), COALESCE(last_modified_time, ''), COALESCE(workspace_uris, ''), COALESCE(step_count, 0)
        FROM conversation_summaries
        WHERE (parent_conversation_id IS NULL OR parent_conversation_id = '')
          AND COALESCE(killed, 0) = 0
          AND COALESCE(source, '') != 'CORTEX_TRAJECTORY_SOURCE_CLI'
          AND TRIM(COALESCE(title, '')) != ''
        ORDER BY
          CASE WHEN status = 'CASCADE_RUN_STATUS_RUNNING' OR not_fully_idle = 1 THEN 0 ELSE 1 END,
          last_modified_time DESC
        LIMIT ?
        """

        if sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK {
            sqlite3_bind_int(stmt, 1, Int32(limit))
            while sqlite3_step(stmt) == SQLITE_ROW {
                let convID = String(cString: sqlite3_column_text(stmt, 0))
                let rawTitle = String(cString: sqlite3_column_text(stmt, 1))
                let statusStr = String(cString: sqlite3_column_text(stmt, 2))
                let notIdle = sqlite3_column_int(stmt, 3) != 0
                let modTimeStr = String(cString: sqlite3_column_text(stmt, 4))
                let workspaceRaw = String(cString: sqlite3_column_text(stmt, 5))

                let cleanTitle = Self.sanitizeTitle(rawTitle)
                guard !cleanTitle.isEmpty, !cleanTitle.hasPrefix("Return {") else { continue }

                let isRunning = (statusStr == "CASCADE_RUN_STATUS_RUNNING") || notIdle
                let updatedAt = parseTimestamp(modTimeStr) ?? now
                let workspaceName = extractWorkspaceName(workspaceRaw)

                let state: AgentTaskState
                if isRunning {
                    state = .running
                } else if now.timeIntervalSince(updatedAt) <= unreadLookbackSeconds,
                          isNativelyUnread(conversationID: convID, updatedAt: updatedAt, annotationsDir: annotationsDir) {
                    state = .completedUnread
                } else {
                    state = .idle
                }

                tasks.append(AgentTask(
                    id: "antigravity:\(convID)",
                    providerID: "antigravity",
                    threadID: convID,
                    title: cleanTitle,
                    workspaceName: workspaceName,
                    status: state,
                    updatedAt: updatedAt,
                    tokensUsed: nil,
                    deepLinkURL: nil
                ))
            }
        }
        sqlite3_finalize(stmt)
        return tasks
    }

    /// Reads Antigravity's native `last_user_view_time` from `annotations/<conversation_id>.pbtxt`.
    /// When the user opens the conversation inside Antigravity, `last_user_view_time` advances past `updatedAt`.
    private func isNativelyUnread(conversationID: String, updatedAt: Date, annotationsDir: URL) -> Bool {
        let pbtxtURL = annotationsDir.appendingPathComponent("\(conversationID).pbtxt")
        guard let content = try? String(contentsOf: pbtxtURL, encoding: .utf8) else {
            // If no annotation file exists yet for a recently updated conversation, treat as unread only if very fresh.
            return Date().timeIntervalSince(updatedAt) < 1800
        }
        guard let viewDate = Self.parseLastUserViewTime(from: content) else {
            return false
        }
        // 2-second tolerance absorbs timestamp write ordering between DB and pbtxt.
        return updatedAt.timeIntervalSince(viewDate) > 2.0
    }

    static func parseLastUserViewTime(from pbtxt: String) -> Date? {
        guard let keyRange = pbtxt.range(of: "last_user_view_time:") else { return nil }
        let tail = pbtxt[keyRange.upperBound...]
        guard let secRange = tail.range(of: "seconds:") else { return nil }
        let afterSec = tail[secRange.upperBound...]
        let digits = afterSec.prefix(while: { $0.isNumber })
        guard let seconds = Double(digits), seconds > 0 else { return nil }
        return Date(timeIntervalSince1970: seconds)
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

    private func parseTimestamp(_ raw: String) -> Date? {
        let normalized = raw.replacingOccurrences(of: " ", with: "T")
        return isoFrac.date(from: normalized) ?? isoStd.date(from: normalized)
    }

    private func extractWorkspaceName(_ raw: String) -> String? {
        guard !raw.isEmpty else { return nil }
        if let range = raw.range(of: "file://") {
            let sub = raw[range.upperBound...]
            let path = sub.split(whereSeparator: { $0 == "\"" || $0 == "," || $0 == "]" || $0 == " " }).first.map(String.init) ?? ""
            let name = URL(fileURLWithPath: path).lastPathComponent
            return name.isEmpty ? nil : name
        }
        return nil
    }

    private static func sanitizeTitle(_ raw: String) -> String {
        let oneLine = raw
            .replacingOccurrences(of: "\r", with: " ")
            .replacingOccurrences(of: "\n", with: " ")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        if oneLine.count > 44 {
            return String(oneLine.prefix(43)) + "…"
        }
        return oneLine
    }
}
