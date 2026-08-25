#!/bin/bash
# Builds Pastely for release and packages it into a styled disk image.
#
#   scripts/dmg/build-dmg.sh [output.dmg]
#
# Produces a universal (arm64 + x86_64) build. ARCHS is passed explicitly
# because `xcodebuild build` has been observed to ignore the target's own
# ARCHS setting and emit a native-only binary.

set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
HERE="$ROOT/scripts/dmg"
DERIVED="$ROOT/build-release"
APP="$DERIVED/Build/Products/Release/Pastely.app"

cd "$ROOT"

# macOS keys the Accessibility grant to the code signature, so the identity has
# to stay the same from one release to the next or every update silently
# revokes Pastely's permission to paste. SIGN_IDENTITY keeps a build machine on
# the same certificate this machine uses. Falling back to ad-hoc keeps CI
# working without one, at the cost of that stability.
SIGN_ARGS=()
if [ -n "${SIGN_IDENTITY:-}" ]; then
  SIGN_ARGS=(CODE_SIGN_IDENTITY="$SIGN_IDENTITY" CODE_SIGN_STYLE=Manual)
elif [ -n "${CI:-}" ]; then
  echo "==> No signing identity; ad-hoc signing (users will re-grant Accessibility)"
  SIGN_ARGS=(CODE_SIGN_IDENTITY=- CODE_SIGN_STYLE=Manual DEVELOPMENT_TEAM=)
fi

echo "==> Building Release (universal)"
XCODE_ARGS=(
  -project Pastely.xcodeproj -scheme Pastely -configuration Release
  -derivedDataPath "$DERIVED" ARCHS="arm64 x86_64" ONLY_ACTIVE_ARCH=NO
  ${SIGN_ARGS[@]+"${SIGN_ARGS[@]}"} build
)

# Compiler diagnostics go to stdout, so swallowing it locally is fine but on a
# build machine it leaves nothing but "BUILD FAILED" to work from.
if [ -n "${CI:-}" ]; then
  xcodebuild "${XCODE_ARGS[@]}"
else
  xcodebuild "${XCODE_ARGS[@]}" >/dev/null
fi

VERSION=$(/usr/libexec/PlistBuddy -c "Print CFBundleShortVersionString" "$APP/Contents/Info.plist")
VOLNAME="Pastely $VERSION"
DMG="${1:-$HOME/Desktop/Pastely-$VERSION.dmg}"

echo "==> Built $VERSION [$(lipo -archs "$APP/Contents/MacOS/Pastely")]"

echo "==> Rendering background"
swift "$HERE/MakeBackground.swift" "$HERE" >/dev/null
# A single TIFF carrying both scales, so the artwork stays crisp on
# Retina instead of being upscaled from the 1x image.
tiffutil -cathidpicheck "$HERE/background.png" "$HERE/background@2x.png" \
  -out "$HERE/background.tiff" >/dev/null

echo "==> Staging"
STAGE=$(mktemp -d)
trap 'rm -rf "$STAGE" "${RW:-}"' EXIT
cp -R "$APP" "$STAGE/"
ln -s /Applications "$STAGE/Applications"
mkdir "$STAGE/.background"
cp "$HERE/background.tiff" "$STAGE/.background/"
# Volume icon: reuse the app's own icon so the mounted disk is recognisable.
if [ -f "$APP/Contents/Resources/AppIcon.icns" ]; then
  cp "$APP/Contents/Resources/AppIcon.icns" "$STAGE/.VolumeIcon.icns"
fi

# Read-write image first: Finder can only be told about layout on a
# writable volume. Size it from the payload plus slack for the metadata.
SIZE_KB=$(( $(du -sk "$STAGE" | cut -f1) + 20000 ))
RW="$STAGE.rw.dmg"
echo "==> Creating read-write image"
hdiutil create -srcfolder "$STAGE" -volname "$VOLNAME" -fs HFS+ \
  -format UDRW -size "${SIZE_KB}k" "$RW" >/dev/null

MOUNT="/Volumes/$VOLNAME"
hdiutil attach "$RW" -nobrowse -noverify -noautoopen >/dev/null
sleep 2

if [ -f "$MOUNT/.VolumeIcon.icns" ]; then
  SetFile -a C "$MOUNT" 2>/dev/null || echo "    (SetFile unavailable; skipping volume icon flag)"
fi

# Finder scripting needs a logged-in GUI session and automation permission,
# neither of which a build machine has. An unstyled disk image still installs.
echo "==> Applying Finder layout"
if ! osascript <<APPLESCRIPT
tell application "Finder"
  tell disk "$VOLNAME"
    open
    set current view of container window to icon view
    set toolbar visible of container window to false
    set statusbar visible of container window to false
    set the bounds of container window to {200, 120, 840, 520}
    set opts to the icon view options of container window
    set arrangement of opts to not arranged
    set icon size of opts to 128
    set text size of opts to 12
    set label position of opts to bottom
    set background picture of opts to file ".background:background.tiff"
    set position of item "Pastely.app" of container window to {170, 214}
    set position of item "Applications" of container window to {470, 214}
    update without registering applications
    delay 1
    close
  end tell
end tell
APPLESCRIPT
then
  echo "    (Finder unavailable; shipping an unstyled disk image)"
fi

sync
hdiutil detach "$MOUNT" >/dev/null || hdiutil detach "$MOUNT" -force >/dev/null

echo "==> Compressing"
rm -f "$DMG"
hdiutil convert "$RW" -format UDZO -imagekey zlib-level=9 -o "$DMG" >/dev/null

echo "==> Done: $DMG ($(du -h "$DMG" | cut -f1))"
