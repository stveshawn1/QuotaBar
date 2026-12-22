# Security Policy

## Local-Only Privacy Guarantees

AgentHUD is designed to run strictly locally on macOS:

- **Zero network calls by default**: AgentHUD does not phone home, collect analytics, or upload usage logs.
- **Read-only external access**: All external SQLite databases (`~/.codex/state_5.sqlite`, `~/.gemini/antigravity/conversation_summaries.db`), session logs, CodexBar snapshots, and local pet spritesheets are accessed strictly read-only.
- **No app patching**: AgentHUD never modifies `ChatGPT.app`, `Antigravity.app`, or any signed macOS application bundle.
- **No credential storage**: AgentHUD never asks for, stores, or transmits API keys or browser cookies.

## Reporting a Vulnerability

If you discover a security or privacy issue (such as unintended file access, command injection, or data exposure), please open a private security advisory on GitHub rather than filing a public issue.
