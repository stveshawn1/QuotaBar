import Foundation
import SQLite3

@main
struct QuotaBarTestRunner {
    static var passed = 0
    static var failed = 0

    static func expect(_ condition: @autoclosure () -> Bool, _ message: String, file: String = #file, line: Int = #line) {
        if condition() {
            passed += 1
        } else {
            failed += 1
            fputs("FAIL [\(URL(fileURLWithPath: file).lastPathComponent):\(line)] \(message)\n", stderr)
        }
    }

    static func main() {
        let args = CommandLine.arguments
        if args.contains("--verify-standalone") {
            runLiveStandaloneVerification()
            return
        }

        testQuotaWindowClampingAndCountdown()
        testUsageCostFormatting()
        testAgentTaskSortingOrder()
        testProviderRegistryLookup()
        testPetAnimationSpec()
        testNativeReadStateParsers()
        testIndependentQuotas()
        do {
            try testCodexTasks()
            try testClaudeTasks()
            try testDSHTasks()
            try testCursorTasks()
        } catch {
            expect(false, "Task fixture failed: \(error)")
        }

        print("QuotaBarTests: \(passed) passed, \(failed) failed")
        if failed > 0 {
            exit(1)
        }
    }

    /// End-to-end live check of the 100% standalone data path (CodexBar completely bypassed).
    static func runLiveStandaloneVerification() {
        print("=== LIVE STANDALONE VERIFICATION (ZERO CODEXBAR) ===")
        let codexQuotas = DirectCodexQuotaProvider().fetchQuotas()
        let agyQuotas = DirectAntigravityQuotaProvider().fetchQuotas()
        let agyTasks = DirectAntigravityTaskProvider().fetchTasks(limit: 8)
        let codexTasks = DirectCodexTaskProvider().fetchTasks(limit: 8)

        print("1. DirectCodexQuotaProvider (\(codexQuotas.count) items):")
        for q in codexQuotas {
            let s = q.shortWindow.map { "5h=\(Int($0.clampedPercentLeft.rounded()))% (\($0.formattedCountdown))" } ?? "n/a"
            let l = q.longWindow.map { "W=\(Int($0.clampedPercentLeft.rounded()))% (\($0.formattedCountdown))" } ?? "n/a"
            print("   [\(q.id)] \(s) | \(l) | source=\(q.sourceKind.rawValue)")
        }

        print("2. DirectAntigravityQuotaProvider (\(agyQuotas.count) items):")
        for q in agyQuotas {
            let s = q.shortWindow.map { "5h=\(Int($0.clampedPercentLeft.rounded()))% (\($0.formattedCountdown))" } ?? "n/a"
            let l = q.longWindow.map { "W=\(Int($0.clampedPercentLeft.rounded()))% (\($0.formattedCountdown))" } ?? "n/a"
            print("   [\(q.id)] \(s) | \(l) | source=\(q.sourceKind.rawValue)")
        }

        print("3. DirectAntigravityTaskProvider (\(agyTasks.count) recent, native read-state synced):")
        for t in agyTasks.prefix(5) {
            print("   [\(t.status.rawValue)] \(t.title)")
        }

        print("4. DirectCodexTaskProvider (\(codexTasks.count) recent, native read-state synced):")
        for t in codexTasks.prefix(5) {
            print("   [\(t.status.rawValue)] \(t.title)")
        }

        if codexQuotas.isEmpty || agyQuotas.isEmpty {
            fputs("WARNING: One of the direct quota providers returned empty!\n", stderr)
            exit(1)
        }
        print("=== STANDALONE PATH VERIFIED OK ===")
    }

    static func testQuotaWindowClampingAndCountdown() {
        let over = QuotaWindow(
            id: "w1", label: "5h", fullTitle: "Session",
            percentLeft: 120, windowMinutes: 300,
            resetsAt: Date().addingTimeInterval(3665), resetFallbackText: nil
        )
        expect(over.clampedPercentLeft == 100, "Percent > 100 should clamp to 100")
        expect(over.formattedCountdown.contains("1h"), "Future reset should show hours")

        let under = QuotaWindow(
            id: "w2", label: "W", fullTitle: "Weekly",
            percentLeft: -5, windowMinutes: 10080,
            resetsAt: Date().addingTimeInterval(-30), resetFallbackText: nil
        )
        expect(under.clampedPercentLeft == 0, "Percent < 0 should clamp to 0")
        expect(under.formattedCountdown == "Resetting soon", "Past reset should report impending reset")
    }

    static func testUsageCostFormatting() {
        expect(UsageCostSummary.formatTokens(500) == "500 tok", "Small token count formatting")
        expect(UsageCostSummary.formatTokens(128_000) == "128K tok", "Thousands token count formatting")
        expect(UsageCostSummary.formatTokens(5_700_000) == "5.7M tok", "Millions token count formatting")
        expect(UsageCostSummary.formatTokens(1_600_000_000) == "1.6B tok", "Billions token count formatting")

        let cost = UsageCostSummary(todayCostUSD: 5.54, last30DaysCostUSD: 155.2, last30DaysTokens: nil)
        expect(cost.formattedLine == "Today $5.54 · 30d $155", "Cost summary formatting")
    }

    static func testIndependentQuotas() {
        let now = Date()
        let window = QuotaWindow(id: "5h", label: "5h", fullTitle: "Session", percentLeft: 54,
                                 windowMinutes: 300, resetsAt: nil, resetFallbackText: nil)
        func row(_ id: String, _ kind: QuotaSourceKind, updatedAt: Date = now, cost: UsageCostSummary? = nil) -> ProviderQuota {
            ProviderQuota(id: id, displayName: id, shortName: id, accentHex: 0, shortWindow: window,
                          longWindow: nil, costSummary: cost, updatedAt: updatedAt, sourceKind: kind, taskBadge: nil)
        }
        let shortcutKey = QuotaSnapshots.SourceKey(id: "CodexBar Shortcut", kind: .codexBarShortcut)
        let codexKey = QuotaSnapshots.SourceKey(id: "Direct Codex Local Logs", kind: .direct)
        let agyKey = QuotaSnapshots.SourceKey(id: "Direct Antigravity CLI", kind: .direct)
        let customKey = QuotaSnapshots.SourceKey(id: "Direct Claude Custom", kind: .direct)

        var snapshots = QuotaSnapshots()
        let shortcutCost = UsageCostSummary(todayCostUSD: 4.5, last30DaysCostUSD: 82.0, last30DaysTokens: nil)
        snapshots.update(shortcutKey, rows: [
            row("codex", .codexBarShortcut, cost: shortcutCost),
            row("antigravity", .codexBarShortcut)
        ], now: now)
        expect(snapshots.merged(includeShortcut: true).count == 2, "Snapshot displays both quotas before direct CLI finishes")
        snapshots.update(codexKey, rows: [row("codex", .direct)], now: now)
        let early = snapshots.merged(includeShortcut: true)
        expect(early["codex"]?.sourceKind == .direct && early["antigravity"]?.shortWindow == window,
               "Direct Codex result preserves the other provider")
        expect(early["codex"]?.costSummary == shortcutCost,
               "Direct quota retains optional shortcut USD cost enrichment")
        expect(snapshots.merged(includeShortcut: false)["antigravity"] == nil, "Disabling shortcut hides its cached data")
        snapshots.update(agyKey, rows: [row("antigravity", .direct)], now: now)
        snapshots.update(customKey, rows: [row("claude", .direct)], now: now)
        expect(snapshots.merged(includeShortcut: false)["claude"]?.sourceKind == .direct,
               "Pluggable direct quota sources work without modifying QuotaSnapshots")
        snapshots.update(codexKey, rows: [], now: now.addingTimeInterval(5))
        expect(snapshots.merged(includeShortcut: false).count == 3, "A transient empty read keeps the last valid quota")
        snapshots.update(codexKey, rows: [], now: now.addingTimeInterval(61))
        expect(snapshots.merged(includeShortcut: false)["codex"] == nil, "Repeated empty reads expire cached results")
    }

    static func testCodexTasks() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }

        func execute(_ file: String, _ sql: String) throws {
            var db: OpaquePointer?
            defer { sqlite3_close(db) }
            guard sqlite3_open(dir.appendingPathComponent(file).path, &db) == SQLITE_OK,
                  sqlite3_exec(db, sql, nil, nil, nil) == SQLITE_OK else {
                throw NSError(domain: "TestSQLite", code: Int(sqlite3_errcode(db)))
            }
        }

        let log = dir.appendingPathComponent("rollout.jsonl")
        let path = log.path.replacingOccurrences(of: "'", with: "''")
        try execute("state_5.sqlite", """
            CREATE TABLE threads(id, title, first_user_message, cwd, updated_at, tokens_used, rollout_path, archived);
            INSERT INTO threads VALUES
                ('live','','','',unixepoch(),0,'',0),
                ('old','Old','','',unixepoch()-86400,0,'',0),
                ('log','Log','','',unixepoch(),0,'\(path)',0);
            """)
        let provider = DirectCodexTaskProvider(codexDir: dir)
        func status(_ id: String) -> AgentTaskState? {
            provider.fetchTasks().first { $0.threadID == id }?.status
        }

        let call = #"{"payload":{"type":"custom_tool_call"}}"# + "\n"
        let padding = String(repeating: "x", count: 32768 - call.utf8.count - 2)
        try ("中" + padding + "\n" + call).write(to: log, atomically: true, encoding: .utf8)
        expect(status("log") == .running, "Legacy scan tolerates a split UTF-8 character and detects tool calls")
        try execute("thread_history_1.sqlite", """
            CREATE TABLE thread_turns(thread_id, rollout_ordinal, status);
            INSERT INTO thread_turns VALUES
                ('live',1,'completed'),('live',2,'inProgress'),('old',1,'inProgress'),
                ('log',1,'inProgress'),('log',2,'interrupted');
            """)
        expect(status("live") == .running, "Latest native turn works without a title or rollout")
        expect(status("old") == .idle, "Stale inProgress rows expire")
        expect(status("log") == .idle, "Interrupted turn overrides earlier tool activity")
        try execute("thread_history_1.sqlite", "INSERT INTO thread_turns VALUES ('live',3,'completed')")
        expect(status("live") == .completed, "A read completion remains visible briefly")
        let unread = #"{"electron-thread-read-state-v1":{"unreadByIdentity":{"user":{"host":["live"]}}}}"#
        try unread.write(to: dir.appendingPathComponent(".codex-global-state.json"), atomically: true, encoding: .utf8)
        expect(status("live") == .completedUnread, "A completed turn follows the native unread set")
        try execute("state_5.sqlite", """
            CREATE TABLE thread_read_receipts(thread_id TEXT PRIMARY KEY, first_unread_turn TEXT);
            INSERT INTO thread_read_receipts VALUES ('live',NULL);
            """)
        expect(status("live") == .completed, "Native read receipt overrides stale JSON")
        try execute("thread_history_1.sqlite", """
            ALTER TABLE thread_turns ADD COLUMN completed_at INTEGER;
            UPDATE thread_turns SET completed_at=unixepoch()-300 WHERE rollout_ordinal=3;
            """)
        expect(status("live") == .idle, "Reopening an old completion does not refresh its badge")
        try execute("state_5.sqlite", "UPDATE thread_read_receipts SET first_unread_turn='turn'")
        try FileManager.default.removeItem(at: dir.appendingPathComponent(".codex-global-state.json"))
        expect(status("live") == .completedUnread, "SQLite receipt works without global JSON")
        try execute("thread_history_1.sqlite", "INSERT INTO thread_turns VALUES ('live',4,'failed',unixepoch())")
        expect(status("live") == .idle, "Failed Codex turns do not appear as success")
        try execute("state_5.sqlite", """
            INSERT INTO threads VALUES
                ('run1','Same check','','/tmp/work',unixepoch()-85,13567,'',0),
                ('run2','Same check','','/tmp/work',unixepoch()-1,13567,'',0);
            INSERT INTO thread_read_receipts VALUES ('run1','a'),('run2','b');
            """)
        try execute("thread_history_1.sqlite", """
            INSERT INTO thread_turns VALUES ('run1',1,'completed',unixepoch()-85),('run2',1,'completed',unixepoch()-1);
            """)
        let repeats = provider.fetchTasks().filter { $0.title == "Same check" }
        expect(repeats.map(\.id) == ["codex:run2", "codex:run1"], "Separate same-title executions appear once each")
        expect(Set(repeats.map(\.updatedAt)).count == 2, "Same-title executions retain distinct timestamps")
        let badge = ProviderQuota.visibleProviders(quotas: [:], tasks: repeats).first?.taskBadge
        expect(badge?.unreadCompletedCount == 2 && badge?.completedCount == 0, "Unread tasks count only once")
        try execute("state_5.sqlite", """
            ALTER TABLE threads ADD COLUMN source TEXT;
            ALTER TABLE threads ADD COLUMN thread_source TEXT;
            UPDATE threads SET source='vscode',thread_source='user' WHERE id='run2';
            UPDATE threads SET source='cli' WHERE id='run1';
            UPDATE threads SET source='exec' WHERE id='live';
            UPDATE threads SET source='{"subagent":"review"}' WHERE id='log';
            UPDATE threads SET source='vscode',thread_source='automation' WHERE id='old';
            UPDATE threads SET updated_at=unixepoch() WHERE id IN ('live','log','old');
            INSERT INTO threads VALUES ('job','Job','','',unixepoch(),0,'',0,'exec','user');
            INSERT INTO thread_read_receipts VALUES ('job','turn');
            """)
        try execute("thread_history_1.sqlite", "INSERT INTO thread_turns VALUES ('job',1,'completed',unixepoch())")
        expect(provider.fetchTasks(limit: 2).map(\.threadID) == ["run2","run1"],
               "Exclude exec jobs, automation and subagents before limiting the interactive list")
        expect(provider.fetchTasks().count == 2, "Background receipts cannot inflate the unread count")


    }

    static func testClaudeTasks() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: dir) }
        let project = dir.appendingPathComponent("projects/sample")
        let sessions = dir.appendingPathComponent("sessions")
        for folder in [project, sessions] {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        }
        let provider = DirectClaudeTaskProvider(claudeDir: dir)
        let log = project.appendingPathComponent("test.jsonl")
        let session = sessions.appendingPathComponent("test.json")
        func write(_ line: String) throws {
            try line.write(to: log, atomically: true, encoding: .utf8)
        }
        try write(#"{"type":"user","cwd":"/tmp/work"}"#)
        expect(provider.fetchTasks().isEmpty, "A user message without a live process is not running")
        try "{\"pid\":\(getpid()),\"sessionId\":\"test\"}".write(to: session, atomically: true, encoding: .utf8)
        let running = provider.fetchTasks().first
        expect(running?.status == .running && running?.workspaceName == "work", "Live Claude Code session runs")
        try "{\"pid\":0,\"sessionId\":\"test\"}".write(to: session, atomically: true, encoding: .utf8)
        expect(provider.fetchTasks().isEmpty, "An invalid Claude PID cannot revive a stopped turn")
        try "{\"pid\":\(getpid()),\"sessionId\":\"test\"}".write(to: session, atomically: true, encoding: .utf8)
        try write(#"{"type":"assistant","message":{"stop_reason":"tool_use"}}"#)
        expect(provider.fetchTasks().first?.status == .running, "Claude tool use stays active")
        try write(#"{"type":"assistant","isApiErrorMessage":true,"message":{"stop_reason":"stop_sequence"}}"#)
        expect(provider.fetchTasks().isEmpty, "Claude API error does not count as success")
        try write(#"{"type":"user","message":{"role":"user","content":[{"type":"text","text":"[Request interrupted by user]"}]}}"#)
        expect(provider.fetchTasks().isEmpty, "Claude Esc interrupt clears running state while process stays alive")
        try write(#"{"type":"user","message":{"role":"user","content":"<local-command-stdout>Cost: $0.00</local-command-stdout>"}}"#)
        expect(provider.fetchTasks().isEmpty, "Claude local slash command output is not treated as running")
        try write(#"{"type":"assistant","message":{"stop_reason":"end_turn"}}"# + "\n" + #"{"type":"progress","data":{"type":"hook_progress","hookEvent":"Stop"}}"#)
        expect(provider.fetchTasks().first?.status == .completed, "Claude Stop hook progress does not mask a completed turn")
        try write(#"{"type":"assistant","cwd":"","message":{"stop_reason":"end_turn"}}"#)
        expect(provider.fetchTasks().first?.workspaceName == nil, "Empty Claude cwd does not fabricate a workspace name")
        try FileManager.default.removeItem(at: session)
        try write(#"{"type":"assistant","message":{"stop_reason":"end_turn"}}"# + "\n" + #"{"type":"last-prompt"}"#)
        let done = provider.fetchTasks()
        expect(done.first?.status == .completed, "Claude completion survives CLI exit and metadata")
        let cards = ProviderQuota.visibleProviders(quotas: [:], tasks: done)
        expect(cards.first?.id == "claude" && cards.first?.taskBadge?.completedCount == 1, "Show a task without quota data")
        try FileManager.default.setAttributes([.modificationDate: Date().addingTimeInterval(-150)], ofItemAtPath: log.path)
        expect(ProviderQuota.visibleProviders(quotas: [:], tasks: provider.fetchTasks()).isEmpty, "Task-only card expires")
    }

    static func testDSHTasks() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let checkpoints = root.appendingPathComponent("storages/session_projcache/sessions")
        let directory = root.appendingPathComponent("sessions/test/session-a")
        for folder in [checkpoints, directory] {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        }
        let provider = DirectDSHTaskProvider(root: root)
        let file = checkpoints.appendingPathComponent("session-a.json")
        func checkpoint(openTurn: Bool, usageTurn: Int?, seeded: Bool = false, subagentMode: String? = nil, descriptorSeen: Bool = false, cwd: String = "/tmp/work") throws {
            let last = usageTurn.map { "{\"turn\":\($0),\"buckets\":{\"outputTokens\":2}}" } ?? "null"
            let subagentVal = subagentMode.map { "{\"identity\":{\"mode\":\"\($0)\"}}" } ?? "{}"
            let json = """
            {"record":{"identity":{"cwd":"\(cwd)","isSeeded":\(seeded)},"rows":{
              "turnBoundary":{"val":{"lastTurn":2,"openTurnStartSeq":\(openTurn ? "4" : "null"),
                "lastStepBoundary":{"kind":"\(openTurn ? "start" : "end")"}}},
              "tokenUsage":{"val":{"last":\(last)}},"title":{"val":"Check state"},
              "subagent":{"val":\(subagentVal)},"subagentTiming":{"val":{"descriptorSeen":\(descriptorSeen)}}
            }}}
            """
            try json.write(to: file, atomically: true, encoding: .utf8)
        }

        try checkpoint(openTurn: true, usageTurn: nil)
        let lock = directory.appendingPathComponent("session.lock")
        let fd = open(lock.path, O_CREAT | O_RDWR | O_EXLOCK | O_NONBLOCK, 0o600)
        guard fd >= 0 else { throw NSError(domain: NSPOSIXErrorDomain, code: Int(errno)) }
        expect(provider.fetchTasks().first?.status == .running, "DSH open turn with a writer is running")
        close(fd)
        expect(provider.fetchTasks().isEmpty, "DSH crash leaves a checkpoint but no live lock")
        try checkpoint(openTurn: false, usageTurn: nil)
        expect(provider.fetchTasks().isEmpty, "DSH request failure is not a completion")
        try checkpoint(openTurn: false, usageTurn: 1)
        expect(provider.fetchTasks().isEmpty, "DSH never counts output from a prior turn")
        try checkpoint(openTurn: false, usageTurn: 2)
        let done = provider.fetchTasks().first
        expect(done?.status == .completed && done?.workspaceName == "work" && done?.providerID == "deepseek",
               "Successful DSH turn retains workspace and provider")
        try checkpoint(openTurn: false, usageTurn: 2, cwd: "")
        expect(provider.fetchTasks().first?.workspaceName == nil, "Empty DSH cwd does not fabricate a workspace name")
        try FileManager.default.setAttributes([.modificationDate: Date().addingTimeInterval(-150)], ofItemAtPath: file.path)
        expect(provider.fetchTasks().isEmpty, "DSH completion expires")
        try checkpoint(openTurn: false, usageTurn: 2, seeded: true)
        expect(provider.fetchTasks().isEmpty, "DSH inherited session is excluded")
        try checkpoint(openTurn: false, usageTurn: 2, subagentMode: "one-shot", descriptorSeen: true)
        expect(provider.fetchTasks().isEmpty, "DSH unseeded subagent session is excluded")
        try "{".write(to: file, atomically: true, encoding: .utf8)
        expect(provider.fetchTasks().isEmpty, "Partial DSH checkpoint is ignored")
    }

    static func testCursorTasks() throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: url) }
        let provider = DirectCursorTaskProvider(databaseURL: url)
        expect(provider.fetchTasks().isEmpty && !FileManager.default.fileExists(atPath: url.path), "Missing Cursor DB stays absent")
        var db: OpaquePointer?
        defer { sqlite3_close(db) }
        guard sqlite3_open(url.path, &db) == SQLITE_OK else { throw NSError(domain: "CursorFixture", code: 1) }
        func execute(_ sql: String) throws {
            guard sqlite3_exec(db, sql, nil, nil, nil) == SQLITE_OK else {
                throw NSError(domain: "CursorFixture", code: Int(sqlite3_errcode(db)))
            }
        }
        let ms = Int(Date().timeIntervalSince1970 * 1000)
        try execute("""
            CREATE TABLE cursorDiskKV(key TEXT UNIQUE ON CONFLICT REPLACE, value BLOB);
            INSERT INTO cursorDiskKV VALUES
                ('composerData:a','{"composerId":"a","status":"generating","lastUpdatedAt":\(ms)}'),
                ('composerData:b','{"composerId":"b","status":"aborted","lastUpdatedAt":\(ms)}'),
                ('composerData:c','{"composerId":"c","status":"generating","createdAt":1}'),
                ('composerData:d','{"composerId":"d","status":"generating","isDraft":true,"createdAt":\(ms)}'),
                ('composerData:e','invalid'),
                ('composerData:sub','{"composerId":"sub","status":"generating","subagentInfo":{"parentComposerId":"a"},"lastUpdatedAt":\(ms)}');
            """)
        let tasks = provider.fetchTasks()
        let grok = DirectCursorTaskProvider(editor: .active(in: ["Grok Build.app"]), databaseURL: url)
        let grokTasks = grok.fetchTasks()
        expect(grokTasks.count == 1 && grokTasks.first?.providerID == "grok" && grokTasks.first?.status == .running,
               "Grok Build displays the shared composer under its own name")
        expect(grokTasks.first?.id == tasks.first?.id, "Switching editor preserves shared task identity")
        expect(DirectCursorTaskProvider.Editor.active(in: ["Cursor.app", "Grok Build.app"]) == .cursor,
               "Shared profile has one owner when both editors run")
        expect(DirectCursorTaskProvider.Editor.active(in: [], fallback: .grok) == .grok,
               "Quitting Grok Build preserves its identity for finished tasks")
        let grokCrashed = DirectCursorTaskProvider(editor: .grok, isEditorRunning: false, databaseURL: url)
        expect(grokCrashed.fetchTasks().isEmpty, "Stale generating composer clears when Grok Build is not running")
        expect(tasks.count == 1 && tasks.first?.status == .running, "Only a current generating Cursor composer runs")
        try execute("""
            CREATE TABLE composerHeaders(composerId TEXT PRIMARY KEY, value TEXT, isArchived INTEGER, isSubagent INTEGER);
            INSERT INTO composerHeaders VALUES ('a','{"hasUnreadMessages":true,"lastUpdatedAt":null}',0,0);
            UPDATE cursorDiskKV SET value='{"composerId":"a","status":"completed","lastUpdatedAt":null,"createdAt":\(ms)}' WHERE key='composerData:a';
            """)
        expect(grok.fetchTasks().first?.status == .completedUnread, "Grok Build honors unread header and handles null lastUpdatedAt")
        let unread = provider.fetchTasks()
        expect(unread.first?.status == .completedUnread, "Cursor reads native unread header")
        let meta = ProviderRegistry.metadata(for: "cursor")
        let quota = ProviderQuota(id: "cursor", displayName: meta.displayName, shortName: meta.shortName,
                                  accentHex: meta.accentHex, shortWindow: nil, longWindow: nil, costSummary: nil,
                                  updatedAt: Date(), sourceKind: .codexBarShortcut, taskBadge: nil)
        let cards = ProviderQuota.visibleProviders(quotas: ["cursor": quota], tasks: unread)
        expect(cards.count == 1 && cards.first?.taskBadge?.unreadCompletedCount == 1 &&
               cards.first?.sourceKind == .codexBarShortcut, "Merge Cursor badge into existing quota")
        try execute("UPDATE composerHeaders SET value='{\"hasUnreadMessages\":false}'")
        expect(provider.fetchTasks().first?.status == .completed, "Read Cursor completion remains briefly")
        try execute("UPDATE composerHeaders SET isArchived=1")
        expect(provider.fetchTasks().isEmpty, "Archived Cursor tasks are excluded")
        try execute("UPDATE composerHeaders SET isArchived=0, isSubagent=1")
        expect(provider.fetchTasks().isEmpty, "Cursor subagents do not duplicate parent tasks")
    }

    static func testAgentTaskSortingOrder() {
        expect(AgentTaskState.completed.badgeText == "Done", "Finished tasks share the same status")
        expect(AgentTaskState.completedUnread.badgeText == "Done · Unread", "Unread is extra detail on a finished task")
        expect(AgentTaskState.running < AgentTaskState.completedUnread, "Running sorts before unread completed")
        expect(AgentTaskState.completedUnread < AgentTaskState.idle, "Unread completed sorts before idle")
    }

    static func testProviderRegistryLookup() {
        let codex = ProviderRegistry.metadata(for: "codex")
        let agy = ProviderRegistry.metadata(for: "antigravity")
        let unknown = ProviderRegistry.metadata(for: "custom-harness")
        expect(codex.shortName == "Codex" && codex.sortOrder < agy.sortOrder, "Codex precedes Antigravity")
        expect(agy.shortName == "AGY", "Antigravity short name is AGY")
        expect(unknown.sortOrder == 99, "Unknown providers gracefully fall back")
    }

    static func testPetAnimationSpec() {
        expect(PetSpriteAtlas.columns == 8 && PetSpriteAtlas.rows == 9, "Codex pet atlas grid is 8x9")
        expect(PetAnimationState.idle.frameCount == 6, "Idle row uses 6 frames")
        expect(PetAnimationState.waving.frameCount == 4, "Waving row uses 4 frames")
        expect(PetAnimationState.jumping.frameCount == 5, "Jumping row uses 5 frames")
        expect(PetAnimationState.running.frameCount == 6, "Running row uses 6 frames")
    }

    static func testNativeReadStateParsers() {
        let samplePbtxt = #"title:"Demo" last_user_view_time:{seconds:1797965942 nanos:689000000}"#
        let parsedDate = DirectAntigravityTaskProvider.parseLastUserViewTime(from: samplePbtxt)
        expect(parsedDate != nil && Int(parsedDate!.timeIntervalSince1970) == 1797965942, "Parses AGY last_user_view_time")

        let sampleCodexJSON = """
        {"electron-thread-read-state-v1":{"version":1,"unreadByIdentity":{"acct1":{"local:h1":["tid-a","tid-b"]}}}}
        """.data(using: .utf8)!
        let unreadSet = DirectCodexTaskProvider.parseNativeUnreadThreadIDs(from: sampleCodexJSON)
        expect(unreadSet == Set(["tid-a", "tid-b"]), "Parses Codex native unreadByIdentity set")
    }
}
