<p align="center"><img src="assets/AppIcon.png" alt="" width="104"></p>
<h1 align="center">Pixel Buds Manager for macOS</h1>
<p align="center">Check your Pixel Buds battery, switch noise modes, and tune the EQ from the menu bar.</p>
<p align="center">
  <a href="#download"><strong>Download</strong></a> ·
  <a href="docs/SETUP.md">Setup</a> ·
  <a href="docs/COMPATIBILITY.md">Compatibility</a>
</p>

<p align="center">
  <a href="docs/screenshots/menu-dark.png"><img src="docs/screenshots/menu-dark.png" alt="Dark Pixel Buds Manager Sound tab with sound settings and equalizer" width="320"></a>
  <a href="docs/screenshots/menu-light.png"><img src="docs/screenshots/menu-light.png" alt="Light Pixel Buds Manager menu before connecting earbuds" width="320"></a>
</p>

The menu has **Overview**, **Sound**, and **Settings** tabs. Pair your buds in **System Settings → Bluetooth**. The app detects them when macOS connects. Click the earbuds icon in the menu bar. Choose **Connect** in **Overview** if the app has yet to connect. Sound controls become available as the app reads the settings your earbuds report.

## What you can do

- Check battery and charging status for both buds and the case. Show the average battery of earbuds outside the case in the menu bar. When placement is unavailable, the app uses the reported earbud readings.
- Switch noise modes and adjust Conversation Detection, In-Ear Detection, Volume EQ, and Multipoint on supported earbuds.
- Tune the five-band equalizer, then click **Apply Equalizer** to save the changes on the earbuds.
- Open **Settings** to check firmware versions and serial numbers or view the connection log.

<details>
<summary>Settings and diagnostics screenshot</summary>
<p><a href="docs/screenshots/diagnostics-dark.png"><img src="docs/screenshots/diagnostics-dark.png" alt="Menu bar settings and diagnostics before connecting earbuds" width="340"></a></p>
</details>

## Download

Download [Pixel Buds Manager v1.0.0](https://github.com/heyaaakash/pixel-buds-manager/releases/tag/v1.0.0).

| Apple Silicon | Intel | Verification |
| --- | --- | --- |
| [arm64 ZIP](https://github.com/heyaaakash/pixel-buds-manager/releases/download/v1.0.0/PixelBudsManager-1.0.0-macos-arm64.zip) | [x86_64 ZIP](https://github.com/heyaaakash/pixel-buds-manager/releases/download/v1.0.0/PixelBudsManager-1.0.0-macos-x86_64.zip) | [SHA-256 checksums](https://github.com/heyaaakash/pixel-buds-manager/releases/download/v1.0.0/SHA256SUMS.txt) |

Unzip the archive, move **Pixel Buds Manager.app** to Applications, and open it. The downloads use ad-hoc signatures and are not notarized. If Gatekeeper blocks the app, follow [Apple’s instructions for opening an app from an unidentified developer](https://support.apple.com/guide/mac-help/open-a-mac-app-from-an-unknown-developer-mh40616/mac).

## Build from source

Install a Swift 6 toolchain with the macOS SDK. From the source folder, run:

```sh
./scripts/build_app.sh
open "build/Pixel Buds Manager.app"
```

The app targets macOS 13 Ventura or later. See the [setup guide](docs/SETUP.md) for Bluetooth permissions and the [compatibility notes](docs/COMPATIBILITY.md) for model and firmware limits. The [contributor guide](CONTRIBUTING.md) covers tests and screenshots.

## Privacy and license

The app communicates directly with paired earbuds over Bluetooth. Hardware readings and recent protocol logs stay in memory while it runs. Review logs before sharing. See the [privacy notes](docs/PRIVACY.md), [Maestro protocol notes](docs/PROTOCOL.md), and [MIT license](LICENSE).

Pixel Buds Manager is an independent project. Google owns the Pixel Buds name. The original app took inspiration from [Galaxy Buds Client](https://github.com/timschneeb/GalaxyBudsClient). The README and release layout took cues from [PlayMenu](https://github.com/heyaaakash/playmenu).
