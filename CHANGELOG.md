# Changelog

All notable changes to AgentHUD are documented here.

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
