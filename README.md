<div align="center">

<h1>QuotaBar</h1>

<p><strong>Always-on-top macOS floating HUD for AI coding quotas and live task status.</strong><br />
Keep OpenAI Codex and Google Antigravity rate limits, running jobs, and unread completions visible above every window without stealing focus.</p>

<p>
  <a href="https://github.com/stveshawn1/QuotaBar/actions/workflows/ci.yml"><img src="https://img.shields.io/github/actions/workflow/status/stveshawn1/QuotaBar/ci.yml?style=flat-square&label=CI" alt="CI" /></a>
  <img src="https://img.shields.io/badge/macOS-14%2B%20(Universal)-111827?style=flat-square" alt="macOS 14+" />
  <img src="https://img.shields.io/badge/Swift-Zero%20Dependencies-F05138?style=flat-square" alt="Zero Dependencies" />
  <a href="LICENSE"><img src="https://img.shields.io/badge/License-MIT-10b981?style=flat-square" alt="License: MIT" /></a>
</p>

<p>
  <a href="#experience-and-usage">Experience &amp; Usage</a> ·
  <a href="#dependencies-and-data-sources">Dependencies</a> ·
  <a href="#installation">Installation</a> ·
  <a href="#architecture">Architecture</a>
</p>

<br />

<img src="docs/assets/screenshot-pill.png" alt="QuotaBar Floating Pill Mode with Hover Task Overlay" width="840" />

<br /><br />

<img src="docs/assets/screenshot-card-popover.png" alt="QuotaBar Expanded Card Mode with Adjacent Task Overlay" width="840" />

</div>

## Why QuotaBar

Menu bar quota trackers stay hidden behind a tiny icon, and macOS desktop widgets disappear the moment you maximize an IDE or browser. When you run Codex and Antigravity in parallel, you either interrupt your flow clicking menus to check rolling windows, or miss finished background tasks sitting behind another Space.

QuotaBar pins a compact frosted-glass bar directly above your workspace (including full-screen apps) without stealing keyboard focus. Glance up for remaining 5-hour and weekly percentages, hover a live badge to see active or unread tasks in an independent overlay, and click any provider to jump straight into its desktop app.

## Experience and Usage

### 1. Glanceable Pill Mode (Default)

During active work, QuotaBar stays collapsed as a single frosted capsule anchored wherever you drag it (position persists across restarts):

- Shows official brand icons alongside **5-hour** and **weekly** remaining percentages with health color dots (emerald `>= 45%`, amber `20–44%`, coral `< 20%`).
- Stays visible across all macOS Spaces and above full-screen windows, while `.nonactivatingPanel` ensures dragging or clicking controls never interrupts typing in your editor.
- Click any provider segment (`Codex` or `AGY`) to immediately bring its desktop app (`ChatGPT.app` / `Antigravity.app`) to the front.

### 2. Live Running & Native Unread Task Overlay

QuotaBar polls local read-only state every **1.5 seconds** and surfaces active badges directly beside each tool:

- **Blue pill (`● 1 running`)**: Tasks currently executing in the background.
- **Green pill (`✓ 1 unread`)**: Tasks that finished and have not yet been viewed.
- **Native read-state sync**: QuotaBar reads Antigravity's `annotations/<id>.pbtxt` (`last_user_view_time`) and Codex Desktop's `electron-thread-read-state-v1` directly. The moment you open a finished conversation inside Antigravity or Codex and clear its dot there, QuotaBar clears its unread badge automatically within ~1.5 seconds.
- **Independent floating layer**: Hovering a badge pops a separate `TaskPopoverPanel` adjacent to the badge (below/above in Pill mode, left/right in Card mode) so the main HUD never resizes or jumps around.

### 3. Expanded Card Mode & Tactile Controls

Click the right-hand `⌄` button to expand into a compact card showing progress bars, exact reset countdowns, and 30-day token or cost summaries:

- Hovering `↻` (Refresh), `⌄ / ⌃` (Expand/Collapse), or `🐾` (Pet toggle) provides immediate visual feedback (glow border, spring scale, directional nudge, pointer cursor) before you even click.
- Clicking `↻` bypasses cache to pull fresh quotas directly from local CLIs/logs and flashes a green checkmark when done.
- Right-click anywhere on the HUD (or use the small gauge icon in the macOS menu bar) to adjust opacity (`100% / 92% / 78%`), toggle full-screen pinning, hide/show the bar, reset position, or enable Launch at Login.

### 4. Optional Companion Pet (Toggleable)

If you have Codex-compatible 8x9 pet spritesheets installed under `~/.codex/pets/`, QuotaBar loads them read-only (downsampled to Retina resolution for low RAM) and reacts to live state: idle breathing, waving on hover, jumping when clicked or when a task completes, working loop while tasks run, and alert expression if any quota drops below `15%`. Click the paw icon in the card header (or right-click menu) to turn the pet off anytime.

## Dependencies and Data Sources

QuotaBar links **only** against Apple system frameworks (`AppKit`, `SwiftUI`, `Combine`, `ImageIO`, `SQLite3`) with zero third-party Swift packages.

Data collection is cleanly decoupled into three layers:

| Layer | Requirement | Local Sources Read (Strictly Read-Only) | What It Provides |
| :--- | :--- | :--- | :--- |
| **Standalone Direct (Works Out of the Box)** | None beyond the AI tools you already use (`agy` CLI and/or Codex Desktop/CLI) | `agy usage --json`<br>`~/.codex/sessions/**/*.jsonl`<br>`~/.codex/state_5.sqlite`<br>`~/.codex/.codex-global-state.json`<br>`~/.gemini/antigravity/conversation_summaries.db`<br>`~/.gemini/antigravity/annotations/*.pbtxt` | Full Codex & Antigravity 5h/weekly quotas, reset countdowns, 30-day Codex token totals, 1.5s live running/unread task sync |
| **CodexBar Shortcut (Optional Toggle)** | Optional local [CodexBar](https://github.com/steipete/CodexBar) (`brew install --cask codexbar`) | `~/Library/Group Containers/*codexbar*/widget-snapshot.json` | Extra providers (Claude, Cursor, Copilot, Gemini, DeepSeek, Kimi, Qwen, etc.) and 30-day USD cost estimates. Toggle off anytime for 100% standalone operation |
| **Companion Pet (Optional Toggle)** | Optional local pet under `~/.codex/pets/` | `~/.codex/pets/*/pet.json` + `spritesheet.webp` | Animated companion mascot; never patches `ChatGPT.app`, falls back gracefully if absent |

### Verify Standalone Mode Yourself

You can verify the 100% CodexBar-free data path directly from the terminal:

```bash
./scripts/test.sh
.build/QuotaBarTests --verify-standalone
```

This runs unit tests and executes only `DirectCodexQuotaProvider`, `DirectAntigravityQuotaProvider`, `DirectAntigravityTaskProvider`, and `DirectCodexTaskProvider` with CodexBar completely bypassed.

### Privacy & Boundaries

- Zero telemetry, zero cloud relay, zero credential storage.
- Every external SQLite database is opened strictly read-only (`SQLITE_OPEN_READONLY`).
- Never modifies `ChatGPT.app`, `Antigravity.app`, or your system clipboard.

## Installation

### Prerequisites

- **macOS 14 (Sonoma) or later** (Apple Silicon and Intel Macs both supported)
- **Apple Command Line Tools** (run `xcode-select --install` if `swiftc` is not installed yet)

### Build, Install & Launch (3 Commands)

```bash
git clone https://github.com/stveshawn1/QuotaBar.git
cd QuotaBar
./build.sh --install --run
```

This compiles an optimized native binary, bundles the 34 official provider icons, installs `/Applications/QuotaBar.app`, and launches it immediately in the top-right corner of your screen.

### Common Commands (`Makefile`)

```bash
make run          # Compile, install to /Applications/QuotaBar.app, and launch
make test         # Run unit test suite
make release-zip  # Build Universal (arm64 + x86_64) .zip + SHA256 under .build/
make uninstall    # Quit QuotaBar and remove /Applications/QuotaBar.app + LaunchAgent
```

### AI Agent Install Prompt

Copy this into Antigravity, Codex, or Claude Code:

```text
Read AGENTS.md in this repository, run ./scripts/test.sh, then build and install QuotaBar via ./build.sh --install --run.
```

## Architecture

<div align="center">
<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/assets/architecture-dark.svg" />
  <source media="(prefers-color-scheme: light)" srcset="docs/assets/architecture-light.svg" />
  <img alt="QuotaBar Architecture" src="docs/assets/architecture-dark.svg" width="840" />
</picture>
</div>

See [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) for adapter protocols, two-layer `NSPanel` window management, and how to add a new provider in one file.

## License & Attributions

Released under the [MIT License](LICENSE). See [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md) for provider icon attributions (`steipete/CodexBar`, MIT) and trademark notices.
