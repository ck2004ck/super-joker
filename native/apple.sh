#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
: "${GODOT:?Set GODOT to the Godot 4.4.1 executable}"
target=${TARGET:-both}
case "$target" in ios|macos|both) ;; *) exit 2 ;; esac
version=$(sed -n 's/^config\/version="\(.*\)"/\1/p' game/project.godot)
[[ "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]
if [[ "${GITHUB_REF:-}" == refs/tags/* ]]; then [[ "$GITHUB_REF_NAME" == "v$version" ]]; fi
if [[ -n "${GITHUB_ENV:-}" ]]; then echo "BUILD_VERSION=v$version" >> "$GITHUB_ENV"; fi
out="$PWD/dist/v$version"
mkdir -p "$out" build
temp=$(mktemp -d "$PWD/build/apple.XXXXXXXX")
"$GODOT" --headless --path game --import
for suite in check variants timeout saves lan; do
  log="$temp/$suite.log"
  "$GODOT" --headless --path game --script "../tests/$suite.gd" --quit-after 1600 2>&1 | tee "$log"
  grep -q '^PASS' "$log"
  if grep -Eq 'SCRIPT ERROR:|^ERROR:' "$log"; then exit 1; fi
done
if [[ "$target" != ios ]]; then
  mac="$out/SuperJoker-v$version-macOS-universal.zip"
  [[ ! -e "$mac" ]]
  "$GODOT" --headless --path game --export-release macOS "$temp/mac.zip"
  ditto -x -k "$temp/mac.zip" "$temp/mac"
  apps=("$temp/mac/"*.app)
  app="${apps[0]}"
  plist="$app/Contents/Info.plist"
  exe=$(plutil -extract CFBundleExecutable raw "$plist")
  [[ "$(plutil -extract CFBundleShortVersionString raw "$plist")" == "$version" ]]
  plutil -extract NSLocalNetworkUsageDescription raw "$plist"
  lipo "$app/Contents/MacOS/$exe" -verify_arch arm64 x86_64
  codesign --force --sign - "$app"
  codesign --verify --deep --strict "$app"
  "$app/Contents/MacOS/$exe" --headless --quit-after 5
  ditto -c -k --keepParent "$app" "$mac"
fi
if [[ "$target" != macos ]]; then
  ipa="$out/SuperJoker-v$version-iOS-unsigned.ipa"
  proj="$out/SuperJoker-v$version-Xcode.zip"
  [[ ! -e "$ipa" && ! -e "$proj" ]]
  mkdir -p "$temp/ios" "$temp/pkg/Payload"
  "$GODOT" --headless --path game --export-release iOS "$temp/ios/SuperJoker.ipa"
  ditto -c -k --keepParent "$temp/ios" "$proj"
  xcodebuild -project "$temp/ios/SuperJoker.xcodeproj" -scheme SuperJoker \
    -configuration Release -sdk iphoneos -destination 'generic/platform=iOS' \
    -derivedDataPath "$temp/DerivedData" CONFIGURATION_BUILD_DIR="$temp/products" \
    CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO CODE_SIGN_IDENTITY= DEVELOPMENT_TEAM= \
    ARCHS=arm64 ONLY_ACTIVE_ARCH=NO build
  app="$temp/products/SuperJoker.app"
  plutil -lint "$app/Info.plist"
  plutil -extract NSLocalNetworkUsageDescription raw "$app/Info.plist"
  [[ "$(plutil -extract CFBundleShortVersionString raw "$app/Info.plist")" == "$version" ]]
  lipo "$app/SuperJoker" -verify_arch arm64
  ditto "$app" "$temp/pkg/Payload/SuperJoker.app"
  ditto -c -k --keepParent "$temp/pkg/Payload" "$ipa"
  unzip -tq "$ipa"
fi
shasum -a 256 "$out"/SuperJoker-*
