#!/bin/bash
# Build the Developer ID signed, notarised Apple Silicon app and DMG. Runs on macOS.
# Set SKIP_NOTARIZE=1 for a local test build that is signed but not notarised.
set -euo pipefail
VER="${1:?usage: build-mac.sh <version>}"
NAME="Universal Servo Programmer"
IDENTITY="${SIGN_IDENTITY:-Developer ID Application: CMR Robotics Ltd (BGAUZM2TJH)}"
PROFILE="${NOTARY_PROFILE:-usp-notary}"
# Work outside the project: iCloud-synced folders add attributes that break signing.
WORK="$(mktemp -d)"

notarize() {
  [ "${SKIP_NOTARIZE:-}" = 1 ] && return 0
  xcrun notarytool submit "$1" --keychain-profile "$PROFILE" --wait | tee "$WORK/notary.log"
  grep -q "status: Accepted" "$WORK/notary.log"
}

npx @electron/packager . "$NAME" --platform=darwin --arch=arm64 \
  --icon=build/icon.icns --app-bundle-id=nz.peter.universalservoprogrammer --app-version="$VER" \
  --app-category-type=public.app-category.developer-tools --out="$WORK" --overwrite --asar \
  --ignore='^/(test|build|dist|scripts|release|release-notes|\.github|README\.md)($|/)' \
  --extend-info=build/extra.plist

APP="$WORK/$NAME-darwin-arm64/$NAME.app"

# Drop Chromium UI translations the app doesn't use (~40 MB).
find "$APP/Contents/Frameworks/Electron Framework.framework/Versions/A/Resources" \
  -maxdepth 1 -name '*.lproj' ! -name 'en.lproj' ! -name 'en_GB.lproj' -exec rm -rf {} +

node scripts/sign.js "$APP" "$IDENTITY"
codesign --verify --deep --strict "$APP"
if [ "${SKIP_NOTARIZE:-}" != 1 ]; then
  ditto -c -k --keepParent "$APP" "$WORK/app.zip"
  notarize "$WORK/app.zip"
  xcrun stapler staple "$APP"
fi

STAGE="$(mktemp -d)"
ditto "$APP" "$STAGE/$NAME.app"
ln -s /Applications "$STAGE/Applications"
cp "build/READ ME FIRST.txt" "$STAGE/READ ME FIRST.txt"

mkdir -p release
DMG="release/Universal-Servo-Programmer-$VER-arm64.dmg"
hdiutil create -volname "$NAME" -srcfolder "$STAGE" -ov -fs HFS+ -format ULMO "$DMG"
codesign --force --timestamp --sign "$IDENTITY" "$DMG"
if [ "${SKIP_NOTARIZE:-}" != 1 ]; then
  notarize "$DMG"
  xcrun stapler staple "$DMG"
  spctl -a -vv -t open --context context:primary-signature "$DMG"
fi
hdiutil verify "$DMG"
ls -lh "$DMG"
