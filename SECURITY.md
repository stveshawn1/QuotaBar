# Security Policy

## Local-Only Privacy Guarantees

QuotaBar is designed to run strictly locally on macOS:

- **Zero network calls by default**: QuotaBar does not phone home, collect analytics, or upload usage logs.
- **Read-only external access**: All external SQLite databases (`~/.codex/state_5.sqlite`, `~/.codex/thread_history_1.sqlite`, `~/Library/Application Support/Cursor/User/globalStorage/state.vscdb`, `~/.gemini/antigravity/conversation_summaries.db`), Claude Code session metadata and project logs under `~/.claude`, DeepSeek Harness projection checkpoints and `session.lock` leases under `~/.dsh` (probed via read-only `F_GETLK`), Codex session logs, CodexBar snapshots, and local pet spritesheets are accessed strictly read-only.
- **No app patching**: QuotaBar never modifies `ChatGPT.app`, `Antigravity.app`, or any signed macOS application bundle.
- **No credential storage**: QuotaBar never asks for, stores, or transmits API keys or browser cookies.

## Reporting a Vulnerability

If you discover a security or privacy issue (such as unintended file access, command injection, or data exposure), please open a private security advisory on GitHub rather than filing a public issue.
