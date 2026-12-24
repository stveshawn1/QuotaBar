<div align="center">

<img src="docs/assets/QuotaBar.png" width="104" alt="QuotaBar icon" />
<h1>QuotaBar</h1>

<p>English · <a href="README.zh-CN.md">简体中文</a></p>

<p><strong>Always-on-top macOS floating HUD for AI coding quotas and live task status.</strong><br />
Keep Codex, Antigravity, Claude Code, Cursor / Grok Build, and DeepSeek Harness tasks and rate limits visible above every window without stealing focus.</p>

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

https://github.com/user-attachments/assets/a2fa3bf7-5852-4ab3-9043-dd01333df3fc

<p><strong>30-second demo</strong> · <a href="README.zh-CN.md">中文演示</a> · <a href="https://raw.githubusercontent.com/stveshawn1/QuotaBar/main/docs/media/QuotaBar-en.mp4">Download MP4</a></p>

<sub>Demo data and simulated app switches. Claude quotas use the optional CodexBar snapshot.</sub>

</div>

## Screenshots

<img src="docs/assets/screenshot-pill.png" alt="QuotaBar Floating Pill Mode with Hover Task Overlay" width="840" />

<br /><br />

<img src="docs/assets/screenshot-card-popover.png" alt="QuotaBar Expanded Card Mode with Adjacent Task Overlay" width="840" />

## Why QuotaBar

Menu bar quota trackers stay hidden behind a tiny icon, and macOS desktop widgets disappear the moment you maximize an IDE or browser. When you run Codex and Antigravity in parallel, you either interrupt your flow clicking menus to check rolling windows, or miss finished background tasks sitting behind another Space.

QuotaBar pins a compact frosted-glass bar directly above your workspace (including full-screen apps) without stealing keyboard focus. Glance up for remaining 5-hour and weekly percentages, hover a live badge to see active or unread tasks in an independent overlay, and click any provider to jump straight into its desktop app.

## Experience and Usage

### 1. Glanceable Pill Mode (Default)

During active work, QuotaBar stays collapsed as a single frosted capsule anchored wherever you drag it (position persists across restarts):

- Shows official brand icons alongside **weekly** remaining percentages by default with health color dots (emerald `>= 45%`, amber `20–44%`, coral `< 20%`).
- Right-click the bar or click the QuotaBar menu bar icon and select **Show 5h alongside Weekly** to add the 5-hour window in both layouts. Uncheck it for weekly only. This preference persists across launches and leaves task badges unchanged.
- Stays visible across all macOS Spaces and above full-screen windows, while `.nonactivatingPanel` ensures dragging or clicking controls never interrupts typing in your editor.
- Click any provider segment (e.g. `Codex`, `AGY`, `Claude`, `Cursor`, `Grok`, `DeepSeek`) to immediately bring its registered desktop app to the front.

### 2. Live Running & Native Unread Task Overlay

QuotaBar checks local data every **1.5 seconds** for Codex, Claude Code, Cursor / Grok Build, DeepSeek Harness (DSH), and Antigravity. A task can appear even when no quota is available. Hover its badge to see details. Lists longer than five tasks scroll inside the popover.

- **Blue pill (`● 1 running`)** shows active tasks.
- **Green pill (`✓ 1 done`)** includes successful turns for two minutes and unread completions for up to seven days. The popover distinguishes **Done** from **Done · Unread**. Dismiss and Mark read affect QuotaBar only.
- **Codex** monitors interactive sessions and excludes noninteractive `codex exec` jobs, automations and subagents. It reads the latest turn and per-thread read receipt, falling back to the rollout log and Desktop unread JSON on older versions.
- **Claude Code** checks live session processes and project transcripts in `~/.claude`. Esc interrupts, local slash commands, and `Stop` hook progress do not keep the badge running. It has no native unread indicator here, and covers local Claude Code sessions rather than Claude web chats.
- **Cursor / Grok Build** reads the latest 64 locally saved composers in the default macOS profile, excluding subagents and stale generating rows when neither editor is running. Because Grok Build shares Cursor's profile on macOS, QuotaBar attributes tasks to whichever editor is active (preserving Grok Build after exit for finished tasks). Remote agents and other profiles are outside this monitor.
- **DeepSeek Harness (DSH)** reads projection checkpoints in `~/.dsh/storages/session_projcache/sessions/`, excludes inherited and subagent sessions, and checks `session.lock` via read-only `F_GETLK` so crashed or interrupted turns clear immediately.
- **Antigravity** retains its green completion badge and native annotation sync.
- **Independent floating layer**: Hovering a badge pops a separate `TaskPopoverPanel` adjacent to the badge (below/above in Pill mode, left/right in Card mode) so the main HUD never resizes or jumps around.

### 3. Expanded Card Mode & Tactile Controls

Click the right-hand `⌄` button to expand into a compact card showing progress bars, exact reset countdowns, and 30-day token or cost summaries:

- Hovering `↻` (Refresh), `⌄ / ⌃` (Expand/Collapse), or the cat button (Pet toggle) provides immediate visual feedback (glow border, spring scale, directional nudge, pointer cursor) before you even click.
- Clicking `↻` bypasses cache to pull fresh quotas directly from local CLIs/logs and flashes a green checkmark when done.
- Right-click anywhere on the HUD (or use the QuotaBar icon in the macOS menu bar) to adjust opacity (`100% / 92% / 78%`), toggle full-screen pinning, hide/show the bar, reset position, or enable Launch at Login.

### 4. Optional Companion Pet (Toggleable)

If you have Codex-compatible 8x9 pet spritesheets installed under `~/.codex/pets/`, QuotaBar loads them read-only (downsampled to Retina resolution for low RAM) and reacts to live state: idle breathing, waving on hover, jumping when clicked or when a task completes, working loop while tasks run, and alert expression if any quota drops below `15%`. The Q logo occupies the leading slot by default. Click the cat button to switch between the logo and your last selected pet. To change pets, open **Pet** in either menu. Choose a pet to enable it or **Default (QuotaBar)** to restore the logo without resizing the bar. Existing pet preferences carry over.

## Dependencies and Data Sources

QuotaBar links **only** against Apple system frameworks (`AppKit`, `SwiftUI`, `Combine`, `ImageIO`, `SQLite3`) with zero third-party Swift packages.

Data collection is cleanly decoupled into three layers:

| Layer | Requirement | Local Sources Read (Strictly Read-Only) | What It Provides |
| :--- | :--- | :--- | :--- |
| **Standalone Direct (Works Out of the Box)** | None beyond the AI tools you already use (`agy` CLI, Codex, Claude Code, Cursor / Grok Build, or DSH) | `agy usage --json`<br>`~/.codex/sessions/**/*.jsonl`<br>`~/.codex/state_5.sqlite`<br>`~/.codex/thread_history_1.sqlite`<br>`~/.codex/.codex-global-state.json`<br>`~/.claude/sessions/*.json` & `~/.claude/projects/*/*.jsonl`<br>`~/Library/Application Support/Cursor/User/globalStorage/state.vscdb`<br>`~/.dsh/storages/session_projcache/sessions/*.json` & `session.lock`<br>`~/.gemini/antigravity/conversation_summaries.db`<br>`~/.gemini/antigravity/annotations/*.pbtxt` | Full Codex & Antigravity 5h/weekly quotas, reset countdowns, 30-day Codex token totals, 1.5s live running/unread task sync across all supported harnesses |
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

Requires **macOS 14 (Sonoma) or later** (Universal binary: Apple Silicon & Intel Macs both supported).

### Option 1: One-Command Install (Recommended — No Xcode Needed)

Downloads the latest Universal `.zip` from GitHub Releases, verifies its SHA-256 checksum, installs `/Applications/QuotaBar.app`, and launches it:

```bash
curl -fsSL https://raw.githubusercontent.com/stveshawn1/QuotaBar/main/scripts/install.sh | bash
```

### Option 2: Let Your AI Agent Install It

Paste this into Codex, Claude Code, Antigravity, or Cursor:

```text
Inspect scripts/install.sh in https://github.com/stveshawn1/QuotaBar, then install and launch the latest QuotaBar Universal macOS release into /Applications/QuotaBar.app (falling back to ./build.sh --install --run if no release matches).
```

### Option 3: Download from GitHub Releases

1. Download `QuotaBar-<version>-macos-universal.zip` from [GitHub Releases](https://github.com/stveshawn1/QuotaBar/releases/latest).
2. Unzip and drag `QuotaBar.app` into `/Applications`.
3. **First-launch note (unsigned open-source build):** QuotaBar is currently ad-hoc signed rather than Apple-notarized. If you download the `.zip` in a browser and macOS Gatekeeper blocks the first launch, either open **System Settings → Privacy & Security → Open Anyway**, or run:

```bash
xattr -dr com.apple.quarantine /Applications/QuotaBar.app && open -a QuotaBar
```

*(Using Option 1 via `curl` does not attach a browser quarantine flag.)*

### Option 4: Build from Source

Requires Apple Command Line Tools (`xcode-select --install` if `swiftc` is not installed yet):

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

## Architecture

<div align="center">
<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/assets/architecture-dark.svg" />
  <source media="(prefers-color-scheme: light)" srcset="docs/assets/architecture-light.svg" />
  <img alt="QuotaBar Architecture" src="docs/assets/architecture-dark.svg" width="840" />
</picture>
</div>

See [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) for the pluggable `TaskDataSource` / `QuotaDataSource` protocols, two-layer `NSPanel` window management, and how to add a new agent harness adapter.

## License & Attributions

Released under the [MIT License](LICENSE). See [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md) for provider icon attributions (`steipete/CodexBar`, MIT) and trademark notices.
