<p align="center"><img src="readme-assets/banner.svg" alt="AutoX System Tools for Mazda Connect" width="100%"></p>

> [!IMPORTANT]
> **Requires Mazda Connect software 74.00.324 or newer.** Older software is not supported. The installer checks and stops if yours is older.

> [!WARNING]
> **Use at your own risk.** This changes the software on your car's infotainment unit. Park the car, and don't turn it off or pull out the USB stick while it installs. Not affiliated with or supported by Mazda.

> [!NOTE]
> **Pre-release.** Downloads are on the [`PreRelease-Branch`](https://github.com/AutoXTools/AutoX-System-Tools/tree/PreRelease-Branch). Current build: **v0.75**.

<h3 align="center">👇 Tap a step to open it 👇</h3>


<details>
<summary><h3>🔵 Before you start &nbsp;·&nbsp; what you need</h3></summary>

&nbsp;

- A Mazda Connect with software **74.00.324 or newer**. If yours is older, the installer tells you.
- An empty **USB stick** (FAT32).
- A computer, only to download the file and copy it to the stick. After that you won't need it again.

> [!TIP]
> **No keyboard to plug in, no cables, no commands.** In the car, everything uses the touchscreen, the commander wheel and the screen's own on-screen keys.

</details>

<details>
<summary><h3>🟢 Step 1 &nbsp;·&nbsp; Put it on a USB stick</h3></summary>

&nbsp;

1. Download **`autox_system_tools.zip`** from the [`PreRelease-Branch`](https://github.com/AutoXTools/AutoX-System-Tools/tree/PreRelease-Branch). *(Not the file ending in `_ota`.)*
2. Unzip it onto the USB stick (on Windows: right-click, **Extract All**, and pick the stick). You should see a folder called `autox` on the stick.
3. Safely eject the stick.

</details>

<details>
<summary><h3>🟢 Step 2 &nbsp;·&nbsp; Install it in the car</h3></summary>

&nbsp;

Park the car and turn it to **accessory** (the engine doesn't need to run). Plug the stick into the car's USB port. The AutoX window opens by itself.

> [!TIP]
> Turn the **commander wheel** to move, **push** to choose. Or just tap. The chosen button turns red.

| | |
|---|---|
| ![Install](https://raw.githubusercontent.com/AutoXTools/AutoX-System-Tools/Release-Branch/images/install-1-install.png) | **Choose Install.** |
| ![Backup](https://raw.githubusercontent.com/AutoXTools/AutoX-System-Tools/Release-Branch/images/install-2-backup.png) | **Backup** saves a copy of your system first (adds 5 to 8 minutes, needs 4 GB free on the stick). **Skip** goes straight on. |
| ![Password](https://raw.githubusercontent.com/AutoXTools/AutoX-System-Tools/Release-Branch/images/install-3-password.png) | **Choose Set jci.** |
| ![Installing](https://raw.githubusercontent.com/AutoXTools/AutoX-System-Tools/Release-Branch/images/install-4-progress.png) | **Wait.** A bar shows progress. It may pause between steps. That's normal. |
| ![Installed](https://raw.githubusercontent.com/AutoXTools/AutoX-System-Tools/Release-Branch/images/install-5-done.png) | **Done.** The unit restarts by itself. Then take the USB stick out. |

> [!CAUTION]
> **Don't turn off the car or pull out the USB stick until the unit has restarted.**

</details>

<details>
<summary><h3>🟢 Step 3 &nbsp;·&nbsp; Access</h3></summary>

&nbsp;

Press **Applications** and choose **AutoX System Tools**.

![Applications menu](https://raw.githubusercontent.com/AutoXTools/AutoX-System-Tools/Release-Branch/images/00-applications-menu.png)

![Dashboard](https://raw.githubusercontent.com/AutoXTools/AutoX-System-Tools/Release-Branch/images/01-dashboard.png)

Tap the **AutoX logo** on any screen to open the About screen.

</details>

<details>
<summary><h3>🟢 Step 4 &nbsp;·&nbsp; Connect to Wi-Fi</h3></summary>

&nbsp;

Updates and new plugins come over Wi-Fi, so you only need the USB stick once.

1. Open **OTA Tools**.
2. Open the network setup, and tap your **home Wi-Fi** in the list. Enter its password with the on-screen keys.
3. Away from home? Use the **Device Hotspot** tab to join your **phone's hotspot** instead.

![Network Setup](https://raw.githubusercontent.com/AutoXTools/AutoX-System-Tools/Release-Branch/images/06-network-wifi.png)

</details>

<details>
<summary><h3>🟢 Step 5 &nbsp;·&nbsp; Add features</h3></summary>

&nbsp;

1. Open **OTA Tools**.
2. Tap a plugin to see what it does.
3. Tap **Install**. Add as many as you like.
4. Restart once when you're done.

![OTA Tools](https://raw.githubusercontent.com/AutoXTools/AutoX-System-Tools/Release-Branch/images/04-ota-tools.png)

Not sure where to start? The ones marked **Core** are the basics. **Access** and **Trim** add and remove things. Each one has a short description.

</details>

<details>
<summary><h3>🟢 Updates &nbsp;·&nbsp; keep it current</h3></summary>

&nbsp;

Open **OTA Tools**. Anything with an **update arrow** has a newer version. Tap it. AutoX itself updates the same way, and your plugins and settings are kept.

</details>

<details>
<summary><h3>🔴 Uninstall &nbsp;·&nbsp; put your Mazda back as it was</h3></summary>

&nbsp;

Tap the **AutoX logo** to open **About**, then choose **Save Config** (keeps your settings) or **Nuke All** (removes everything). The original Mazda files are put back and the unit restarts.

</details>

<details>
<summary><h3>🔵 What's new &nbsp;·&nbsp; changes in each update</h3></summary>

&nbsp;

**v0.75** (December 22, 2026)
- Tapping a plugin now opens one standard details screen, with its description, size, and Enable and Save controls.
- Plugin cards show small tags (pre-release, enabled or disabled, settings), and a trash icon removes the ones that are not Core.
- Plugin descriptions appear without the short delay.
- OTA Tools no longer flashes "Nothing to show" when you switch tabs quickly. The Installed tab is gone: remove plugins from the dashboard.
- Newer Core plugins: Console 0.20, Drive 0.18, Recovery 0.34, Wi-Fi 0.28, BT Quiet 0.18 and OTA Tools 0.25.

**v0.74** (December 19, 2026)
- Wi-Fi updates are now checked more strictly before they install, so a damaged download is never applied.
- Updating over Wi-Fi is quicker. The basic plugins (Core) are fetched and brought up to date for you, and ones that are already current are skipped.
- A plugin is never replaced by an older version.

**v0.73**
- Tap the **AutoX logo** on any screen to open the About screen.
- OTA Tools lists plugins in a clearer order: **updates first, then not installed, then installed**, each A to Z.
- The update badge changes as soon as an install, update or remove finishes.
- The big LOADING screen no longer shows twice when you switch between pre-release and release.
- The commander wheel starts at the top left of each screen.
- Newer Drive Tools (0.16) and Recovery Tools (0.32).

**v0.72**
- Saved file names are correct even if the unit's clock has been reset.
- Newer BT Quiet (Wi-Fi Stability) 0.16, OTA Tools 0.23 and Recovery Tools 0.31.

**v0.71**
- Dates and times now come from the car's clock, in logs and in saved file names.

**v0.70**
- Fixed two plugin cards lighting up at the same time.

**v0.69**
- The install window now appears on a fresh install too, including after AutoX was removed.

**v0.68**
- New install window that works with the **commander wheel** and the touchscreen. It stays on screen the whole time, with a progress bar.
- A clear message if the car's software is too old, showing your version.
- Status dots, arrows and ticks are drawn as pictures, so none go missing on some units.

**v0.67**
- New **About** screen: back up the CMU to USB or change its password at any time.
- Network Setup starts scanning as soon as it opens.
- Clearer progress screens, tidier logs, and rearranged header icons.
- **AAmod** is now its own plugin in OTA Tools. If you had the old built-in one (0.10), turn it off before installing the new one.

</details>

<details>
<summary><h3>🟠 Something went wrong? &nbsp;·&nbsp; you can't get stuck</h3></summary>

&nbsp;

**You can't get stuck.** If the unit ever fails to start properly, **Recovery Tools** switches things off one step at a time on its own, until the unit starts again. You don't have to do anything.

</details>

<a id="authored-plugins"></a>

<details>
<summary><h3>🟠 Authored plugins &nbsp;·&nbsp; credit to the people who built them</h3></summary>

&nbsp;

Some plugins are built on another developer's work. The credit belongs to the author, and each one links to their page.

| Plugin | Author | Their page | License |
|---|---|---|---|
| **AAmod (Android Auto)** | Vitaliy Kurokhtin | [oem-aa-mod](https://github.com/VitaliyKurokhtin/oem-aa-mod) | [GNU AGPL-3.0](https://github.com/VitaliyKurokhtin/oem-aa-mod/blob/main/LICENSE) |

Authored plugins are compiled with the **AutoX Plugin Compiler** so that they meet our strict standards. Every tweak, hook or hack must go through the Plugin Compiler to work on the AutoX platform.

The author's work stays under their own license. If you want to know more about a plugin, or say thanks, their page is the place to go.

</details>

---

📖 **Want every detail?** The complete guide (all plugins, Recovery stages, Wi-Fi notes) is in [FULL_README.md](FULL_README.md).

## License

**Copyright © 2026 AutoX. All rights reserved.**

AutoX System Tools is proprietary software. It is **not** open source. The third-party work in [authored plugins](#authored-plugins) stays under its author's own license, and the terms below don't limit the rights that license gives you.

✅ **You are free to use it:** download the official release from this repository and install it on your vehicle.

🚫 **You may not modify it.** In whole or in part, you may **not**:

- copy, modify, adapt or translate the code or files
- reuse any part of it in another project
- redistribute, re-host, mirror, sell or bundle it
- remove or change any copyright or attribution notices

Being able to view the files on GitHub does not grant any license to use them beyond what is stated above. The software is provided "as is", without warranty of any kind. AutoX is not liable for any damage to your vehicle or data.

Mazda and Mazda Connect are trademarks of Mazda Motor Corporation. They are used here only to describe compatibility.
