import AppKit
import Foundation

/// Protocol for pluggable quota data sources.
/// Standalone direct providers run with zero external dependencies; CodexBar acts as an optional shortcut.
protocol QuotaDataSource: Sendable {
    var name: String { get }
    var kind: QuotaSourceKind { get }
    func fetchQuotas() -> [ProviderQuota]
    func invalidateCache()
}

extension QuotaDataSource {
    func invalidateCache() {}
}

/// Protocol for pluggable live task / session monitors.
protocol TaskDataSource: Sendable {
    var name: String { get }
    func fetchTasks(limit: Int) -> [AgentTask]
}

/// Central registry covering mainstream AI coding harnesses and model subscriptions.
enum ProviderRegistry {
    struct Metadata {
        let displayName: String
        let shortName: String
        let accentHex: UInt32
        let sortOrder: Int
        let appPaths: [String]
    }

    static let known: [String: Metadata] = [
        // Top coding harnesses
        "codex": Metadata(
            displayName: "Codex",
            shortName: "Codex",
            accentHex: 0x10A37F,
            sortOrder: 0,
            appPaths: ["/Applications/ChatGPT.app", "/Applications/Codex.app"]
        ),
        "antigravity": Metadata(
            displayName: "Antigravity",
            shortName: "AGY",
            accentHex: 0x4C8DF6,
            sortOrder: 1,
            appPaths: ["/Applications/Antigravity.app"]
        ),
        "claude": Metadata(
            displayName: "Claude",
            shortName: "Claude",
            accentHex: 0xD97757,
            sortOrder: 2,
            appPaths: ["/Applications/Claude.app"]
        ),
        "cursor": Metadata(
            displayName: "Cursor",
            shortName: "Cursor",
            accentHex: 0xE2E8F0,
            sortOrder: 3,
            appPaths: ["/Applications/Cursor.app"]
        ),
        "gemini": Metadata(
            displayName: "Gemini",
            shortName: "Gemini",
            accentHex: 0x60A5FA,
            sortOrder: 4,
            appPaths: ["/Applications/Antigravity.app"]
        ),
        "copilot": Metadata(
            displayName: "GitHub Copilot",
            shortName: "Copilot",
            accentHex: 0xA78BFA,
            sortOrder: 5,
            appPaths: ["/Applications/Visual Studio Code.app"]
        ),
        "windsurf": Metadata(
            displayName: "Windsurf",
            shortName: "Windsurf",
            accentHex: 0x09B6A2,
            sortOrder: 6,
            appPaths: ["/Applications/Windsurf.app"]
        ),
        "opencode": Metadata(
            displayName: "OpenCode",
            shortName: "OpenCode",
            accentHex: 0xF8FAFC,
            sortOrder: 7,
            appPaths: []
        ),
        "kiro": Metadata(
            displayName: "Kiro",
            shortName: "Kiro",
            accentHex: 0x9046FF,
            sortOrder: 8,
            appPaths: ["/Applications/Kiro.app"]
        ),
        "trae": Metadata(
            displayName: "Trae",
            shortName: "Trae",
            accentHex: 0x32F08C,
            sortOrder: 9,
            appPaths: ["/Applications/Trae.app"]
        ),
        "zed": Metadata(
            displayName: "Zed",
            shortName: "Zed",
            accentHex: 0x3B82F6,
            sortOrder: 10,
            appPaths: ["/Applications/Zed.app"]
        ),
        // Major model subscriptions & gateways
        "openai": Metadata(
            displayName: "OpenAI",
            shortName: "OpenAI",
            accentHex: 0x10A37F,
            sortOrder: 11,
            appPaths: ["/Applications/ChatGPT.app"]
        ),
        "deepseek": Metadata(
            displayName: "DeepSeek",
            shortName: "DeepSeek",
            accentHex: 0x4D6BFE,
            sortOrder: 12,
            appPaths: ["/Applications/DeepSeek Harness.app"]
        ),
        "grok": Metadata(
            displayName: "Grok Build",
            shortName: "Grok",
            accentHex: 0xF1F5F9,
            sortOrder: 13,
            appPaths: ["/Applications/Grok Build.app"]
        ),
        "xai": Metadata(
            displayName: "xAI",
            shortName: "xAI",
            accentHex: 0xF1F5F9,
            sortOrder: 14,
            appPaths: []
        ),
        "kimi": Metadata(
            displayName: "Kimi",
            shortName: "Kimi",
            accentHex: 0x38BDF8,
            sortOrder: 15,
            appPaths: []
        ),
        "moonshot": Metadata(
            displayName: "Moonshot",
            shortName: "Kimi",
            accentHex: 0x38BDF8,
            sortOrder: 16,
            appPaths: []
        ),
        "qwen": Metadata(
            displayName: "Qwen",
            shortName: "Qwen",
            accentHex: 0x6366F1,
            sortOrder: 17,
            appPaths: []
        ),
        "qwencloud": Metadata(
            displayName: "Qwen",
            shortName: "Qwen",
            accentHex: 0x6366F1,
            sortOrder: 18,
            appPaths: []
        ),
        "openrouter": Metadata(
            displayName: "OpenRouter",
            shortName: "Router",
            accentHex: 0x818CF8,
            sortOrder: 19,
            appPaths: []
        ),
        "perplexity": Metadata(
            displayName: "Perplexity",
            shortName: "PPLX",
            accentHex: 0x20B8CD,
            sortOrder: 20,
            appPaths: ["/Applications/Perplexity.app"]
        ),
        "zai": Metadata(
            displayName: "Z.ai",
            shortName: "Z.ai",
            accentHex: 0x3B82F6,
            sortOrder: 21,
            appPaths: []
        ),
        "minimax": Metadata(
            displayName: "MiniMax",
            shortName: "MiniMax",
            accentHex: 0xF43F5E,
            sortOrder: 22,
            appPaths: []
        ),
        "augment": Metadata(
            displayName: "Augment",
            shortName: "Augment",
            accentHex: 0xA855F7,
            sortOrder: 23,
            appPaths: []
        ),
        "jetbrains": Metadata(
            displayName: "JetBrains AI",
            shortName: "JB AI",
            accentHex: 0xEC4899,
            sortOrder: 24,
            appPaths: []
        ),
        "amp": Metadata(
            displayName: "Amp",
            shortName: "Amp",
            accentHex: 0xF97316,
            sortOrder: 25,
            appPaths: []
        ),
        "devin": Metadata(
            displayName: "Devin",
            shortName: "Devin",
            accentHex: 0x14B8A6,
            sortOrder: 26,
            appPaths: []
        ),
        "vertexai": Metadata(
            displayName: "Vertex AI",
            shortName: "Vertex",
            accentHex: 0x4285F4,
            sortOrder: 27,
            appPaths: []
        ),
        "ollama": Metadata(
            displayName: "Ollama",
            shortName: "Ollama",
            accentHex: 0xE2E8F0,
            sortOrder: 28,
            appPaths: ["/Applications/Ollama.app"]
        )
    ]

    static func metadata(for providerID: String) -> Metadata {
        let key = providerID.lowercased()
        if let meta = known[key] {
            return meta
        }
        return Metadata(
            displayName: providerID.capitalized,
            shortName: String(providerID.prefix(6)),
            accentHex: 0x94A3B8,
            sortOrder: 99,
            appPaths: []
        )
    }

    @MainActor
    static func openApp(for providerID: String) {
        let meta = metadata(for: providerID)
        let fm = FileManager.default
        for path in meta.appPaths where fm.fileExists(atPath: path) {
            let url = URL(fileURLWithPath: path)
            let config = NSWorkspace.OpenConfiguration()
            config.activates = true
            NSWorkspace.shared.openApplication(at: url, configuration: config) { _, _ in }
            return
        }
        let fallback = URL(fileURLWithPath: "/Applications/CodexBar.app")
        if fm.fileExists(atPath: fallback.path) {
            NSWorkspace.shared.openApplication(at: fallback, configuration: NSWorkspace.OpenConfiguration()) { _, _ in }
        }
    }
}
