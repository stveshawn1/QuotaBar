# AGENTS.md

Machine-first guide for coding agents working in `QuotaBar`.

## Commands

```bash
# One-command install from latest GitHub Release (no Xcode needed)
curl -fsSL https://raw.githubusercontent.com/stveshawn1/QuotaBar/main/scripts/install.sh | bash

# Build local app bundle (.build/QuotaBar.app)
./build.sh

# Build + install to /Applications/QuotaBar.app + launch
./build.sh --install --run

# Run unit tests
./scripts/test.sh

# Build universal macOS release archive (arm64 + x86_64 + sha256)
./build.sh --universal --zip

# Cleanly remove installed app and LaunchAgent
./scripts/uninstall.sh
```

## Repository Map

- `Sources/main.swift`: `NSApplicationDelegate`, status bar menu, panel lifecycle wiring.
- `Sources/Models/AgentModels.swift`: Unified `ProviderQuota`, `QuotaWindow`, `AgentTask`, `AgentTaskState`, `ProviderQuota.visibleProviders`, layout/opacity enums.
- `Sources/Models/QuotaSnapshots.swift`: Per-source parallel quota snapshot cache (60s empty-read retention) and direct-first + optional shortcut merger.
- `Sources/Providers/DataProvider.swift`: `QuotaDataSource` / `TaskDataSource` protocols and `ProviderRegistry` metadata + app launching.
- `Sources/Providers/DirectAntigravityQuotaProvider.swift`: Standalone `agy usage --json` adapter.
- `Sources/Providers/DirectCodexQuotaProvider.swift`: Standalone `~/.codex/sessions/*.jsonl` + `state_5.sqlite` adapter.
- `Sources/Providers/DirectAntigravityTaskProvider.swift`: Read-only AGY SQLite active task monitor (filters `CORTEX_TRAJECTORY_SOURCE_CLI`).
- `Sources/Providers/DirectCodexTaskProvider.swift`: Read-only Codex SQLite + rollout tail active task monitor.
- `Sources/Providers/DirectClaudeTaskProvider.swift`: Read-only Claude Code live session PID + JSONL transcript task monitor.
- `Sources/Providers/DirectCursorTaskProvider.swift`: Read-only Cursor / Grok Build `state.vscdb` composer task monitor.
- `Sources/Providers/DirectDSHTaskProvider.swift`: Read-only DeepSeek Harness checkpoint + `F_GETLK` lock task monitor.
- `Sources/Providers/CodexBarSnapshotProvider.swift`: Optional read-only CodexBar `widget-snapshot.json` shortcut adapter.
- `Sources/Pet/PetEngine.swift`: Optional read-only `~/.codex/pets/*` 8x9 atlas loader with Retina downsampling.
- `Sources/Store/HUDStore.swift`: `@MainActor` state store, 1.5s task poll, 5s parallel quota poll, `running -> completedUnread / completed` lifecycle & manual dismiss overrides.
- `Sources/UI/FloatingPanel.swift`: Main `FloatingPanel` and independent `TaskPopoverPanel` overlay.
- `Sources/UI/HUDView.swift`: Pill/Card layouts, tactile hover buttons, status pills, and hover task popover content.
- `Sources/UI/BrandIconView.swift`: Cached loader for bundled icons in `Resources/Icons/`.
- `Sources/UI/PetSpriteView.swift`: Timed sprite frame player with graceful fallback icon.
- `Tests/QuotaBarTests.swift`: Standalone Swift test runner compiled with `swiftc`.

## Extension Points

- Add a quota adapter: implement `QuotaDataSource: Sendable` under `Sources/Providers/` and append it to `HUDStore.directQuotaSources`.
- Add a task monitor: implement `TaskDataSource: Sendable` under `Sources/Providers/` and register it in `HUDStore.taskSources` (or `HUDStore.refreshTasksAsync` if it requires foreground app state).
- Add a provider icon: drop `Brand-ProviderIcon-<id>.png` (color) or `ProviderIcon-<id>.svg` (template) into `Resources/Icons/` and add metadata in `ProviderRegistry.known`.

## Hard Boundaries

- Never add third-party Swift packages without explicit user approval; stay pure Apple SDK (`swiftc`).
- Never modify external app bundles (such as `ChatGPT.app` or `Antigravity.app`) or write to their private databases. Open external SQLite databases strictly read-only (`SQLITE_OPEN_READONLY`).
- Never write to the system clipboard or steal focus from the active foreground app.
- Never commit `.build/`, personal home directory paths, tokens, SQLite files, or real user transcripts.
- Always run `./scripts/test.sh` and `./build.sh` before finishing changes.
