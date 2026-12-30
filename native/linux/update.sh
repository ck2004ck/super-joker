#!/bin/bash
set -euo pipefail
pid=$1
app=$2
dir=$3
digest=$4
version=$5
[[ "$dir" =~ /\.superjoker-[0-9a-f]{24}$ && -d "$dir" && ! -L "$dir" ]]
[[ "$app" == /* && -f "$app" && ! -L "$app" && "$pid" =~ ^[0-9]+$ ]]
[[ "$(dirname "$dir")" == "$(dirname "$app")" && "$(realpath "$0")" == "$dir/update.sh" ]]
cd "$dir"
[[ "$(sha256sum new.bin | cut -d' ' -f1)" == "$digest" ]]
if [[ -n "${APPIMAGE:-}" ]]; then
    [[ "$APPIMAGE" == "$app" ]]
    mv new.bin incoming
else
    [[ "$(readlink "/proc/$pid/exe")" == "$app" ]]
    tar -xzf new.bin --no-same-owner --no-same-permissions SuperJoker/super-joker
    mv SuperJoker/super-joker incoming
    rmdir SuperJoker
    unlink new.bin
fi
chmod 755 incoming
ln "$app" old.bin
printf '%s' "$version" > ready
for _ in {1..300}; do
    if ! kill -0 "$pid" 2>/dev/null; then break; fi
    sleep 0.1
done
if kill -0 "$pid" 2>/dev/null; then exit 2; fi
[[ "$app" -ef old.bin ]]
mv -T incoming "$app"
unset APPIMAGE APPDIR
if ! "$app" --headless --quit-after 3; then mv -T old.bin "$app"; fi
cd "$(dirname "$app")"
exec "$app"
