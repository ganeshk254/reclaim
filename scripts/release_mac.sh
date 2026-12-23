#!/bin/bash
# Builds Reclaim.app and packages it as dist/Reclaim.dmg.
#
#   ./scripts/release_mac.sh --adhoc     ad-hoc signed (users must right-click > Open the first time)
#   ./scripts/release_mac.sh             Developer ID signed and notarized (what you want for releases)
#
# For the notarized path, set:
#   DEVELOPER_ID   e.g. "Developer ID Application: Your Name (TEAMID)"
#   NOTARY_PROFILE a notarytool keychain profile, created once with:
#                  xcrun notarytool store-credentials reclaim-notary --apple-id ... --team-id ...
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
APP="$ROOT/build/Reclaim.app"
DIST="$ROOT/dist"
DMG="$DIST/Reclaim.dmg"

"$ROOT/scripts/build_app.sh" release
mkdir -p "$DIST"
rm -f "$DMG"

if [[ "${1:-}" != "--adhoc" ]]; then
  : "${DEVELOPER_ID:?Set DEVELOPER_ID to your Developer ID Application identity}"
  : "${NOTARY_PROFILE:?Set NOTARY_PROFILE to your notarytool keychain profile}"
  echo "==> Signing with $DEVELOPER_ID"
  codesign --force --deep --options runtime --timestamp --sign "$DEVELOPER_ID" "$APP"
fi

echo "==> Creating $DMG"
STAGE="$(mktemp -d)"
cp -R "$APP" "$STAGE/"
ln -s /Applications "$STAGE/Applications"
hdiutil create -volname "Reclaim" -srcfolder "$STAGE" -ov -format UDZO "$DMG"
rm -rf "$STAGE"

if [[ "${1:-}" != "--adhoc" ]]; then
  codesign --force --sign "$DEVELOPER_ID" --timestamp "$DMG"
  echo "==> Notarizing (this takes a few minutes)"
  xcrun notarytool submit "$DMG" --keychain-profile "$NOTARY_PROFILE" --wait
  xcrun stapler staple "$DMG"
fi

echo "==> Done: $DMG"
