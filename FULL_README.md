# AutoX System Tools

**System tools and a plugin platform for the Mazda Connect (CMU) infotainment unit.**

AutoX System Tools adds an **AutoX System Tools** entry to the head unit's Applications menu. From there you can turn plugins on and off, set up Wi-Fi, check storage, and update AutoX, all from the touchscreen, in screens styled to match Mazda Connect.

> 🧪 **Status: Pre-release.** You are on the `PreRelease-Branch`, which holds the current test builds and all downloads. [`Release-Branch`](https://github.com/AutoXTools/AutoX-System-Tools/tree/Release-Branch) will be populated with the first stable release.

**Current build: v0.75** (December 22, 2026). See [what's new](#whats-new) and the [build details](#current-build).

> ⚠️ **Use at your own risk.** AutoX System Tools modifies the software on your car's infotainment unit. A power loss during install, removing the USB stick too early, or unsupported firmware can leave the CMU unbootable. You are responsible for your vehicle. This project is not affiliated with, endorsed by, or supported by Mazda Motor Corporation.

---

## What's new

Changes in recent pre-release builds, up to v0.75:

- **One details screen for every plugin (v0.75):** tapping a card opens it, with the description, file size, an Enable check box and Save. Core plugins show details only, apart from Wi-Fi, which can be disabled.
- **Tags on the plugin cards (v0.75):** pre-release, enabled or disabled, and settings, plus a trash icon on plugins that are not Core.
- **Faster descriptions (v0.75):** all plugin descriptions load in one step.
- **OTA Tools (v0.75):** fixed a brief "Nothing to show" flash when switching tabs. The Installed tab has been removed; remove plugins from the dashboard.
- **Newer core plugins (v0.75):** Console 0.20, Drive 0.18, Recovery 0.34, Wi-Fi 0.28, BT Quiet 0.18 and OTA Tools 0.25.
- **Safer over-the-air updates (v0.74):** Wi-Fi updates are now checked with **SHA-256**, a stronger check than before. Over Wi-Fi, System Tools now installs a slimmer package and downloads the current **core plugins** from the plugin `Release-Branch` (never from the pre-release plugins). A core plugin that is already at the current version is skipped, and a plugin is never rolled back to an older version. USB installs still include the core plugins.
- **OTA Tools is easier to use (v0.73):** in each tab the plugins list **updates first, then ones not installed, then installed ones**, each A to Z. The update badge flips as soon as an install, update or remove finishes. The big LOADING screen no longer shows a second time when you switch between pre-release and release, and an empty pre-release catalog goes straight to Core.
- **Tap the AutoX logo on any screen (v0.73)** to open the About screen.
- **The commander wheel starts at the top left (v0.73):** it now starts on the first item below the title bar on each screen.
- **Dates and times from the car clock (v0.71, v0.72):** log times and saved file names stay correct even when the head unit's own hardware clock has been reset.
- **Fixed two plugin cards highlighting at once (v0.70)** on wide-screen units.
- **New USB install screens (v0.68, v0.69):** the installer now has its own AutoX window that works with the **commander wheel** as well as the touchscreen. It stays on screen for the whole install, turning from a question into a progress bar. v0.69 makes the window appear on a fresh install too, including after AutoX was removed. See [Installation](#installation).
- **Clear message on old software:** if the CMU software is older than 74.00.324, the installer now says so and shows your version, instead of closing without a word.
- **No more missing symbols:** the status dot on Network Setup and a few arrows and tick marks no longer depend on font characters that some head units don't have.
- **Rearranged header icons** on the dashboard.
- **New About screen:** back up the CMU to USB or change the CMU password at any time.
- **Network Setup** starts scanning as soon as it opens.
- **Clearer progress screens** for updating, removing and loading.
- **Tidier logs:** repeated log entries are cut down.
- **Smaller and cleaner:** unused screens, styles and code have been removed.
- **AAmod is now a separate plugin**, installed from OTA Tools. If you have the old bundled version (0.10), turn it off before installing the new one.

## Current build

| | |
|---|---|
| **Version** | `v0.75` (published December 22, 2026) |
| **USB package** | `autox_system_tools.zip`: 337,208 bytes, core plugins included. SHA-256 `c4340a9d527a6783f677a8a0f1e1f740fb6bb3279836fdf79e242d29ba9e2bd2` |
| **Over-the-air package** | `autox_system_tools_ota.zip`: 171,854 bytes, no bundled plugins. Used by the head unit's own updater, not for USB. SHA-256 `953c4e98bbaeb36e990d949ab5dfd1c4edaf663e46b78011936cd890c8868b6c` |
| **MD5 of the USB package** | `b0574257094756664e23f5ff4f8456cb`, kept for the 0.72 and 0.73 updaters |
| **Files** | 45 |
| **Older builds** | [`archive/`](https://github.com/AutoXTools/AutoX-System-Tools/tree/PreRelease-Branch/archive) |

For a **USB install**, download `autox_system_tools.zip`. The other zip is for updates over Wi-Fi.

## Where to find it

AutoX sits in the normal Mazda **Applications** menu, alongside the built-in apps. Select **AutoX System Tools** to open it; the home button or the back arrow takes you out again.

![AutoX System Tools in the Mazda Applications menu](https://raw.githubusercontent.com/AutoXTools/AutoX-System-Tools/Release-Branch/images/00-applications-menu.png)

## Screenshots

| Dashboard | OTA Tools |
|---|---|
| ![AutoX System Tools front page](https://raw.githubusercontent.com/AutoXTools/AutoX-System-Tools/Release-Branch/images/01-dashboard.png) | ![OTA Tools: install and update plugins](https://raw.githubusercontent.com/AutoXTools/AutoX-System-Tools/Release-Branch/images/04-ota-tools.png) |
| **Network Setup** | **Recovery Tools** |
| ![Network Setup: join a Wi-Fi network](https://raw.githubusercontent.com/AutoXTools/AutoX-System-Tools/Release-Branch/images/06-network-wifi.png) | ![Recovery Tools: boot-loop protection and crash counter](https://raw.githubusercontent.com/AutoXTools/AutoX-System-Tools/Release-Branch/images/02-recovery-tools.png) |
| **Drive Tools** | **Console** |
| ![Drive Tools: internal storage, SD card and USB usage](https://raw.githubusercontent.com/AutoXTools/AutoX-System-Tools/Release-Branch/images/03-drive-tools.png) | ![Console: AutoX and plugin logs](https://raw.githubusercontent.com/AutoXTools/AutoX-System-Tools/Release-Branch/images/05-console.png) |

*Screenshots taken on the head unit; network names are examples. Pre-release; screens may change.*

## <img src="https://raw.githubusercontent.com/AutoXTools/AutoX-System-Tools/Release-Branch/images/icons/ota.svg" width="34" align="top" alt=""> Over-the-air: install once, then never need a USB stick again

Most head unit mods mean copying files to a USB stick, walking out to the car, and plugging it in, every time you want to change something. **AutoX System Tools only needs USB once, for the first install.** After that, everything is done from **OTA Tools** on the head unit over Wi-Fi.

| With OTA Tools you can… | |
|---|---|
| <img src="https://raw.githubusercontent.com/AutoXTools/AutoX-System-Tools/Release-Branch/images/icons/act-install.svg" width="22" align="top" alt=""> **Install plugins** | Pick a plugin, see its version and size, and install it with a tap. |
| <img src="https://raw.githubusercontent.com/AutoXTools/AutoX-System-Tools/Release-Branch/images/icons/act-update.svg" width="22" align="top" alt=""> **Update plugins** | An update arrow shows when a newer version is available. |
| <img src="https://raw.githubusercontent.com/AutoXTools/AutoX-System-Tools/Release-Branch/images/icons/act-uninstall.svg" width="22" align="top" alt=""> **Uninstall plugins** | Remove a plugin just as easily, after a confirmation. Original Mazda files are put back. |
| <img src="https://raw.githubusercontent.com/AutoXTools/AutoX-System-Tools/Release-Branch/images/icons/reboot.svg" width="22" align="top" alt=""> **Reboot once** | Install several plugins in a row, then restart once at the end. |
| ⬆️ **Update AutoX itself** | System Tools updates over the air too, and keeps your enabled plugins and settings. |
| <img src="https://raw.githubusercontent.com/AutoXTools/AutoX-System-Tools/Release-Branch/images/icons/ota-installed.svg" width="22" align="top" alt=""> **Check what's installed** | The *Installed* view shows everything on your head unit. |
| <img src="https://raw.githubusercontent.com/AutoXTools/AutoX-System-Tools/Release-Branch/images/icons/ota-usb.svg" width="22" align="top" alt=""> **Still use USB if you want** | No Wi-Fi? Install, update and reinstall plugins from the `autox/plugins` folder on a USB stick. |

Every plugin download is checked against the size and **SHA-256** checksum published in the plugin catalog before it is installed, so a broken or incomplete download is never applied.

**Core plugins stay current by themselves.** When you update over Wi-Fi, OTA Tools compares your core plugins with the plugin `Release-Branch`. A newer one is downloaded and installed, one that is already current is skipped, and an older version is never installed over a newer one. Core plugins are only ever taken from `Release-Branch`.

OTA Tools has four sources, chosen with the icons at the top of the screen:

| <img src="https://raw.githubusercontent.com/AutoXTools/AutoX-System-Tools/Release-Branch/images/icons/ota-production.svg" width="48" alt="Production"> | <img src="https://raw.githubusercontent.com/AutoXTools/AutoX-System-Tools/Release-Branch/images/icons/ota-nonproduction.svg" width="48" alt="Non-production"> | <img src="https://raw.githubusercontent.com/AutoXTools/AutoX-System-Tools/Release-Branch/images/icons/ota-usb.svg" width="48" alt="USB"> | <img src="https://raw.githubusercontent.com/AutoXTools/AutoX-System-Tools/Release-Branch/images/icons/ota-installed.svg" width="48" alt="Installed"> |
|:---:|:---:|:---:|:---:|
| **Production**<br>Released plugins | **Non-production**<br>For testing, with a warning | **USB**<br>Plugins from a stick | **Installed**<br>What's on this unit |

## <img src="https://raw.githubusercontent.com/AutoXTools/AutoX-System-Tools/Release-Branch/images/icons/wifi.svg" width="34" align="top" alt=""> Wi-Fi: home network and phone hotspot

Set up Wi-Fi on the head unit from OTA Tools: scan, pick a network and enter the password. Your phone's hotspot goes on the **Device Hotspot** tab.

- **At home**, the head unit joins your home Wi-Fi.
- **Away from home**, it can join your **phone's hotspot** instead, so you can still get updates.
- The head unit only *joins* networks. It never broadcasts a hotspot of its own.
- Saved Wi-Fi passwords are stored as an encryption key rather than as readable text.
- AutoX opens no web port to the network: its screens are for the head unit only.

**Wi-Fi Stability** is installed alongside it. The head unit keeps calling out over Bluetooth for paired phones that aren't there, and because Bluetooth and Wi-Fi share one radio, Wi-Fi stalls. Wi-Fi Stability makes those calls shorter and less frequent. A phone that comes into range may take a little longer to reconnect.

## <img src="https://raw.githubusercontent.com/AutoXTools/AutoX-System-Tools/Release-Branch/images/icons/recovery.svg" width="34" align="top" alt=""> Recovery Tools: a safety net built in

The biggest fear with any head unit mod is a **boot loop**: the screen never finishes starting, and you're stuck. AutoX System Tools includes **Recovery Tools**, which starts at the very beginning of every boot. It watches for this and fixes it automatically, with no laptop, USB stick or dealer visit needed.

### How it protects you

| Step | What happens |
|---|---|
| 1️⃣ **Every startup is checked** | Recovery checks whether the last shutdown was clean. Once the screen has loaded and stayed stable, the crash counter resets to zero. |
| 2️⃣ **Crashes 1 and 2** | Each failed startup is counted (one *strike*), and a crash snapshot is saved to USB if a stick is inserted. Nothing is changed yet, since a single bad start can be a one-off. |
| 3️⃣ **Third crash in a row** (stage 1) | Recovery **turns off pre-release plugins**. |
| 4️⃣ **Next crash** (stage 2) | Recovery turns off **your latest day of plugin installs**. |
| 5️⃣ **Next crash** (stage 3) | Recovery turns off **all other plugins**. Core plugins and SSH stay on. |
| 6️⃣ **Next crash** (stage 4) | Recovery turns off **AutoX System Tools** itself, including SSH and the core plugins, so the head unit starts like a stock Mazda unit again. |

### What you can do from the Recovery Tools screen

- **See recent crashes:** how many crashes in a row have been counted, out of 3, and whether the last start-up was clean.
- **Clear** the crash counter.
- <img src="https://raw.githubusercontent.com/AutoXTools/AutoX-System-Tools/Release-Branch/images/icons/ota-usb.svg" width="22" align="top" alt=""> **Logs To USB:** saves a diagnostic snapshot to your USB stick, ready to attach to a bug report.
- **Invoke A Crash Test:** forces a real hardware reset so you can watch Recovery do its job.
  > ⚠️ **The crash test really crashes the head unit.** The screen goes dark and the unit resets within a few seconds, just like a real crash. Recovery counts it as a strike, then resets the counter once the unit has restarted cleanly. **Only run it while parked.** Navigation, audio, the backup camera and phone calls will cut out until the unit restarts.

> 🔒 **Hands off the watchdog.** The CMU has a hardware watchdog that resets the unit if it freezes. Recovery Tools never modifies or disables it. Mazda's own safety reset stays fully in control.

## Features

### The toolbar

Four tools sit at the top of the dashboard:

| <img src="https://raw.githubusercontent.com/AutoXTools/AutoX-System-Tools/Release-Branch/images/icons/ota.svg" width="48" alt="OTA Tools"> | <img src="https://raw.githubusercontent.com/AutoXTools/AutoX-System-Tools/Release-Branch/images/icons/recovery.svg" width="48" alt="Recovery Tools"> | <img src="https://raw.githubusercontent.com/AutoXTools/AutoX-System-Tools/Release-Branch/images/icons/drive.svg" width="48" alt="Drive Tools"> | <img src="https://raw.githubusercontent.com/AutoXTools/AutoX-System-Tools/Release-Branch/images/icons/console.svg" width="48" alt="Console"> |
|:---:|:---:|:---:|:---:|
| **OTA Tools** | **Recovery Tools** | **Drive Tools** | **Console** |

The **AutoX** logo opens the [About screen](#the-about-screen).

- **On-screen dashboard:** an AutoX System Tools entry in the Applications menu opens the dashboard on the head unit. Plugins are grouped into tabs, and each one turns on or off with a tap.
- <img src="https://raw.githubusercontent.com/AutoXTools/AutoX-System-Tools/Release-Branch/images/icons/ota.svg" width="22" align="top" alt=""> **OTA Tools:** install, update, reinstall and uninstall plugins, and update AutoX itself. No USB stick needed after the first install.
- <img src="https://raw.githubusercontent.com/AutoXTools/AutoX-System-Tools/Release-Branch/images/icons/wifi.svg" width="22" align="top" alt=""> **Wi-Fi setup:** home Wi-Fi with your phone's hotspot as a backup. See [Wi-Fi](#-wi-fi-home-network-and-phone-hotspot) above.
- <img src="https://raw.githubusercontent.com/AutoXTools/AutoX-System-Tools/Release-Branch/images/icons/recovery.svg" width="22" align="top" alt=""> **Recovery Tools:** automatic boot-loop protection and crash logs. See [Recovery Tools](#-recovery-tools-a-safety-net-built-in) above.
- <img src="https://raw.githubusercontent.com/AutoXTools/AutoX-System-Tools/Release-Branch/images/icons/drive.svg" width="22" align="top" alt=""> **Drive Tools:** internal storage usage by partition, SD card and USB usage, and an <img src="https://raw.githubusercontent.com/AutoXTools/AutoX-System-Tools/Release-Branch/images/icons/emmc.svg" width="22" align="top" alt=""> eMMC read check that scans the storage chip for unreadable blocks.
- <img src="https://raw.githubusercontent.com/AutoXTools/AutoX-System-Tools/Release-Branch/images/icons/console.svg" width="22" align="top" alt=""> **Console:** the AutoX and plugin logs on screen, a **Show** menu to choose what you see, and buttons to <img src="https://raw.githubusercontent.com/AutoXTools/AutoX-System-Tools/Release-Branch/images/icons/console-top.svg" width="22" align="top" alt="top"> jump to top, <img src="https://raw.githubusercontent.com/AutoXTools/AutoX-System-Tools/Release-Branch/images/icons/console-bottom.svg" width="22" align="top" alt="bottom"> jump to bottom, <img src="https://raw.githubusercontent.com/AutoXTools/AutoX-System-Tools/Release-Branch/images/icons/console-save.svg" width="22" align="top" alt="save"> save to USB and <img src="https://raw.githubusercontent.com/AutoXTools/AutoX-System-Tools/Release-Branch/images/icons/console-clear.svg" width="22" align="top" alt="clear"> clear.
- **Safe install:** original Mazda files are saved before anything is changed, and the uninstaller restores them.
- **Optional full backup:** the installer can copy the CMU's system files to your USB stick before installing.

### The About screen

Tap the **AutoX** logo on any screen to open it.

| Button | What it does |
|---|---|
| **Back Up to USB** | Saves the CMU's system files to a USB stick as one archive, in an `autox_backup` folder. The stick needs 500 MB free. It takes several minutes. |
| **Change Password** | Sets the CMU's root and SSH password (3 to 63 characters) with an on-screen keyboard. It warns you if the password is under 8 characters. |
| **Nuke All** | Removes AutoX completely. See [Uninstalling](#uninstalling). |
| **Save Config** | Removes AutoX but keeps your settings and logs. See [Uninstalling](#uninstalling). |

## Plugins

Plugins are installed, updated and removed from **OTA Tools**. They come from the [AutoX-System-Tools-Plugins](https://github.com/AutoXTools/AutoX-System-Tools-Plugins) repository.

Optional plugins can be turned off or removed again. When a plugin changes a Mazda file, it keeps what it needs to put the original back. If a file doesn't look exactly as expected, the plugin stops instead of making a partial change.

### Core plugins

Core plugins are installed with System Tools. They can be updated from OTA Tools but not uninstalled.

| Plugin | What it does |
|---|---|
| <img src="https://raw.githubusercontent.com/AutoXTools/AutoX-System-Tools/Release-Branch/images/icons/wifi.svg" width="22" align="top" alt=""> **Enable Wi-Fi** | Joins your home Wi-Fi or your phone's hotspot. Can be turned off and on. Wi-Fi is needed for over-the-air updates. |
| **Wi-Fi Stability** | Reduces Wi-Fi stalls caused by Bluetooth searching for phones that aren't there. |
| <img src="https://raw.githubusercontent.com/AutoXTools/AutoX-System-Tools/Release-Branch/images/icons/ota.svg" width="22" align="top" alt=""> **OTA Tools** | Installs, updates, reinstalls and uninstalls plugins from the internet or a USB stick. |
| <img src="https://raw.githubusercontent.com/AutoXTools/AutoX-System-Tools/Release-Branch/images/icons/recovery.svg" width="22" align="top" alt=""> **Recovery Tools** | Boot-loop protection, crash counter and diagnostic logs. |
| <img src="https://raw.githubusercontent.com/AutoXTools/AutoX-System-Tools/Release-Branch/images/icons/drive.svg" width="22" align="top" alt=""> **Drive Tools** | Storage use for the internal partitions, RAM disk, SD card and USB drives, plus an on-demand eMMC read check. It never changes your storage. |
| <img src="https://raw.githubusercontent.com/AutoXTools/AutoX-System-Tools/Release-Branch/images/icons/console.svg" width="22" align="top" alt=""> **Console** | Shows the AutoX and plugin logs on screen. |

### Access plugins

| Plugin | What it does |
|---|---|
| **Enable SSH** | Starts an SSH server on port 36000 for remote diagnostics. ⚠️ SSH gives full root access to the head unit. Turn it off when you are not using it. |
| **Touchscreen Access** | Keeps the touchscreen working while the car is moving. ⚠️ Intended for passenger use. Don't operate the screen while driving. |
| **AAmod (Android Auto)** | Adds Android Auto navigation on the head-up display and touch while moving. An [authored plugin](#authored-plugins) by [Vitaliy Kurokhtin](https://github.com/VitaliyKurokhtin/oem-aa-mod). ⚠️ Don't operate the screen while driving. |

**…and more to come!**

### Trim plugins

Turn off services you don't use, for a quicker, cleaner startup.

| Plugin | What it does |
|---|---|
| **Remove Disclaimer** | Skips the disclaimer screen that appears every time the head unit starts. |
| **Reduce Logging** | Lowers the head unit's system logging so it writes far fewer messages, while keeping errors. |
| **Disable Pandora** | Stops the Pandora service and removes Pandora from the menus. |
| **Disable SiriusXM** | Stops the SiriusXM services and removes SiriusXM from the menus. Only use this if you don't subscribe. |
| **Disable DVD, CD & TV** | Choose which of CD, DVD and TV to turn off and remove from the menus. For cars without a CD/DVD player or TV tuner. |
| **Remove Aha** | Stops the discontinued Aha radio service and removes it from the menus. |
| **Remove Stitcher** | Stops the discontinued Stitcher service and removes Stitcher from the menus. |
| **Disable HD Traffic App** | Turns off the HD Radio Traffic Map app. |
| **Disable Unused Fonts** | Choose which fonts to stop loading. |
| **Hide Camera Warning** | Hides the warning text on the reverse camera screen. ⚠️ Always check your surroundings yourself when reversing. |
| **Disable Apple CarPlay** | Turns off the Apple CarPlay app. Only use this if you don't use CarPlay. |
| **Zoom Zoom** | Faster start-up, about 3 to 5 seconds. Shows the home screen first, shortens the intro video and uses a plain logo while starting. The original files are restored when you turn it off. |

**…and more to come!**

### Authored plugins

Authored plugins are built on another developer's work. The credit for that work belongs to the author, and each one links to their page.

| Plugin | Author | Their page | License |
|---|---|---|---|
| **AAmod (Android Auto)** | Vitaliy Kurokhtin | [oem-aa-mod](https://github.com/VitaliyKurokhtin/oem-aa-mod) | [GNU AGPL-3.0](https://github.com/VitaliyKurokhtin/oem-aa-mod/blob/main/LICENSE) |

Authored plugins are compiled with the **AutoX Plugin Compiler** so that they meet our strict standards. Every tweak, hook or hack must go through the Plugin Compiler to work on the AutoX platform.

## Requirements

- Mazda Connect firmware **74.00.324+ is required** to run AutoX System Tools. The installer checks this and stops on older firmware.
- A USB stick (FAT32). If you choose the optional full backup, the stick needs about **4 GB** of free space.
- At least 10% free internal storage on the CMU. The installer checks this.

| Firmware | Status |
|---|---|
| 74.00.324 (NA) | Tested |
| Other 74.00.324+ versions / regions | Untested |

## Installation

The first install must be done from a USB stick.

1. Download `autox_system_tools.zip` from this branch. This is the USB package and includes the core plugins. Don't use `autox_system_tools_ota.zip`, which is only for updates over Wi-Fi.
2. Unzip it onto the root of a FAT32 USB stick. The stick should contain an `autox/` folder.
3. With the car parked and in accessory (ACC) mode (the engine does not need to be running), insert the USB stick into the car's USB slot.
4. The **AutoX installer window** opens over the head unit's screen. Answer each question with the **commander wheel** (turn to move, push to choose, **BACK** to cancel) or by tapping a button. The chosen button is red.

   | Screen | Choose |
   |---|---|
   | **Install:** install AutoX System Tools on this Mazda CMU? | **Install** |
   | **NAND Drive Backup** | **Backup** (adds about 5–8 minutes) or **Skip** |
   | **CMU Password Setup:** set password to `jci`? | **Set jci** (recommended; needed for SSH and recovery access) |

5. Watch the progress. The question window turns into a progress screen, so the screen never goes blank. It shows each step, then a **percent bar** once files are being copied.
6. When it says AutoX System Tools is installed and **"Restarting Mazda Connect in 5 seconds…"**, the head unit restarts by itself. The window stays up until then.
7. After the restart, remove the USB stick. Open **Applications → AutoX System Tools**.

**Do not turn off the car or remove the USB stick until the head unit has restarted.**

### What you will see

| 1. Install | 2. NAND Drive Backup |
|---|---|
| ![Install screen: Install or Cancel](https://raw.githubusercontent.com/AutoXTools/AutoX-System-Tools/Release-Branch/images/install-1-install.png) | ![NAND Drive Backup screen: Backup or Skip](https://raw.githubusercontent.com/AutoXTools/AutoX-System-Tools/Release-Branch/images/install-2-backup.png) |
| **3. CMU Password Setup** | **4. Installing** |
| ![CMU Password Setup screen: Set jci or No Change](https://raw.githubusercontent.com/AutoXTools/AutoX-System-Tools/Release-Branch/images/install-3-password.png) | ![Installing screen with a percent bar](https://raw.githubusercontent.com/AutoXTools/AutoX-System-Tools/Release-Branch/images/install-4-progress.png) |
| **5. Installed** | **If the software is too old** |
| ![Installed screen at 100 percent, restarting in 5 seconds](https://raw.githubusercontent.com/AutoXTools/AutoX-System-Tools/Release-Branch/images/install-5-done.png) | ![Software Version Too Low screen](https://raw.githubusercontent.com/AutoXTools/AutoX-System-Tools/Release-Branch/images/install-6-too-old.png) |

*Drawn with the installer's own dialog code, shown over the Applications screen. The progress screen's percentage and step text change as the install runs.*

### About the install screens

- **Close box:** a small **X** at the top right (touchscreen only) closes the installer. It shows only on the questions and the first two checks, before anything is changed. Once the backup or file copy starts it goes away, and the install runs to the end.
- **Problems:** if something goes wrong, the reason stays on screen with an **OK** button, then the window closes.
- **Software too old:** on software older than 74.00.324 you get a **Software Version Too Low** screen showing your version. Update the CMU software first. A short log, `autox_precheck.log`, is also saved on the USB stick.
- **One installer at a time:** if the stick is inserted twice, the second launch is ignored.
- **If the AutoX window can't open,** the installer falls back to the standard Mazda touchscreen dialogs and still works.

> ℹ️ The percent bar shows steps completed, not time remaining, so it may pause between steps.

> 🔋 **Battery:** if you install in ACC mode with the engine off, make sure the car's battery is healthy, especially if you choose the full backup, which keeps the head unit running for 10 minutes or more.

## Updating

- **Over Wi-Fi (recommended):** open **OTA Tools** in AutoX System Tools while the head unit is connected to Wi-Fi. The update is checked with SHA-256 before it is installed, and your core plugins are brought up to date from the plugin `Release-Branch`.
- **From USB:** insert a USB stick with a newer version. The installer detects the existing install and shows **Already Installed** with a **Reinstall** button. Then choose a mode:
  - **Interactive** asks the backup and password questions again.
  - **Reinstall Silent** installs automatically and restarts when done. The AutoX window shows a notice that it is reinstalling.

Your enabled plugins and settings are kept when you update.

## Uninstalling

Press the **AutoX** logo to open the About screen, then choose:

- **Nuke All:** removes every AutoX file, setting and log.
- **Save Config:** removes AutoX but keeps your settings and logs.

Either way the original Mazda files are restored and the head unit restarts.

## Branches

| Branch | Purpose |
|---|---|
| `Release-Branch` | Stable releases. No stable release yet. |
| `PreRelease-Branch` | Test builds staged for verification before release. **Current downloads are here.** May be unstable. |

## Reporting problems

Open an [issue](https://github.com/AutoXTools/AutoX-System-Tools/issues) and include:

- Your CMU firmware version and region
- Your AutoX System Tools version
- What you did, what you expected, and what happened instead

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
