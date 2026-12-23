# QuotaBar Architecture & Dependency Strategy

## Design Goal

Keep QuotaBar lightweight, self-contained, and resilient to upstream tool updates. The UI layer never talks directly to provider-specific files or CLIs; every external signal enters through a small, replaceable adapter.

## Dependency Model

QuotaBar links only against Apple system frameworks (`AppKit`, `SwiftUI`, `Combine`, `ImageIO`, `SQLite3`). There are zero third-party Swift package dependencies.

### Layer 1: Standalone Direct Adapters (Default, No External App Needed)

- `DirectAntigravityQuotaProvider`: Runs `agy usage --json` in the background (cached for 3 minutes, invalidated on manual refresh) to parse Gemini 5-hour and weekly buckets.
- `DirectCodexQuotaProvider`: Scans the tail of the newest `~/.codex/sessions/**/*.jsonl` files for `rate_limits` events (automatically resetting expired windows to 100%) and sums 30-day token usage from `~/.codex/state_5.sqlite`.
- `DirectAntigravityTaskProvider`: Queries `~/.gemini/antigravity/conversation_summaries.db` in read-only SQLite mode every 2 seconds, filtering out headless CLI probes (`CORTEX_TRAJECTORY_SOURCE_CLI`) so only interactive conversations appear.
- `DirectCodexTaskProvider`: Reads active non-archived threads from `~/.codex/state_5.sqlite` and checks the latest turn in `~/.codex/thread_history_1.sqlite`, falling back to rollout tail events when no recognized status is available. Running turns expire after 10 minutes without thread or rollout activity. Codex uses `thread_read_receipts` before the legacy JSON unread set.
- `DirectClaudeTaskProvider`: Matches live `~/.claude/sessions/*.json` PIDs to top-level `~/.claude/projects/*/*.jsonl` turns, filtering Esc interrupts, local slash commands, and `Stop` hook progress. A successful final response remains visible after process exit.
- `DirectCursorTaskProvider`: Reads local `composerData:` entries in Cursor's global `state.vscdb` (shared with Grok Build on macOS), joins `composerHeaders` when available to resolve unread/archived/subagent flags, filters inline `subagentInfo`, and requires an active editor process for running states.
- `DirectDSHTaskProvider`: Reads `~/.dsh/storages/session_projcache/sessions/*.json` checkpoints, excludes seeded and subagent sessions, and probes `session.lock` via non-acquiring `fcntl(..., F_GETLK, ...)` to clear stale open turns after crashes or interrupts.
- `QuotaSnapshots` merges independent direct and shortcut results as they arrive. An empty read preserves the last successful result for up to 60 seconds.
- `ProviderQuota.visibleProviders` combines quota snapshots with active tasks on either refresh, including temporary cards for agents with no quota snapshot.

### Layer 2: Optional Shortcut Adapter (`CodexBarSnapshotProvider`)

If a user already runs [CodexBar](https://github.com/steipete/CodexBar) (upstream or `o1xhack/CodexBar-Mobile`), QuotaBar can optionally read its local `widget-snapshot.json` from `~/Library/Group Containers/*codexbar*/`:

- Merges fresher timestamps when CodexBar has newer data.
- Enriches direct quotas with CodexBar's 30-day USD estimates.
- Surfaces additional providers (Claude, Cursor, Copilot, Gemini, DeepSeek, Kimi, etc.) without duplicating polling logic.
- Uses defensive `Optional` decoding so upstream schema changes never crash QuotaBar. Disabling the toggle returns QuotaBar to 100% standalone mode immediately.

### Layer 3: Optional Local Pet Skins (`PetEngine`)

When enabled, `PetDiscovery` scans `~/.codex/pets/*/pet.json` in read-only mode and slices the standard 8x9 atlas (`192x208` cells) downsampled to `96x104` Retina frames for low memory usage. It never modifies `ChatGPT.app` or any signed bundle.

## Two-Layer Window Architecture

1. `FloatingPanel` (`NSPanel`, `.borderless`, `.nonactivatingPanel`, `.statusBar` level): Hosts the main Pill or Card HUD across all Spaces and above full-screen apps without stealing keyboard focus.
2. `TaskPopoverPanel` (`NSPanel`, `.popUpMenu` level): Independent secondary overlay that opens adjacent to the hovered status badge (left/right of Card, or below/above Pill) so hovering never shifts or resizes the main HUD.

## Extending QuotaBar

- **Add a new quota source**: Conform to `QuotaDataSource` in `Sources/Providers/` and register it in `HUDStore.refreshQuotasAsync`.
- **Add a new task monitor**: Conform to `TaskDataSource` in `Sources/Providers/` and append it to `HUDStore.taskSources`.
- **Add a new provider icon / app launcher**: Add an icon to `Resources/Icons/` (`Brand-ProviderIcon-<id>.png` or `ProviderIcon-<id>.svg`) and register metadata in `ProviderRegistry.known`.
