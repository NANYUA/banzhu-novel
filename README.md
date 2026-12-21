# iOS Novel Reader

A modular iOS reading app built with SwiftUI, SwiftData, and the Composable Architecture.

## Tech Stack

- **Language**: Swift 5.9
- **UI**: SwiftUI (iOS 17+)
- **Persistence**: SwiftData
- **State Management**: Composable Architecture (TCA)
- **Build**: XcodeGen + SPM
- **CI**: GitHub Actions

## Requirements

- Xcode 16.4+
- iOS 17.0+ SDK
- macOS 14+ (for CI)

## Quick Start

```bash
# Architecture check (runs locally without macOS)
sh scripts/check-architecture.sh

# Generate Xcode project
xcodegen generate

# Build
xcodebuild \
  -project BanzhuNovel.xcodeproj \
  -scheme BanzhuNovel \
  -destination 'generic/platform=iOS Simulator' \
  -skipMacroValidation \
  -skipPackagePluginValidation \
  build
```

## Project Structure

```
AGENTS.md                 # Project execution rules
docs/                     # Product, architecture, engineering, and parsing docs
App/Sources/              # SwiftUI app entry + views
Packages/NovelCore/       # Business logic, models, TCA features
Packages/NovelEngine/     # Network, parsing, site-specific logic
Packages/NovelPagination/ # UIKit/TextKit layout measurement
scripts/                  # Architecture constraints checker
archive/                  # Historical snapshots for reference only
```

## Architecture

- `NovelEngine`: Pure logic layer (no UI imports). Handles networking, HTML parsing, and content decoding.
- `NovelCore`: State management (TCA), persistence (SwiftData), and features.
- `App`: SwiftUI views only. No business logic.

Package dependencies are acyclic. App directly depends on all three local packages, NovelCore depends on NovelEngine, and NovelPagination depends on NovelCore.

Project rules and current requirements are documented in [AGENTS.md](AGENTS.md) and [docs/](docs/). Historical snapshots under [archive/](archive/) are for reference and do not define current requirements.

## Testing

```bash
swift test --package-path Packages/NovelCore
swift test --package-path Packages/NovelEngine
```

## CI

Five gates on every push:
1. Architecture constraint check
2. SwiftFormat
3. SwiftLint strict
4. Xcode build (unsigned)
5. XCTest

`package-unsigned` does not run on push. It is manual-only:
run the `CI` workflow with `workflow_dispatch` and set `run_package=true`.

### Packaging

Two packaging paths. Neither of them runs on push.

- **Fast test build** — run the `Package Dev` workflow (`workflow_dispatch`).
  It skips verify, lint and tests, does a Release build only, and uploads an
  unsigned IPA named `BanzhuNovel-dev-unsigned-unverified-<sha>.ipa` plus its
  `SHA256SUMS-dev.txt` file as separate assets on a prerelease.
  It is for installing and testing only.
- **Final build** — run the `CI` workflow with `run_package=true`. The package
  job needs the verify job to pass on the same commit, then publishes the
  unsigned IPA and `SHA256SUMS.txt` as separate prerelease assets.

## License

MIT
