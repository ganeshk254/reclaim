#!/bin/bash
# Builds docs/video/reclaim-launch.mp4: renders the typography, synthesizes the beat, muxes them.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")"
W="$(mktemp -d)"
swiftc -O render.swift -o "$W/render"
"$W/render" "$W/silent.mp4"
python3 make_audio.py "$W/beat.wav"
mkdir -p ../docs/video
swift mux.swift "$W/silent.mp4" "$W/beat.wav" ../docs/video/reclaim-launch.mp4
