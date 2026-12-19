#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")"

if [ -f "WebAssets.zip" ]; then
  rm -rf WebAssets
  mkdir -p WebAssets
  unzip -q WebAssets.zip -d WebAssets
fi

test -f "WebAssets/personal.html" || { echo "Error: WebAssets/personal.html not found"; exit 1; }

if ! command -v xcodegen >/dev/null 2>&1; then
  echo "Installing xcodegen via Homebrew..."
  brew install xcodegen
fi

xcodegen generate

xcodebuild \
  -project Manna.xcodeproj \
  -scheme Manna \
  -configuration Release \
  -sdk iphoneos \
  -destination "generic/platform=iOS" \
  -derivedDataPath build/DerivedData \
  CODE_SIGNING_ALLOWED=NO \
  CODE_SIGNING_REQUIRED=NO \
  CODE_SIGN_IDENTITY="" \
  CODE_SIGNING_ENTITLEMENTS="" \
  AD_HOC_CODE_SIGNING_ALLOWED=NO \
  DEVELOPMENT_TEAM="" \
  clean build

APP_PATH="build/DerivedData/Build/Products/Release-iphoneos/Manna.app"
test -f "$APP_PATH/WebAssets/personal.html" || { echo "Error: WebAssets missing inside Manna.app"; exit 1; }

rm -rf build/ipa Manna_v6.8.6_unsigned.ipa
mkdir -p build/ipa/Payload
cp -R "$APP_PATH" build/ipa/Payload/
rm -rf build/ipa/Payload/Manna.app/_CodeSignature
(cd build/ipa && zip -qr "../../Manna_v6.8.6_unsigned.ipa" Payload)

echo "Done! Generated: $(pwd)/Manna_v6.8.6_unsigned.ipa"
