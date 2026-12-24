# Changelog

All notable changes to QuotaBar are documented here.

## [1.2.0] - 2026-12-24

### Added
- One-command zero-compile macOS installer (`scripts/install.sh`) that downloads the latest Universal Release `.zip`, verifies its SHA-256 checksum, installs `/Applications/QuotaBar.app`, and launches it automatically.
- QuotaBar `Q` app icon and default leading mark, with one-click switching between the logo and companion pets.
- Weekly-only default HUD mode with a persistent **Show 5h alongside Weekly** toggle in both the right-click and menu bar menus.
- Embedded inline English and Simplified Chinese 30-second demo videos in `README.md` and `README.zh-CN.md`.

### Changed
- Generalized `QuotaSnapshots` (`SourceKey`) and `HUDStore.directQuotaSources` into a pluggable protocol array matching `TaskDataSource`, with `QuotaDataSource.invalidateCache()` default protocol support.
- Updated dual-theme architecture SVGs and documentation to reflect the pluggable multi-harness `TaskDataSource` / `QuotaDataSource` / `ProviderRegistry` design and 1.5s task sync loop.
- Expanded automated unit test suite to 80 passing tests.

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
