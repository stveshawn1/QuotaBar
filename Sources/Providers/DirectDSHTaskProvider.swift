import Foundation
import Darwin

/// DSH publishes per-session projection checkpoints. Read only the turn metadata,
/// without opening compressed transcripts or loading the harness runtime.
struct DirectDSHTaskProvider: TaskDataSource {
    let name = "Direct DeepSeek Harness Tasks"
    var root = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".dsh")

    func fetchTasks(limit: Int = 12) -> [AgentTask] {
        let directory = root.appendingPathComponent("storages/session_projcache/sessions")
        let now = Date()
        let files = (try? FileManager.default.contentsOfDirectory(
            at: directory, includingPropertiesForKeys: [.contentModificationDateKey], options: .skipsHiddenFiles
        )) ?? []
        let recent = files.compactMap { file -> (URL, Date)? in
            guard file.pathExtension == "json",
                  let date = try? file.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate,
                  (-60..<600).contains(now.timeIntervalSince(date)) else { return nil }
            return (file, date)
        }.sorted { $0.1 > $1.1 }

        var tasks: [AgentTask] = []
        for (file, modified) in recent.prefix(48) where tasks.count < limit {
            guard let data = try? Data(contentsOf: file),
                  let record = try? JSONDecoder().decode(Checkpoint.self, from: data).record,
                  record.identity.isSeeded != true,
                  record.rows.subagent?.val.identity == nil,
                  record.rows.subagentTiming?.val.descriptorSeen != true else { continue }
            let boundary = record.rows.turnBoundary.val
            guard boundary.lastTurn > 0 else { continue }

            let id = file.deletingPathExtension().lastPathComponent
            let status: AgentTaskState
            if boundary.openTurnStartSeq != nil {
                guard hasWriter(sessionID: id) else { continue }
                status = .running
            } else {
                // Failed requests also emit step/end. Never reuse usage from a prior turn.
                guard boundary.lastStepBoundary?.kind == "end",
                      let last = record.rows.tokenUsage?.val.last, last.turn == boundary.lastTurn,
                      last.buckets.outputTokens > 0 else { continue }
                status = .finished(at: modified, unread: false, now: now)
            }
            guard status != .idle else { continue }
            let title = record.rows.title?.val.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            let cwd = record.identity.cwd?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            tasks.append(AgentTask(
                id: "deepseek:\(id)", providerID: "deepseek", threadID: id,
                title: title.isEmpty ? "DeepSeek Harness" : String(title.prefix(60)),
                workspaceName: cwd.isEmpty ? nil : URL(fileURLWithPath: cwd).lastPathComponent,
                status: status, updatedAt: modified, tokensUsed: nil, deepLinkURL: nil
            ))
        }
        return tasks
    }

    /// DSH leaves session.lock and the last checkpoint on disk after a crash.
    /// F_GETLK inspects its exclusive lease without taking a lock ourselves.
    private func hasWriter(sessionID: String) -> Bool {
        let sessions = root.appendingPathComponent("sessions")
        let projects = (try? FileManager.default.contentsOfDirectory(at: sessions, includingPropertiesForKeys: nil)) ?? []
        for project in projects {
            let lock = project.appendingPathComponent(sessionID).appendingPathComponent("session.lock")
            let fd = open(lock.path, O_RDONLY | O_NONBLOCK | O_NOFOLLOW)
            guard fd >= 0 else { continue }
            defer { close(fd) }
            var query = flock()
            query.l_type = Int16(F_RDLCK)
            query.l_whence = Int16(SEEK_SET)
            if fcntl(fd, F_GETLK, &query) == 0 && query.l_type == F_WRLCK { return true }
        }
        return false
    }

    private struct Checkpoint: Decodable {
        let record: Record
        struct Record: Decodable {
            let identity: Identity
            let rows: Rows
        }
        struct Identity: Decodable {
            let cwd: String?
            let isSeeded: Bool?
        }
        struct Rows: Decodable {
            let turnBoundary: Row<Boundary>
            let tokenUsage: Row<Usage>?
            let title: Row<String>?
            let subagent: Row<Subagent>?
            let subagentTiming: Row<SubagentTiming>?
        }
        struct Row<Value: Decodable>: Decodable { let val: Value }
        struct Subagent: Decodable { let identity: SubagentIdentity? }
        struct SubagentIdentity: Decodable { let mode: String? }
        struct SubagentTiming: Decodable { let descriptorSeen: Bool? }
        struct Boundary: Decodable {
            let lastTurn: Int
            let openTurnStartSeq: Int?
            let lastStepBoundary: Step?
        }
        struct Step: Decodable { let kind: String }
        struct Usage: Decodable { let last: LastUsage? }
        struct LastUsage: Decodable {
            let turn: Int
            let buckets: Buckets
        }
        struct Buckets: Decodable { let outputTokens: Int }
    }
}
