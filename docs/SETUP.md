# Set up Pixel Buds Manager

1. [Build the app](../README.md#build-from-source) or unzip a release package for your Mac’s chip.
2. Open **Pixel Buds Manager.app** and look for the earbuds icon in the menu bar. If macOS blocks a downloaded copy, follow [Apple’s Gatekeeper instructions](https://support.apple.com/guide/mac-help/open-a-mac-app-from-an-unknown-developer-mh40616/mac). The packaging script uses ad-hoc signing.
3. Pair and connect your earbuds in **System Settings → Bluetooth**. Grant Bluetooth access if macOS prompts you.
4. Click the earbuds icon and choose **Connect** in **Overview** if needed. Open **Sound** and click **Apply Equalizer** to save EQ changes to the earbuds.

Control-click the earbuds icon for the quick connection and noise controls. The app prefers the Pixel Buds pair that macOS already shows as connected. If you choose **Disconnect** in the app, use **Connect** to resume on the same Bluetooth connection.

| What you see | What to check |
| --- | --- |
| The earbuds icon is missing | Switch to an app with fewer menus if the right side of the menu bar is crowded. |
| No paired Pixel Buds found | Pair the earbuds in macOS. Check **System Settings → Privacy & Security → Bluetooth** for the app’s permission. |
| Maestro service or connection error | Wake the earbuds, verify that macOS shows them as connected, and click **Connect** again. |
| A battery reading is unavailable | Keep one earbud connected outside the case and place the other in the open case. The case reading appears when the earbuds report it. A previous reading is labeled with the time it was last seen after disconnecting. |
| A sound control is unavailable | The app enables controls after it reads that setting from the earbuds. See [compatibility](COMPATIBILITY.md). |
| A change fails to save | Check the message at the bottom of the **Overview** or **Sound** tab. For more details, choose **View Connection Log** in **Settings**. |
