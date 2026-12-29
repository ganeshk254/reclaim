<p align="center">
  <img src="iOS/Assets.xcassets/AppIcon.appiconset/icon.png" width="110" alt="Reclaim app icon">
</p>

<h1 align="center">Reclaim</h1>

<p align="center">
  Find near-duplicate photos and get your storage back.<br>
  <b>On-device. No account. No ads. Free and open source.</b>
</p>

<p align="center">
  <a href="https://github.com/ganeshk254/reclaim/actions/workflows/ci.yml"><img src="https://github.com/ganeshk254/reclaim/actions/workflows/ci.yml/badge.svg" alt="CI"></a>
  <img src="https://img.shields.io/badge/iOS-17%2B-red" alt="iOS 17+">
  <img src="https://img.shields.io/badge/macOS-14%2B-red" alt="macOS 14+">
  <img src="https://img.shields.io/badge/dependencies-0-brightgreen" alt="Zero dependencies">
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-MIT-blue" alt="MIT license"></a>
</p>

<p align="center">
  <img src="docs/images/demo.gif" alt="Reclaim finds 400 groups of near-duplicate photos worth 5.6 GB, then walks through keeping the best shot of each" width="300">
</p>

Reclaim groups your bursts and near-identical shots, shows how much space you'd get back, and lets you keep the best one. Nothing is deleted until you confirm, and removed photos go to *Recently Deleted*.

- **Matches what's in the picture**, not just timestamps, so retakes of the same scene are found too.
- **Three plain-language dials** for how alike, how close in time and how close in place.
- **Private by design.** Photos never leave your device. There is no network code at all. See [PRIVACY.md](PRIVACY.md).
- **iCloud aware.** Uses on-device copies first and downloads only when it has to.

## Get it

- **iPhone:** App Store link coming soon. Until then, build it below.
- **Mac:** download `Reclaim.dmg` from [Releases](https://github.com/ganeshk254/reclaim/releases).

## Build

macOS 14+, a recent Xcode, no dependencies to install.

```sh
./scripts/build_app.sh && open build/Reclaim.app     # Mac
cp iOS/Config/Local.xcconfig.example iOS/Config/Local.xcconfig   # iPhone: add your team ID
open iOS/Reclaim.xcodeproj
swift test
```

Debug builds can run on fake data, so you never touch your own photos: `RECLAIM_SAMPLE=results open build/Reclaim.app`.

## How it works

Each photo becomes a [Vision feature print](https://developer.apple.com/documentation/vision/vnfeatureprintobservation). Photos taken close together in time and place are compared, and those under your similarity threshold are chained into groups. Scores are cached on disk, so rescans are fast.

## Contributing

Issues and PRs welcome: [CONTRIBUTING.md](CONTRIBUTING.md). Security reports: [SECURITY.md](SECURITY.md). Licensed [MIT](LICENSE).
