#!/bin/bash
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."

temporary="$(mktemp -d)"
trap 'rm -rf "$temporary"' EXIT

sources=()
while IFS= read -r source; do
    sources+=("$source")
done < <(find Sources -name '*.swift' ! -name Main.swift)

xcrun swiftc -swift-version 6 "${sources[@]}" scripts/render_screenshots.swift \
    -framework IOBluetooth -o "$temporary/render-screenshots"
"$temporary/render-screenshots" docs/screenshots
