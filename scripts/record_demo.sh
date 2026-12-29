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

# Make sure no earlier run of the app is still on screen when recording starts.
BUNDLE="$(awk -F= '/^ *APP_BUNDLE_ID/ {gsub(/ /, "", $2); id=$2} END {print id}' "$ROOT/iOS/Config/Base.xcconfig" "$ROOT/iOS/Config/Local.xcconfig" 2>/dev/null)"
xcrun simctl terminate "$SIM" "$BUNDLE" 2>/dev/null || true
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
  read -r r g b <<<"$(magick "$f" -crop 30x600+5+900 +repage -scale 1x1 -format '%[fx:int(255*r)] %[fx:int(255*g)] %[fx:int(255*b)]' info:)"
  if (( r > 244 && r < 255 && g > 236 && g < 250 && b > 232 && b < 246 )); then KEEP+=("$f"); fi
done
echo "kept ${#KEEP[@]} frames"

# Split into the list phase and the review phase: a review screen is mostly a saturated photo.
IS_REVIEW=()
for f in "${KEEP[@]}"; do
  sat="$(magick "$f" -crop 800x200+200+700 +repage -scale 1x1 -colorspace HSB -format '%[fx:int(100*g)]' info:)"
  IS_REVIEW+=("$sat")
done
LIST_N=0; for sat in "${IS_REVIEW[@]}"; do (( sat > 12 )) && break; LIST_N=$((LIST_N+1)); done
TOTAL=${#KEEP[@]}; REVIEW_N=$((TOTAL-LIST_N))

# Captions, in a band above the phone: what it's doing, in plain words.
caption() { # index -> text
  local i=$1
  if (( i < LIST_N )); then
    (( i < LIST_N*45/100 )) && echo "Scans your library for near-duplicates" || echo "400 groups found. 5.6 GB to reclaim."
  else
    local j=$((i-LIST_N))
    (( j < REVIEW_N*55/100 )) && echo "Swipe through the near-identical shots" || echo "Keep the best one. Remove the rest."
  fi
}
CAP="$WORK/cap"; mkdir -p "$CAP"
n=0
for f in "${KEEP[@]}"; do
  magick "$f" -resize 540x -background '#fbf3ef' -gravity north -splice 0x120 \
    -font /System/Library/Fonts/Helvetica.ttc -pointsize 28 -fill '#1c1c1e' -stroke '#1c1c1e' -strokewidth 0.6 \
    -annotate +0+40 "$(caption $n)" "$CAP/$(printf c%04d $n).png"
  n=$((n+1))
done
magick -delay 4 -loop 0 "$CAP"/c*.png -resize 360x -layers Optimize -colors 128 "$ROOT/docs/images/demo.gif"
ls -la "$ROOT/docs/images/demo.gif"
