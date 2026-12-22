# Contributing to AgentHUD

Thanks for helping improve AgentHUD.

## Development Workflow

1. Make sure Xcode Command Line Tools are installed (`xcode-select --install`).
2. Run unit tests:
   ```bash
   ./scripts/test.sh
   ```
3. Build and test locally:
   ```bash
   ./build.sh --install --run
   ```

## Adding a New Provider Adapter

1. Create a new file under `Sources/Providers/` conforming to `QuotaDataSource` or `TaskDataSource` (must be `Sendable`).
2. Register the adapter in `Sources/Store/HUDStore.swift`.
3. Add display metadata and app launch paths in `ProviderRegistry.known` (`Sources/Providers/DataProvider.swift`).
4. Optionally drop an icon into `Resources/Icons/` (`Brand-ProviderIcon-<id>.png` for full color or `ProviderIcon-<id>.svg` for monochrome template).
5. Add unit tests in `Tests/AgentHUDTests.swift` and run `./scripts/test.sh`.

## Guidelines

- Keep zero external Swift package dependencies unless discussed in an issue first.
- Never write to third-party app bundles or databases; always open external SQLite files read-only.
- Keep commits focused and free of local machine paths or personal data.
