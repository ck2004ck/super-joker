#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
: "${GODOT:?Set GODOT to the Godot 4.4.1 executable}"
target=${TARGET:-both}
case "$target" in ios|macos|both) ;; *) exit 2 ;; esac
if [[ "$target" == ios && "${GITHUB_REF:-}" == refs/heads/test/ios-1.0.11 ]]; then
  # Test builds must keep the production app, its saves and its privacy decisions intact.
  sed -i '' -e 's/^config\/version="1.0.10"/config\/version="1.0.11"/' -e 's/^config\/name="超级小丑"/config\/name="超级小丑测试"/' game/project.godot
  sed -i '' 's/"net.superjoker.ios"/"net.superjoker.ios.playtest"/' game/export_presets.cfg
fi
version=$(sed -n 's/^config\/version="\(.*\)"/\1/p' game/project.godot)
[[ "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]
if [[ "${GITHUB_REF:-}" == refs/tags/* ]]; then [[ "$GITHUB_REF_NAME" == "v$version" ]]; fi
if [[ -n "${GITHUB_ENV:-}" ]]; then echo "BUILD_VERSION=v$version" >> "$GITHUB_ENV"; fi
out="$PWD/dist/v$version"
mkdir -p "$out" build
temp=$(mktemp -d "$PWD/build/apple.XXXXXXXX")
"$GODOT" --headless --path game --import
for suite in check variants timeout saves lan ui102 table_settings; do
  log="$temp/$suite.log"
  "$GODOT" --headless --path game --script "../tests/$suite.gd" --quit-after 1600 2>&1 | tee "$log"
  grep -q '^PASS' "$log"
  if grep -Eq 'SCRIPT ERROR:|^ERROR:' "$log"; then exit 1; fi
done
if [[ "$target" != ios ]]; then
  swift native/Background.swift "$temp/install.png"
  make_image() {
    local image="$out/SuperJoker-$version-macos-$1.dmg"
    local mount="$temp/volume-$1"
    [[ ! -e "$image" ]]
    dmgbuild -s native/dmg_settings.py -D app="$2" -D art="$temp/install.png" "超级小丑" "$image"
    hdiutil verify "$image"
    mkdir "$mount"
    hdiutil attach -readonly -nobrowse -mountpoint "$mount" "$image"
    codesign --verify --deep --strict "$mount/超级小丑.app"
    [[ "$(readlink "$mount/Applications")" == /Applications ]]
    hdiutil detach "$mount"
  }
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
  for arch in arm64 x86_64; do
    xcrun swiftc -O -target "$arch-apple-macos11.0" native/Update.swift -o "$temp/update-$arch"
  done
  helper="$app/Contents/MacOS/SuperJokerUpdate"
  lipo -create "$temp/update-arm64" "$temp/update-x86_64" -output "$helper"
  codesign --force --sign - "$helper"
  lipo "$helper" -verify_arch arm64 x86_64
  codesign --force --sign - "$app"
  codesign --verify --deep --strict "$app"
  "$app/Contents/MacOS/$exe" --headless --quit-after 5
  make_image universal "$app"
  if [[ "$version" == 1.0.7 ]]; then ditto -c -k --keepParent "$app" "$mac"; fi
  for arch in x86_64 arm64; do
    label=Intel
    if [[ "$arch" == arm64 ]]; then label=AppleSilicon; fi
    split="$out/SuperJoker-v$version-macOS-$label.zip"
    [[ ! -e "$split" ]]
    variant="$temp/$label/$(basename "$app")"
    mkdir "$temp/$label"
    ditto "$app" "$variant"
    for bin in "$exe" SuperJokerUpdate; do
      dest="$variant/Contents/MacOS/$bin"
      lipo "$app/Contents/MacOS/$bin" -thin "$arch" -output "$dest"
      chmod +x "$dest"
      [[ "$(lipo -archs "$dest")" == "$arch" ]]
    done
    codesign --force --sign - "$variant/Contents/MacOS/SuperJokerUpdate"
    codesign --force --sign - "$variant"
    codesign --verify --deep --strict "$variant"
    if [[ "$(uname -m)" == "$arch" ]]; then "$variant/Contents/MacOS/$exe" --headless --quit-after 5; fi
    make_image "${arch/x86_64/x64}" "$variant"
    if [[ "$version" == 1.0.7 ]]; then
      ditto -c -k --keepParent "$variant" "$split"
      unzip -tq "$split"
    fi
  done
fi
if [[ "$target" != macos ]]; then
  ipa="$out/SuperJoker-$version-ios-unsigned.ipa"
  proj="$out/SuperJoker-$version-ios-xcode.zip"
  [[ ! -e "$ipa" && ! -e "$proj" ]]
  mkdir -p "$temp/ios" "$temp/pkg/Payload"
  "$GODOT" --headless --path game --export-release iOS "$temp/ios/SuperJoker.ipa"
  # Compile our native services in the generated app target, including in the self-sign project.
  cp native/AppleServices.mm "$temp/ios/SuperJoker/AppleServices.mm"
  sed -i '' -e 's/dummy\.cpp/dummy.mm/g' -e 's/sourcecode.cpp.cpp; path = dummy.mm/sourcecode.cpp.objcpp; path = dummy.mm/' -e 's/OTHER_LDFLAGS = "/OTHER_LDFLAGS = "-framework PhotosUI -framework ImageIO /' "$temp/ios/SuperJoker.xcodeproj/project.pbxproj"
  mv "$temp/ios/SuperJoker/dummy.cpp" "$temp/ios/SuperJoker/dummy.mm"
  printf '\n#include "AppleServices.mm"\n' >> "$temp/ios/SuperJoker/dummy.mm"
  ditto -c -k --keepParent "$temp/ios" "$proj"
  xcodebuild -project "$temp/ios/SuperJoker.xcodeproj" -scheme SuperJoker \
    -configuration Release -sdk iphoneos -destination 'generic/platform=iOS' \
    -derivedDataPath "$temp/DerivedData" CONFIGURATION_BUILD_DIR="$temp/products" \
    CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO CODE_SIGN_IDENTITY= DEVELOPMENT_TEAM= \
    ARCHS=arm64 ONLY_ACTIVE_ARCH=NO build
  app="$temp/products/SuperJoker.app"
  plutil -lint "$app/Info.plist"
  plutil -extract NSLocalNetworkUsageDescription raw "$app/Info.plist"
  [[ "$(plutil -extract NSBonjourServices.0 raw "$app/Info.plist")" == "_superjoker._tcp" ]]
  if [[ "${GITHUB_REF:-}" == refs/heads/test/ios-1.0.11 ]]; then
    [[ "$(plutil -extract CFBundleIdentifier raw "$app/Info.plist")" == "net.superjoker.ios.playtest" ]]
  fi
  [[ "$(plutil -extract CFBundleShortVersionString raw "$app/Info.plist")" == "$version" ]]
  lipo "$app/SuperJoker" -verify_arch arm64
  ditto "$app" "$temp/pkg/Payload/SuperJoker.app"
  ditto -c -k --keepParent "$temp/pkg/Payload" "$ipa"
  unzip -tq "$ipa"
fi
shasum -a 256 "$out"/SuperJoker-*
