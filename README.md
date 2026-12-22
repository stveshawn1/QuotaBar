<div align="center">

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/assets/hero-dark.svg" />
  <source media="(prefers-color-scheme: light)" srcset="docs/assets/hero-light.svg" />
  <img alt="AgentHUD" src="docs/assets/hero-dark.svg" width="880" />
</picture>

<br />

<p>
  <a href="https://github.com/stveshawn1/AgentHUD/actions/workflows/ci.yml"><img src="https://img.shields.io/github/actions/workflow/status/stveshawn1/AgentHUD/ci.yml?style=flat-square&label=CI" alt="CI" /></a>
  <img src="https://img.shields.io/badge/macOS-14%2B%20(Universal)-111827?style=flat-square" alt="macOS 14+" />
  <img src="https://img.shields.io/badge/Swift-Pure%20Apple%20SDK-F05138?style=flat-square" alt="Pure Swift" />
  <a href="LICENSE"><img src="https://img.shields.io/badge/License-MIT-10b981?style=flat-square" alt="License: MIT" /></a>
</p>

<p>
  <a href="#quick-start">Quick Start</a> ·
  <a href="#how-dependencies-work">Dependencies</a> ·
  <a href="#architecture">Architecture</a> ·
  <a href="#agent-setup">Agent Setup</a> ·
  <a href="README.zh-CN.md">简体中文</a>
</p>

</div>

## Why AgentHUD

Menu bar quota trackers stay hidden behind a tiny icon, and macOS desktop widgets disappear the moment you maximize an editor or browser. When you run OpenAI Codex and Google Antigravity side by side, you end up clicking menus every ten minutes just to check whether a rolling window is close to empty or whether a background agent finished.

AgentHUD pins a small frosted-glass HUD above your windows (including full-screen Spaces) without stealing keyboard focus. It shows remaining 5-hour and weekly quotas, tracks live running and unread completed tasks in an independent hover overlay, and opens the corresponding desktop app on click.

## Key Capabilities

- **Always-on-top, non-activating HUD**: Built on `NSPanel` with macOS vibrancy, drag-anywhere positioning with memory, opacity presets, and optional full-screen overlay level.
- **Two layouts**: A narrow floating pill for normal work, expandable into a compact card with progress bars, reset countdowns, and 30-day usage summaries.
- **Standalone data reads**: Reads `agy usage --json`, `~/.codex/sessions/*.jsonl`, `~/.codex/state_5.sqlite`, and `~/.gemini/antigravity/conversation_summaries.db` directly in read-only mode.
- **Optional CodexBar shortcut**: If [CodexBar](https://github.com/steipete/CodexBar) is installed on your Mac, AgentHUD can optionally read its local `widget-snapshot.json` to add extra providers (Claude, Cursor, Copilot, Gemini, DeepSeek, Kimi, etc.) and 30-day USD estimates. Turn it off anytime to run 100% standalone.
- **Hover task overlay (separate floating layer)**: Polls local task state every 2 seconds. Hovering a blue `running` or green `unread` badge pops an adjacent overlay panel without resizing or shifting the main HUD.
- **Optional companion pet**: Toggleable from the card header, context menu, or status bar. Loads local 8x9 spritesheets from `~/.codex/pets/` read-only without patching `ChatGPT.app`.

## Quick Start

Requires macOS 14+ and Apple Command Line Tools (`xcode-select --install`). No Homebrew formulas or Swift packages are required.

```bash
git clone https://github.com/stveshawn1/AgentHUD.git
cd AgentHUD
./build.sh --install --run
```

Or with `make`:

```bash
make test     # Compile and run unit tests
make run      # Build, install to /Applications/AgentHUD.app, and launch
make uninstall
```

### Agent Setup

If you want a coding agent (Antigravity, Codex, Claude Code) to install, customize, or add a new provider adapter:

```text
Read AGENTS.md in this repository, run ./scripts/test.sh, then build and install AgentHUD via ./build.sh --install --run.
```

## How Dependencies Work

AgentHUD separates data collection from presentation through small adapter protocols (`QuotaDataSource` and `TaskDataSource`):

| Mode | What it needs | What you get |
| :--- | :--- | :--- |
| **Standalone (default works with zero extra apps)** | `agy` CLI and/or local `~/.codex/` logs | Codex & Antigravity quotas, 2s live running/unread task detection, app launcher |
| **CodexBar Shortcut (optional toggle)** | Local [CodexBar](https://github.com/steipete/CodexBar) (`brew install --cask codexbar`) | Additional providers (Claude, Cursor, Copilot, DeepSeek, Kimi, etc.), 30-day USD cost estimates, shared refresh cache |
| **Companion Pet (optional toggle)** | Local 8x9 spritesheet under `~/.codex/pets/` | Animated companion that reacts to running tasks, hover, clicks, and low quota (<15%) |

### Honest Limits

- **Local files only**: AgentHUD never uploads credentials or telemetry anywhere. All external SQLite databases are opened strictly read-only (`SQLITE_OPEN_READONLY`).
- **Subscription quota granularity**: Rolling percentages come from the local CLI or session logs provided by each tool. Per-task percentage splits are not exposed by upstream subscription plans (Codex threads do display per-task token counts when available).
- **Consistent task preview**: Hovering a status pill shows a read-only task detail overlay with a `Mark as Read` button for finished tasks. AgentHUD does not modify your clipboard or inject scripts into third-party apps.

## Architecture

<div align="center">
<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/assets/architecture-dark.svg" />
  <source media="(prefers-color-scheme: light)" srcset="docs/assets/architecture-light.svg" />
  <img alt="AgentHUD Architecture" src="docs/assets/architecture-dark.svg" width="880" />
</picture>
</div>

See [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) for module responsibilities, extension points, and build targets.

## License & Attributions

Released under the [MIT License](LICENSE). See [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md) for icon attributions and trademark notices.
