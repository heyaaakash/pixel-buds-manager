# Release a build

1. Set `VERSION` and add a changelog entry. Update the README download links and add release notes under `docs/releases/`.
2. Run the checks in [CONTRIBUTING.md](../CONTRIBUTING.md) and inspect the screenshots.
3. Run `./scripts/package_release.sh` on macOS with Swift 6 and the macOS SDK. It builds and ad-hoc signs both architectures and writes two ZIPs and `SHA256SUMS.txt` under `build/release/v<version>/`.
4. Unzip each package and verify the signature with `codesign --verify --strict "/path/to/Pixel Buds Manager.app"`. Run the bundled executable with `--test` on the architectures you can test and open the app for a UI check. Verify battery updates and setting writes with paired Pixel Buds before claiming hardware support.
5. Commit the source and docs, then tag and publish from that commit. Replace the example tag with the version you are releasing.

```sh
git tag -a v1.0.0 -m "Pixel Buds Manager v1.0.0"
git push origin v1.0.0
gh release create v1.0.0 build/release/v1.0.0/* \
  --verify-tag --title "Pixel Buds Manager v1.0.0" \
  --notes-file docs/releases/v1.0.0.md
```

The current packaging script uses an ad-hoc signature. A Developer ID signature and Apple notarization require a separate signing and submission step.
