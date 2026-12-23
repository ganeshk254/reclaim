<p align="center">
  <img src="iOS/Assets.xcassets/AppIcon.appiconset/icon.png" width="120" alt="Reclaim app icon">
</p>

<h1 align="center">Reclaim</h1>

<p align="center">
  Find near-duplicate photos and reclaim your storage.<br>
  <b>100% on-device. No account. No ads. No upload. Free and open source.</b>
</p>

<p align="center">
  <a href="https://github.com/ganeshk254/reclaim/actions/workflows/ci.yml"><img src="https://github.com/ganeshk254/reclaim/actions/workflows/ci.yml/badge.svg" alt="CI"></a>
  <img src="https://img.shields.io/badge/iOS-17%2B-red" alt="iOS 17+">
  <img src="https://img.shields.io/badge/macOS-14%2B-red" alt="macOS 14+">
  <img src="https://img.shields.io/badge/dependencies-0-brightgreen" alt="Zero dependencies">
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-MIT-blue" alt="MIT license"></a>
</p>

<p align="center">
  <img src="docs/images/hero.png" alt="Reclaim on iPhone: welcome, scanning, and groups to review" width="720">
</p>

## What it does

Taking five shots to get one good one leaves a lot of clutter. Reclaim looks through your photo library, groups bursts and near-identical shots together, and lets you keep the best one and remove the rest. Nothing is deleted until you confirm.

- **Finds what you'd miss.** Compares what is *in* each picture, not just file names or timestamps, so retakes of the same scene are grouped even when they aren't a burst.
- **Tune what counts as similar.** Three plain-language dials: how alike the photos look, how close in time, and how close in place. Each preset comes with a real-life example.
- **Shows what you'll get back.** "23 likely extras, about 87 MB" before you delete anything.
- **Private by design.** Your photos never leave the device. There is no server, no analytics and no network code at all.
- **iCloud aware.** Uses on-device previews first and only downloads from iCloud when it has to.
- **Skip what you want to keep.** Ignore a group for a week, a month or forever.

## Install

| | |
|---|---|
| **iPhone** | App Store link coming soon. Until then, [build it yourself](#build-from-source). |
| **Mac** | Download the notarized `Reclaim.dmg` from [Releases](https://github.com/ganeshk254/reclaim/releases). |

## Build from source

Requirements: macOS 14+, a recent Xcode (the project is developed on Xcode 27) and Swift 5.9+. There are no third-party dependencies, so there is nothing to resolve or lock.

**Mac app** (no Xcode project needed)

```sh
git clone https://github.com/ganeshk254/reclaim.git
cd reclaim
./scripts/build_app.sh        # builds build/Reclaim.app, ad-hoc signed
open build/Reclaim.app
```

**iPhone app**

```sh
cp iOS/Config/Local.xcconfig.example iOS/Config/Local.xcconfig
# edit it: set your Apple team ID and a bundle ID that is unique to you
open iOS/Reclaim.xcodeproj
```

A free personal team is enough to run it on your own device.

**Tests**

```sh
swift test
```

## Try it without touching your photos

Debug builds can run against fake sample data, which is how the screenshots in this repo were made:

```sh
RECLAIM_SAMPLE=results open build/Reclaim.app    # also: welcome, denied, scanning, clean, done
```

For the simulator, set `SIMCTL_CHILD_RECLAIM_SAMPLE=results` before `xcrun simctl launch`.

## How it works

1. Each photo is loaded at about 360 px (on-device copy first, iCloud only as a fallback) and turned into a [Vision feature print](https://developer.apple.com/documentation/vision/vnfeatureprintobservation).
2. Photos are only compared with neighbours taken within your chosen time and distance window, which keeps the work close to linear instead of comparing every pair.
3. Photos whose feature-print distance is under your similarity threshold are chained into groups. Distances are cached on disk so rescans are fast.
4. You review each group, pick what to keep, and Reclaim asks Photos to delete the rest. They land in *Recently Deleted*, so you have 30 days to undo.

Code layout:

```
Sources/Shared   Matching, clustering, scanning and the views both apps share
Sources/Mac      macOS app (SwiftPM executable)
Sources/iOS      iPhone app (built by iOS/Reclaim.xcodeproj)
Tests            Unit tests
iOS/UITests      UI tests
scripts          App bundle, icon and release scripts
```

## Privacy

Reclaim has no network code. Photos are read through Apple's Photos framework, analysed on your device and never sent anywhere. See [PRIVACY.md](PRIVACY.md).

## Contributing

Bug reports and pull requests are welcome. See [CONTRIBUTING.md](CONTRIBUTING.md). Found a security problem? See [SECURITY.md](SECURITY.md).

## License

[MIT](LICENSE)
