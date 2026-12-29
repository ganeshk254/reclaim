#!/bin/bash
# Records raw app footage (30 fps PNG frames) for the launch video into video/footage/.
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SIM="${1:-booted}"
OUT="$ROOT/video/footage"; rm -rf "$OUT"; mkdir -p "$OUT/raw"
WORK="$(mktemp -d)"
xcrun simctl status_bar "$SIM" override --time 9:41 --batteryState charged --batteryLevel 100 --cellularBars 4 --wifiBars 3
UDID="$(xcrun simctl list devices booted | grep -Eo '[0-9A-F-]{36}' | head -1)"
ARGS=(-project "$ROOT/iOS/Reclaim.xcodeproj" -scheme Reclaim -destination "id=$UDID" -only-testing:ReclaimUITests/DemoTests -derivedDataPath "$WORK/dd")
xcodebuild build-for-testing "${ARGS[@]}" | tail -1
BUNDLE="$(awk -F= '/^ *APP_BUNDLE_ID/ {gsub(/ /, "", $2); id=$2} END {print id}' "$ROOT/iOS/Config/Base.xcconfig" "$ROOT/iOS/Config/Local.xcconfig" 2>/dev/null)"
xcrun simctl terminate "$SIM" "$BUNDLE" 2>/dev/null || true
xcrun simctl io "$SIM" recordVideo --codec h264 --force "$WORK/f.mov" & REC=$!
sleep 2
TEST_RUNNER_RECORD_DEMO=1 xcodebuild test-without-building "${ARGS[@]}" | tail -1
sleep 1; kill -INT $REC; wait $REC 2>/dev/null || true
swift "$ROOT/scripts/extract_frames.swift" "$WORK/f.mov" "$OUT/raw" 30 2>/dev/null
# Keep only frames where the app is on screen, renumbered; note where the review screen starts/ends.
i=0; first=-1; last=-1
for f in "$OUT"/raw/f*.png; do
  read -r r g b <<<"$(magick "$f" -crop 30x600+5+900 +repage -scale 1x1 -format '%[fx:int(255*r)] %[fx:int(255*g)] %[fx:int(255*b)]' info:)"
  if (( r > 244 && r < 255 && g > 236 && g < 250 && b > 232 && b < 246 )); then
    s=$(magick "$f" -crop 800x200+200+700 +repage -scale 1x1 -colorspace HSB -format '%[fx:int(100*g)]' info:)
    if (( s > 12 )); then (( first < 0 )) && first=$i; last=$i; fi
    magick "$f" -resize 900x "$OUT/k$(printf %04d $i).png"; i=$((i+1))
  fi
done
rm -rf "$OUT/raw"
echo "$i $first $last" > "$OUT/info.txt"; cat "$OUT/info.txt"
