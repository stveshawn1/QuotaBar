import Foundation

@main
struct AgentHUDTestRunner {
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
        testQuotaWindowClampingAndCountdown()
        testUsageCostFormatting()
        testAgentTaskSortingOrder()
        testProviderRegistryLookup()
        testPetAnimationSpec()

        print("AgentHUDTests: \(passed) passed, \(failed) failed")
        if failed > 0 {
            exit(1)
        }
    }

    static func testQuotaWindowClampingAndCountdown() {
        let over = QuotaWindow(
            id: "w1", label: "5h", fullTitle: "Session",
            percentLeft: 120, windowMinutes: 300,
            resetsAt: Date().addingTimeInterval(3665), resetFallbackText: nil
        )
        expect(over.clampedPercentLeft == 100, "Percent > 100 should clamp to 100")
        expect(over.formattedCountdown.contains("1h"), "Future reset should show hours: got \(over.formattedCountdown)")

        let under = QuotaWindow(
            id: "w2", label: "周", fullTitle: "Weekly",
            percentLeft: -5, windowMinutes: 10080,
            resetsAt: Date().addingTimeInterval(-30), resetFallbackText: nil
        )
        expect(under.clampedPercentLeft == 0, "Percent < 0 should clamp to 0")
        expect(under.formattedCountdown == "即将重置", "Past reset should report impending reset")
    }

    static func testUsageCostFormatting() {
        expect(UsageCostSummary.formatTokens(500) == "500 tok", "Small token count formatting")
        expect(UsageCostSummary.formatTokens(128_000) == "128K tok", "Thousands token count formatting")
        expect(UsageCostSummary.formatTokens(5_700_000) == "5.7M tok", "Millions token count formatting")
        expect(UsageCostSummary.formatTokens(1_600_000_000) == "1.6B tok", "Billions token count formatting")

        let cost = UsageCostSummary(todayCostUSD: 5.54, last30DaysCostUSD: 155.2, last30DaysTokens: nil)
        expect(cost.formattedLine == "今日 $5.54 · 30天 $155", "Cost summary formatting")
    }

    static func testAgentTaskSortingOrder() {
        expect(AgentTaskState.running < AgentTaskState.completedUnread, "Running should sort before unread completed")
        expect(AgentTaskState.completedUnread < AgentTaskState.idle, "Unread completed should sort before idle")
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
}
