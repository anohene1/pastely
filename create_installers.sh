#!/bin/bash

# Configuration
APP_NAME="Pastely"
SCHEME="Pastely"
BUILD_DIR="./build"
RELEASE_DIR="$BUILD_DIR/Release"
APP_PATH="$RELEASE_DIR/$APP_NAME.app"
OUTPUT_DIR="./installers"

# 1. Clean and Build
echo "Building $APP_NAME..."
xcodebuild -project "$APP_NAME.xcodeproj" \
           -scheme "$SCHEME" \
           -configuration Release \
           -destination 'generic/platform=macOS' \
           -derivedDataPath "$BUILD_DIR" \
           clean build \
           | xcbeautify 2>/dev/null || cat

if [ ! -d "$APP_PATH" ]; then
    echo "Error: App build failed. $APP_PATH not found."
    exit 1
fi

mkdir -p "$OUTPUT_DIR"

# 2. Create DMG
echo "Creating DMG..."
DMG_NAME="$APP_NAME.dmg"
DMG_PATH="$OUTPUT_DIR/$DMG_NAME"
VOL_NAME="$APP_NAME"

# Create a temporary folder for the DMG content
TMP_DMG_DIR=$(mktemp -d)
cp -r "$APP_PATH" "$TMP_DMG_DIR/"
ln -s /Applications "$TMP_DMG_DIR/Applications"

# Generate DMG using hdiutil
rm -f "$DMG_PATH"
hdiutil create \
    -volname "$VOL_NAME" \
    -srcfolder "$TMP_DMG_DIR" \
    -ov -format UDZO \
    "$DMG_PATH"

echo "✅ DMG created at: $DMG_PATH"
rm -rf "$TMP_DMG_DIR"

# 3. Create PKG (Optional)
echo "Creating PKG..."
PKG_PATH="$OUTPUT_DIR/$APP_NAME.pkg"

# Use productbuild to create a simple installer
# Note: For strict distribution, you usually need to sign this with a Developer ID Installer certificate
# passing --sign "Developer ID Installer: Your Name (TeamID)"
productbuild \
    --component "$APP_PATH" /Applications \
    "$PKG_PATH"

echo "✅ PKG created at: $PKG_PATH"

echo "--------------------------------------------------"
echo "Installers ready in $OUTPUT_DIR"
open "$OUTPUT_DIR"
