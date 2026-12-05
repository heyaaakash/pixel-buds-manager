# Compatibility

## Macs

| Item | Status for v1.0.0 |
| --- | --- |
| macOS | Deployment target is macOS 13 Ventura. Local verification used a newer macOS version. |
| Apple Silicon | Built locally. The bundled protocol self-tests ran on Apple Silicon. |
| Intel | Cross-compiled on Apple Silicon. The bundled protocol self-tests passed under Rosetta on Apple Silicon. Physical Intel use is unverified. |
| Distribution | The archives are ad-hoc signed. Apple notarization is unavailable for this release. |

## Earbuds

| Model | What the client attempts |
| --- | --- |
| Pixel Buds Pro 2 | The Pro-family Maestro service, battery readings, noise control including Adaptive, EQ, and device settings. Available settings depend on firmware. |
| Pixel Buds Pro | The Pro-family Maestro service. Available noise modes and settings depend on firmware. |
| Pixel Buds A-Series | Discovery over its own Maestro service UUID. ANC is unavailable on the A-Series. Other app controls need validation on hardware. |

On Pixel Buds Pro 2, a local session displayed individual earbud battery values, changed noise mode, and wrote and restored the EQ. With one bud in the open case and one connected to the Mac, the case reported a battery value. Other models still need hardware validation. Sound controls become available when the device returns the corresponding settings. The earbuds can still reject individual changes. Firmware and serial numbers appear when returned by the device. The app can display firmware versions and has no firmware update feature.

Include the model, firmware version, macOS version, and the specific control when [reporting a result](https://github.com/heyaaakash/pixel-buds-manager/issues/new/choose).
