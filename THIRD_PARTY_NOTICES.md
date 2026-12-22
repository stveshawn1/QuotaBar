# Third-Party Notices

QuotaBar includes zero external runtime Swift dependencies and links only against Apple system frameworks (`AppKit`, `SwiftUI`, `Combine`, `ImageIO`, and `SQLite3`).

## Provider Icon Assets (`Resources/Icons/`)

Selected provider icon files in `Resources/Icons/` are adapted from [steipete/CodexBar](https://github.com/steipete/CodexBar), distributed under the MIT License:

```text
MIT License
Copyright (c) Peter Steinberger (steipete)
```

All product names, logos, and brand marks (OpenAI Codex, Google Antigravity, Anthropic Claude, Cursor, Gemini, GitHub Copilot, Windsurf, DeepSeek, Kimi, Qwen, Grok, OpenRouter, Perplexity, etc.) remain the trademarks and property of their respective owners and are used solely to identify local tools on the user's machine.

## Companion Pet Spritesheets

QuotaBar does not bundle third-party character art. When enabled, the optional companion pet feature reads user-installed local spritesheets from `~/.codex/pets/` in read-only mode without modifying any external application bundle.
