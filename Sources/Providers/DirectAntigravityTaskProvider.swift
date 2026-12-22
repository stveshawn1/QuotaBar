import Foundation
import SQLite3

/// Monitors live running and recent Antigravity conversations from `~/.gemini/antigravity/conversation_summaries.db`.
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

    func fetchTasks(limit: Int = 8) -> [AgentTask] {
        let dbPath = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent(".gemini/antigravity/conversation_summaries.db").path
        guard FileManager.default.fileExists(atPath: dbPath) else { return [] }

        var db: OpaquePointer?
        let uri = "file:\(dbPath)?mode=ro"
        guard sqlite3_open_v2(uri, &db, SQLITE_OPEN_READONLY | SQLITE_OPEN_URI, nil) == SQLITE_OK,
              let db else {
            if let db { sqlite3_close(db) }
            return []
        }
        defer { sqlite3_close(db) }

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
                let updatedAt = parseTimestamp(modTimeStr) ?? Date()
                let workspaceName = extractWorkspaceName(workspaceRaw)

                tasks.append(AgentTask(
                    id: "antigravity:\(convID)",
                    providerID: "antigravity",
                    threadID: convID,
                    title: cleanTitle,
                    workspaceName: workspaceName,
                    status: isRunning ? .running : .idle,
                    updatedAt: updatedAt,
                    tokensUsed: nil,
                    deepLinkURL: nil // Official Antigravity desktop does not yet expose conversation-by-ID deep link
                ))
            }
        }
        sqlite3_finalize(stmt)
        return tasks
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
