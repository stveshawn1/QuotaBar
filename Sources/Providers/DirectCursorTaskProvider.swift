import Foundation
import SQLite3

/// Cursor stores generation state on the composer and read state on its sidebar header.
struct DirectCursorTaskProvider: TaskDataSource {
    // Grok Build shares Cursor's profile and composer IDs on macOS. Read the
    // database once and keep a stable task ID even when the editor changes.
    enum Editor: String {
        case cursor, grok

        static func active(in runningBundles: Set<String>, fallback: Self = .cursor) -> Self {
            if runningBundles.contains("Cursor.app") { return .cursor }
            if runningBundles.contains("Grok Build.app") { return .grok }
            return fallback
        }
    }

    var editor: Editor = .cursor
    var isEditorRunning: Bool = true
    var name: String { editor == .grok ? "Direct Grok Build Tasks" : "Direct Cursor Tasks" }
    var databaseURL = FileManager.default.homeDirectoryForCurrentUser
        .appendingPathComponent("Library/Application Support/Cursor/User/globalStorage/state.vscdb")

    func fetchTasks(limit: Int = 12) -> [AgentTask] {
        var handle: OpaquePointer?
        defer { sqlite3_close(handle) }
        guard sqlite3_open_v2(databaseURL.path, &handle, SQLITE_OPEN_READONLY, nil) == SQLITE_OK,
              let db = handle else { return [] }
        sqlite3_busy_timeout(db, 100)

        let hasHeaders = ["composerId", "value", "isArchived", "isSubagent"].allSatisfy { (column: String) in
            sqlite3_table_column_metadata(db, nil, "composerHeaders", column, nil, nil, nil, nil, nil) == SQLITE_OK
        }
        // cursorDiskKV replaces rows on write. Bound the number of conversation blobs decoded per poll.
        let sql = """
        SELECT d.value, \(hasHeaders ? "h.value, h.isArchived, h.isSubagent" : "NULL, NULL, NULL")
        FROM cursorDiskKV d
        \(hasHeaders ? "LEFT JOIN composerHeaders h ON h.composerId = substr(d.key, 14)" : "")
        WHERE d.rowid IN (
            SELECT rowid FROM cursorDiskKV WHERE key GLOB 'composerData:*'
            ORDER BY rowid DESC LIMIT 64
        )
        """
        var statement: OpaquePointer?
        defer { sqlite3_finalize(statement) }
        guard sqlite3_prepare_v2(db, sql, -1, &statement, nil) == SQLITE_OK else { return [] }
        func object(_ index: Int32) -> [String: Any]? {
            guard let bytes = sqlite3_column_blob(statement, index) else { return nil }
            let data = Data(bytes: bytes, count: Int(sqlite3_column_bytes(statement, index)))
            return try? JSONSerialization.jsonObject(with: data) as? [String: Any]
        }

        let now = Date()
        var tasks: [AgentTask] = []
        while sqlite3_step(statement) == SQLITE_ROW {
            guard sqlite3_column_int(statement, 2) == 0, sqlite3_column_int(statement, 3) == 0,
                  let composer = object(0), let id = composer["composerId"] as? String, !id.isEmpty else { continue }
            let header = object(1) ?? [:]
            let info = composer.merging(header) { existing, latest in latest is NSNull ? existing : latest }
            guard info["isArchived"] as? Bool != true, info["isDraft"] as? Bool != true,
                  info["isBestOfNSubcomposer"] as? Bool != true,
                  ((info["subagentInfo"] as? [String: Any])?["parentComposerId"] as? String)?.isEmpty ?? true,
                  let ms = (info["lastUpdatedAt"] as? Double) ?? (info["createdAt"] as? Double) else { continue }
            let updated = Date(timeIntervalSince1970: ms / 1000)
            let status: AgentTaskState
            switch composer["status"] as? String {
            case "generating", "running", "streaming":
                guard isEditorRunning, (-60..<600).contains(now.timeIntervalSince(updated)) else { continue }
                status = .running
            case "completed":
                status = .finished(at: updated, unread: info["hasUnreadMessages"] as? Bool == true, now: now)
            default: continue
            }
            guard status != .idle else { continue }
            let title = (info["name"] as? String ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            tasks.append(AgentTask(
                id: "cursor:\(id)", providerID: editor.rawValue, threadID: id,
                title: title.isEmpty ? (editor == .grok ? "Grok Build" : "Cursor Agent") : String(title.prefix(60)), workspaceName: nil,
                status: status, updatedAt: updated, tokensUsed: nil, deepLinkURL: nil
            ))
        }
        return Array(tasks.sorted { $0.updatedAt > $1.updatedAt }.prefix(limit))
    }
}
