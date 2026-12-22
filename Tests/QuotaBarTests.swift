import Foundation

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

    static func testAgentTaskSortingOrder() {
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
