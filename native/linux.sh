#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
version=$(sed -n 's/^config\/version="\(.*\)"/\1/p' game/project.godot)
[[ "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]
if [[ "${GITHUB_REF:-}" == refs/tags/* ]]; then [[ "$GITHUB_REF_NAME" == "v$version" ]]; fi
out="$PWD/dist/v$version"
mkdir -p "$out" build
work=$(mktemp -d "$PWD/build/linux.XXXXXXXX")
"$GODOT" --headless --path game --import
for suite in check mahjong ui102; do
    "$GODOT" --headless --path game --script "../tests/$suite.gd" --quit-after 1500 2>&1 | tee "$work/$suite.log"
    grep -q '^PASS' "$work/$suite.log"
    if grep -Eq 'SCRIPT ERROR:|^ERROR:' "$work/$suite.log"; then exit 1; fi
done
for arch in x64 arm64 x86; do
    case "$arch" in
        x64) template=x86_64; deb=amd64; rpm=x86_64; hash=2fca8b443c92510f1483a883f60061ad09b46b978b2631c807cd873a47ec260d ;;
        arm64) template=arm64; deb=arm64; rpm=aarch64; hash=00cbdfcf917cc6c0ff6d3347d59e0ca1f7f45a6df1a428a0d6d8a78664d87444 ;;
        x86) template=x86_32 ;;
    esac
    base="$out/SuperJoker-$version-linux-$arch"
    dir="$work/$arch"
    portable="$dir/SuperJoker"
    mkdir -p "$portable"
    "$GODOT" --headless --path game --export-release "Linux-$template" "$portable/super-joker"
    chmod +x "$portable/super-joker"
    file "$portable/super-joker"
    install -m755 native/linux/update.sh "$portable/update.sh"
    cp dist/Godot-*.txt "$portable/"
    cp native/linux/super-joker.desktop "$portable/"
    cp game/jester.png "$portable/super-joker.png"
    tar -czf "$base.tar.gz" -C "$dir" SuperJoker
    if [[ "$arch" == x64 ]]; then "$portable/super-joker" --headless --quit-after 5; fi
    if [[ "$arch" == x86 ]]; then continue; fi
    root="$dir/root"
    install -Dm755 "$portable/super-joker" "$root/usr/lib/super-joker/super-joker"
    install -Dm644 native/linux/super-joker.desktop "$root/usr/share/applications/super-joker.desktop"
    install -Dm644 game/jester.png "$root/usr/share/icons/hicolor/512x512/apps/super-joker.png"
    mkdir -p "$root/usr/bin" "$root/usr/share/doc/super-joker" "$root/DEBIAN"
    cp dist/Godot-*.txt "$root/usr/share/doc/super-joker/"
    ln -s ../lib/super-joker/super-joker "$root/usr/bin/super-joker"
    touch "$root/usr/lib/super-joker/deb"
    sed -e "s/@VERSION@/$version/g" -e "s/@ARCH@/$deb/g" native/linux/control > "$root/DEBIAN/control"
    dpkg-deb --root-owner-group --build "$root" "$base.deb"
    dpkg-deb -f "$base.deb" Architecture Version
    mv "$root/usr/lib/super-joker/deb" "$root/usr/lib/super-joker/rpm"
    rpmbuild -bb --target "$rpm" --define "_topdir $dir/rpm" --define "sj_root $root" --define "sj_version $version" native/linux/package.spec
    cp "$dir/rpm/RPMS/$rpm/"*.rpm "$base.rpm"
    rpm -qp "$base.rpm"
    install -m755 native/linux/AppRun "$portable/AppRun"
    ln -s super-joker.png "$portable/.DirIcon"
    curl -fsSL --retry 3 "https://github.com/AppImage/type2-runtime/releases/download/20251108/runtime-$rpm" -o "$dir/runtime"
    echo "$hash  $dir/runtime" | sha256sum -c -
    mksquashfs "$portable" "$dir/image.squashfs" -noappend -root-owned -comp zstd
    cp "$dir/runtime" "$base.AppImage"
    dd if="$dir/image.squashfs" of="$base.AppImage" oflag=append conv=notrunc status=none
    file "$base.AppImage"
    chmod +x "$base.AppImage"
    if [[ "$arch" == x64 ]]; then "$base.AppImage" --appimage-extract-and-run --headless --quit-after 5; fi
done
sha256sum "$out"/SuperJoker-*-linux-*
