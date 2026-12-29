#!/bin/bash
# Records the README demo: drives the iOS app through sample data in the simulator and
# writes docs/images/demo.gif. Needs Xcode, ImageMagick (`brew install imagemagick`).
# Usage: scripts/record_demo.sh [simulator-udid-or-"booted"]
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SIM="${1:-booted}"
WORK="$(mktemp -d)"
VIDEO="$WORK/demo.mov"
FRAMES="$WORK/frames"
mkdir -p "$FRAMES"

xcrun simctl status_bar "$SIM" override --time 9:41 --batteryState charged --batteryLevel 100 --cellularBars 4 --wifiBars 3

UDID="$(xcrun simctl list devices booted | grep -Eo '[0-9A-F-]{36}' | head -1)"
ARGS=(-project "$ROOT/iOS/Reclaim.xcodeproj" -scheme Reclaim -destination "id=$UDID"
      -only-testing:ReclaimUITests/DemoTests -derivedDataPath "$WORK/dd")

# Build first, so compile time isn't in the recording.
xcodebuild build-for-testing "${ARGS[@]}" | tail -1

xcrun simctl io "$SIM" recordVideo --codec h264 --force "$VIDEO" &
REC=$!
sleep 2
TEST_RUNNER_RECORD_DEMO=1 xcodebuild test-without-building "${ARGS[@]}" | tail -3
sleep 1
kill -INT $REC; wait $REC 2>/dev/null || true

swift "$ROOT/scripts/extract_frames.swift" "$VIDEO" "$FRAMES" 10

# Keep only the stretch where the app is on screen (its paper-coloured margin fills the left edge).
KEEP=()
for f in "$FRAMES"/f*.png; do
  mean="$(magick "$f" -crop 30x600+5+900 +repage -scale 1x1 -format '%[fx:int(255*r)] %[fx:int(255*g)] %[fx:int(255*b)]' info:)"
  read -r r g b <<<"$mean"
  if (( r > 244 && r < 255 && g > 236 && g < 250 && b > 232 && b < 246 )); then KEEP+=("$f"); fi
done
echo "kept ${#KEEP[@]} frames"
magick -delay 6 -loop 0 "${KEEP[@]}" -resize 320x -layers Optimize -colors 128 "$ROOT/docs/images/demo.gif"
ls -la "$ROOT/docs/images/demo.gif"
