#!/bin/bash
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."

version="$(cat VERSION)"
output="build/release/v$version"
mkdir -p "$output"

archives=()
for arch in arm64 x86_64; do
    ./scripts/build_app.sh "$arch"
    app="build/$arch/Pixel Buds Manager.app"
    binary="$app/Contents/MacOS/PixelBudsManager"
    if [[ "$(lipo -archs "$binary")" != "$arch" ]]; then
        echo "Unexpected architecture in $binary" >&2
        exit 1
    fi

    archive="PixelBudsManager-$version-macos-$arch.zip"
    rm -f "$output/$archive"
    ditto -c -k --keepParent "$app" "$output/$archive"
    archives+=("$archive")
done

(
    cd "$output"
    shasum -a 256 "${archives[@]}" > SHA256SUMS.txt
    shasum -a 256 -c SHA256SUMS.txt
)
echo "$output"
