# Contributing

Thanks for helping make Reclaim better.

## Setup

See [Build from source](README.md#build-from-source). In short: `swift test` for the logic, `./scripts/build_app.sh` for the Mac app, and copy `iOS/Config/Local.xcconfig.example` to `Local.xcconfig` for the iPhone app. Use `RECLAIM_SAMPLE=...` to work on UI without real photos.

## Pull requests

- Open an issue first for anything bigger than a small fix, so we agree on the direction.
- Keep PRs focused. One change per PR.
- Run `swift test` and make sure the iOS target still builds.
- Add a unit test when you change matching, grouping or ignore behaviour.
- Don't add third-party dependencies. Zero dependencies is a feature.
- Never add network code, analytics or tracking. The privacy promise is the product.
- Don't commit your signing team or bundle ID. They belong in the gitignored `Local.xcconfig`.

## Commit messages

[Conventional Commits](https://www.conventionalcommits.org/), short and imperative: `fix: prevent crash when leaving a photo`.

## Code style

Plain SwiftUI and Swift concurrency. Follow the style of the surrounding code and keep comments for the non-obvious *why*.
