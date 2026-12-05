# Contributing

Use [GitHub Issues](https://github.com/heyaaakash/pixel-buds-manager/issues/new/choose) for bugs and feature requests. For a hardware bug, include your Mac chip, macOS version, earbud model and firmware, and the steps that failed. Remove serial numbers, Bluetooth addresses, and personal device names before attaching diagnostics.

## Run the checks

Use Swift 6 and a macOS SDK. The XCTest suite also needs full Xcode selected as the active developer directory.

```sh
swift test
swift run PixelBudsManager --test
```

The bundled protocol checks also run with Swift and the macOS command-line tools. For Bluetooth changes, note which models and firmware you tested. For UI changes, try both macOS appearances and check the app with earbuds connected and disconnected.

## Update screenshots

Run `./scripts/render_screenshots.sh` from a macOS desktop session. It renders the menu and diagnostics views in `docs/screenshots/` before connecting to earbuds. Check the resulting PNGs before committing them.

For package and signing steps, see [releasing](docs/RELEASING.md).
