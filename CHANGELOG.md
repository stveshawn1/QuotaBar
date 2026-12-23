# Changelog

All notable changes to QuotaBar are documented here.

## [1.1.0] - 2026-12-23

### Added
- Direct read-only task monitors for **Claude Code** (`DirectClaudeTaskProvider`), **Cursor / Grok Build** (`DirectCursorTaskProvider`), and **DeepSeek Harness (DSH)** (`DirectDSHTaskProvider`).
- Independent parallel quota refresh (`QuotaSnapshots`) so fast local sources render immediately without waiting for slow CLI calls, retaining the last valid snapshot for up to 60 seconds during transient empty reads.
- Task-only provider cards (`ProviderQuota.visibleProviders`) so active harness tasks appear even when no quota snapshot is available, and automatically clear when finished.
- Scrollable task popover for lists longer than 5 items, with separate **Completed** vs **Unread** badges and per-task Dismiss/Mark read controls.
- 76 automated unit tests covering Codex, Claude Code, Cursor/Grok Build, DSH, quota merging, and native read-state sync.

### Fixed
- Filtered noninteractive `codex exec` jobs, automations, and subagents before `LIMIT` in `DirectCodexTaskProvider` so background runs no longer inflate unread counts or crowd out interactive conversations.
- Added read-only `fcntl(F_GETLK)` lease probing on DSH `session.lock` and filtered unseeded subagents so crashed/interrupted turns and subagents do not leave stale tasks.
- Handled Claude Code interactive Esc interrupts (`[Request interrupted by user]`), local slash commands, and `Stop` hook progress events so idle CLI sessions clear immediately.
- Guarded Cursor/Grok Build against stale `generating` rows after editor exit, inline `subagentInfo`, `NSNull` timestamps, and editor label flipping when Grok Build exits.

## [1.0.0] - 2026-12-23

### Added
- Standalone native macOS always-on-top floating HUD (`FloatingPanel`) with frosted vibrancy, all-Spaces persistence, and position memory.
- Dual layouts: compact Pill mode and expanded Card mode with 5-hour / weekly progress bars and reset countdowns.
- Standalone direct quota adapters: `DirectAntigravityQuotaProvider` (`agy usage --json`) and `DirectCodexQuotaProvider` (`~/.codex/sessions/*.jsonl` + `state_5.sqlite`).
- Optional `CodexBarSnapshotProvider` shortcut toggle to enrich extra providers and 30-day USD estimates.
- Live 2-second local task monitor (`DirectAntigravityTaskProvider` and `DirectCodexTaskProvider`) tracking `Running` and `Completed Unread` transitions.
- Dedicated secondary `TaskPopoverPanel` floating layer that opens adjacent to hovered status badges without resizing the main HUD.
- Optional read-only companion pet engine supporting Codex 8x9 WebP spritesheets with Retina downsampling and one-click toggle.
- Bundled official icons for 34 mainstream AI coding harnesses and model subscriptions.
- Automated build (`build.sh`, `Makefile`), uninstaller (`scripts/uninstall.sh`), unit tests (`scripts/test.sh`), and GitHub Actions CI/Release workflows.
