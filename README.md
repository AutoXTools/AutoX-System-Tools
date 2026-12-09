# AutoX System Tools

**System tools and a plugin platform for the Mazda Connect (CMU) infotainment unit.**

AutoX System Tools adds an **AutoX System Tools** entry to the head unit's Applications menu. From there you can turn plugins on and off, set up Wi-Fi, check storage, and update AutoX, all from the touchscreen, in screens styled to match Mazda Connect.

> 🧪 **Status: Pre-release.** AutoX System Tools is currently in pre-release testing. All downloads are on the [`PreRelease-Branch`](https://github.com/AutoXTools/AutoX-System-Tools/tree/PreRelease-Branch). `Release-Branch` will be populated with the first stable release.

> ⚠️ **Use at your own risk.** AutoX System Tools modifies the software on your car's infotainment unit. A power loss during install, removing the USB stick too early, or unsupported firmware can leave the CMU unbootable. You are responsible for your vehicle. This project is not affiliated with, endorsed by, or supported by Mazda Motor Corporation.

---

## Where to find it

AutoX sits in the normal Mazda **Applications** menu, alongside the built-in apps. Select **AutoX System Tools** to open it; the home button or the back arrow takes you out again.

![AutoX System Tools in the Mazda Applications menu](images/00-applications-menu.png)

## Screenshots

| Dashboard | OTA Tools |
|---|---|
| ![AutoX System Tools front page](images/01-dashboard.png) | ![OTA Tools: install and update plugins](images/04-ota-tools.png) |
| **Network Setup** | **Recovery Tools** |
| ![Network Setup: join a Wi-Fi network](images/06-network-wifi.png) | ![Recovery Tools: boot-loop protection and crash counter](images/02-recovery-tools.png) |
| **Drive Tools** | **Console** |
| ![Drive Tools: internal storage, SD card and USB usage](images/03-drive-tools.png) | ![Console: AutoX and plugin logs](images/05-console.png) |

*Screenshots taken on the head unit; network names are examples. Pre-release; screens may change.*

## <img src="images/icons/ota.svg" width="34" align="top" alt=""> Over-the-air: install once, then never need a USB stick again

Most head unit mods mean copying files to a USB stick, walking out to the car, and plugging it in, every time you want to change something. **AutoX System Tools only needs USB once, for the first install.** After that, everything is done from **OTA Tools** on the head unit over Wi-Fi.

| With OTA Tools you can… | |
|---|---|
| <img src="images/icons/act-install.svg" width="22" align="top" alt=""> **Install plugins** | Pick a plugin, see its version and size, and install it with a tap. |
| <img src="images/icons/act-update.svg" width="22" align="top" alt=""> **Update plugins** | An update arrow shows when a newer version is available. |
| <img src="images/icons/act-uninstall.svg" width="22" align="top" alt=""> **Uninstall plugins** | Remove a plugin just as easily, after a confirmation. Original Mazda files are put back. |
| <img src="images/icons/reboot.svg" width="22" align="top" alt=""> **Reboot once** | Install several plugins in a row, then restart once at the end. |
| ⬆️ **Update AutoX itself** | System Tools updates over the air too, and keeps your enabled plugins and settings. |
| <img src="images/icons/ota-installed.svg" width="22" align="top" alt=""> **Check what's installed** | The *Installed* view shows everything on your head unit. |
| <img src="images/icons/ota-usb.svg" width="22" align="top" alt=""> **Still use USB if you want** | No Wi-Fi? Install, update and reinstall plugins from the `autox/plugins` folder on a USB stick. |

Every plugin download is checked against the size and MD5 checksum published in the plugin catalog before it is installed, so a broken or incomplete download is never applied.

OTA Tools has four sources, chosen with the icons at the top of the screen:

| <img src="images/icons/ota-production.svg" width="48" alt="Production"> | <img src="images/icons/ota-nonproduction.svg" width="48" alt="Non-production"> | <img src="images/icons/ota-usb.svg" width="48" alt="USB"> | <img src="images/icons/ota-installed.svg" width="48" alt="Installed"> |
|:---:|:---:|:---:|:---:|
| **Production**<br>Released plugins | **Non-production**<br>For testing, with a warning | **USB**<br>Plugins from a stick | **Installed**<br>What's on this unit |

## <img src="images/icons/wifi.svg" width="34" align="top" alt=""> Wi-Fi: home network and phone hotspot

Set up Wi-Fi on the head unit from OTA Tools: scan, pick a network and enter the password. Your phone's hotspot goes on the **Device Hotspot** tab.

- **At home**, the head unit joins your home Wi-Fi.
- **Away from home**, it can join your **phone's hotspot** instead, so you can still get updates.
- The head unit only *joins* networks. It never broadcasts a hotspot of its own.
- Saved Wi-Fi passwords are stored as an encryption key rather than as readable text.
- AutoX opens no web port to the network: its screens are for the head unit only.

**Wi-Fi Stability** is installed alongside it. The head unit keeps calling out over Bluetooth for paired phones that aren't there, and because Bluetooth and Wi-Fi share one radio, Wi-Fi stalls. Wi-Fi Stability makes those calls shorter and less frequent. A phone that comes into range may take a little longer to reconnect.

## <img src="images/icons/recovery.svg" width="34" align="top" alt=""> Recovery Tools: a safety net built in

The biggest fear with any head unit mod is a **boot loop**: the screen never finishes starting, and you're stuck. AutoX System Tools includes **Recovery Tools**, which starts at the very beginning of every boot. It watches for this and fixes it automatically, with no laptop, USB stick or dealer visit needed.

### How it protects you

| Step | What happens |
|---|---|
| 1️⃣ **Every startup is checked** | Recovery checks whether the last shutdown was clean. Once the screen has loaded and stayed stable, the crash counter resets to zero. |
| 2️⃣ **Crashes 1 and 2** | Each failed startup is counted (one *strike*), and a crash snapshot is saved to USB if a stick is inserted. Nothing is changed yet, since a single bad start can be a one-off. |
| 3️⃣ **Third crash in a row** | Recovery **turns off the plugins you installed most recently**. |
| 4️⃣ **Crashes again** | Recovery turns off **all other optional plugins**. Core plugins and SSH stay on. |
| 5️⃣ **Still not stable** | Recovery turns off SSH and the core plugins and **removes the AutoX System Tools hooks**, so the head unit starts like a stock Mazda unit again. |

### What you can do from the Recovery Tools screen

- **See recent crashes:** how many crashes in a row have been counted, out of 3, and whether the last start-up was clean.
- **Clear** the crash counter.
- <img src="images/icons/ota-usb.svg" width="22" align="top" alt=""> **Logs To USB:** saves a diagnostic snapshot to your USB stick, ready to attach to a bug report.
- **Invoke A Crash Test:** forces a real hardware reset so you can watch Recovery do its job.
  > ⚠️ **The crash test really crashes the head unit.** The screen goes dark and the unit resets within a few seconds, just like a real crash. Recovery counts it as a strike, then resets the counter once the unit has restarted cleanly. **Only run it while parked.** Navigation, audio, the backup camera and phone calls will cut out until the unit restarts.

> 🔒 **Hands off the watchdog.** The CMU has a hardware watchdog that resets the unit if it freezes. Recovery Tools never modifies or disables it. Mazda's own safety reset stays fully in control.

## Features

### The toolbar

Four tools sit at the top of the dashboard:

| <img src="images/icons/recovery.svg" width="48" alt="Recovery Tools"> | <img src="images/icons/drive.svg" width="48" alt="Drive Tools"> | <img src="images/icons/ota.svg" width="48" alt="OTA Tools"> | <img src="images/icons/console.svg" width="48" alt="Console"> |
|:---:|:---:|:---:|:---:|
| **Recovery Tools** | **Drive Tools** | **OTA Tools** | **Console** |

- **On-screen dashboard:** an AutoX System Tools entry in the Applications menu opens the dashboard on the head unit. Plugins are grouped into tabs, and each one turns on or off with a tap.
- <img src="images/icons/ota.svg" width="22" align="top" alt=""> **OTA Tools:** install, update, reinstall and uninstall plugins, and update AutoX itself. No USB stick needed after the first install.
- <img src="images/icons/wifi.svg" width="22" align="top" alt=""> **Wi-Fi setup:** home Wi-Fi with your phone's hotspot as a backup. See [Wi-Fi](#-wi-fi-home-network-and-phone-hotspot) above.
- <img src="images/icons/recovery.svg" width="22" align="top" alt=""> **Recovery Tools:** automatic boot-loop protection and crash logs. See [Recovery Tools](#-recovery-tools-a-safety-net-built-in) above.
- <img src="images/icons/drive.svg" width="22" align="top" alt=""> **Drive Tools:** internal storage usage by partition, SD card and USB usage, and an <img src="images/icons/emmc.svg" width="22" align="top" alt=""> eMMC read check that scans the storage chip for unreadable blocks.
- <img src="images/icons/console.svg" width="22" align="top" alt=""> **Console:** the AutoX and plugin logs on screen, with <img src="images/icons/console-top.svg" width="22" align="top" alt="top"> jump to top, <img src="images/icons/console-bottom.svg" width="22" align="top" alt="bottom"> jump to bottom, <img src="images/icons/console-save.svg" width="22" align="top" alt="save"> save to USB and <img src="images/icons/console-clear.svg" width="22" align="top" alt="clear"> clear.
- **Safe install:** original Mazda files are saved before anything is changed, and the uninstaller restores them.
- **Optional full backup:** the installer can copy the CMU's system files to your USB stick before installing.

## Plugins

Plugins are installed, updated and removed from **OTA Tools**. They come from the [AutoX-System-Tools-Plugins](https://github.com/AutoXTools/AutoX-System-Tools-Plugins) repository.

Optional plugins can be turned off or removed again. When a plugin changes a Mazda file, it keeps what it needs to put the original back. If a file doesn't look exactly as expected, the plugin stops instead of making a partial change.

### Core plugins

Core plugins are installed with System Tools. They can be updated from OTA Tools but not uninstalled.

| Plugin | What it does |
|---|---|
| <img src="images/icons/wifi.svg" width="22" align="top" alt=""> **Enable Wi-Fi** | Joins your home Wi-Fi or your phone's hotspot. Can be turned off and on. Wi-Fi is needed for over-the-air updates. |
| **Wi-Fi Stability** | Reduces Wi-Fi stalls caused by Bluetooth searching for phones that aren't there. |
| <img src="images/icons/ota.svg" width="22" align="top" alt=""> **OTA Tools** | Installs, updates, reinstalls and uninstalls plugins from the internet or a USB stick. |
| <img src="images/icons/recovery.svg" width="22" align="top" alt=""> **Recovery Tools** | Boot-loop protection, crash counter and diagnostic logs. |
| <img src="images/icons/drive.svg" width="22" align="top" alt=""> **Drive Tools** | Storage use for the internal partitions, RAM disk, SD card and USB drives, plus an on-demand eMMC read check. It never changes your storage. |
| <img src="images/icons/console.svg" width="22" align="top" alt=""> **Console** | Shows the AutoX and plugin logs on screen. |

### Access plugins

| Plugin | What it does |
|---|---|
| **Enable SSH** | Starts an SSH server on port 36000 for remote diagnostics. ⚠️ SSH gives full root access to the head unit. Turn it off when you are not using it. |
| **Touchscreen Unlock** | Keeps the touchscreen working while the car is moving. ⚠️ Intended for passenger use. Don't operate the screen while driving. |

### Trim plugins

Turn off services you don't use, for a quicker, cleaner startup.

| Plugin | What it does |
|---|---|
| **Remove Disclaimer** | Skips the disclaimer screen that appears every time the head unit starts. |
| **Disable Logging Service** | Lowers the head unit's system logging from *Info* to *Error*, so it writes far fewer log messages. |
| **Disable Pandora Service** | Stops the Pandora service and removes Pandora from the menus. |
| **Disable SiriusXM** | Stops the SiriusXM services and removes SiriusXM from the menus. Only use this if you don't subscribe. |
| **Disable DVD, CD & TV Services** | Stops the CD, DVD and TV services and removes them from the menus. For cars without a CD/DVD player or TV tuner. |
| **Remove Aha** | Stops the discontinued Aha radio service and removes it from the menus. |
| **Remove Stitcher Service** | Stops the Stitcher service and removes Stitcher from the menus. |

**…and more to come!**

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

1. Download `autox_system_tools.zip` from the [`PreRelease-Branch`](https://github.com/AutoXTools/AutoX-System-Tools/tree/PreRelease-Branch).
2. Unzip it onto the root of a FAT32 USB stick. The stick should contain an `autox/` folder.
3. With the car parked and in accessory (ACC) mode (the engine does not need to be running), insert the USB stick into the car's USB slot.
4. The installer pops up on the screen. Answer each question using the touchscreen:

   | Screen | Choose |
   |---|---|
   | **Install AutoX System Tools?** | **Install** |
   | **NAND Drive Backup** | **Backup** (adds about 5–8 minutes) or **Skip** |
   | **CMU Password Setup:** set password to `jci`? | **Set jci** (recommended; needed for SSH and recovery access) |

5. Wait while the screen shows **"Deploying AutoX files and system hooks… do not remove the USB drive."**
6. When you see **"AutoX System Tools installed successfully! Restarting Mazda Connect in 5 seconds…"**, the head unit restarts by itself.
7. After the restart, remove the USB stick. Open **Applications → AutoX System Tools**.

**Do not turn off the car or remove the USB stick until the head unit has restarted.**

> 🔋 **Battery:** if you install in ACC mode with the engine off, make sure the car's battery is healthy, especially if you choose the full backup, which keeps the head unit running for 10 minutes or more.

## Updating

- **Over Wi-Fi (recommended):** open **OTA Tools** in AutoX System Tools while the head unit is connected to Wi-Fi.
- **From USB:** insert a USB stick with a newer version. The installer detects the existing install and offers **Reinstall**:
  - **Interactive** asks the backup and password questions again.
  - **Reinstall Silent** installs automatically and restarts when done.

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

AutoX System Tools is proprietary software. It is **not** open source.

✅ **You are free to use it:** download the official release from this repository and install it on your vehicle.

🚫 **You may not modify it.** In whole or in part, you may **not**:

- copy, modify, adapt or translate the code or files
- reuse any part of it in another project
- redistribute, re-host, mirror, sell or bundle it
- remove or change any copyright or attribution notices

Being able to view the files on GitHub does not grant any license to use them beyond what is stated above. The software is provided "as is", without warranty of any kind. AutoX is not liable for any damage to your vehicle or data.

Mazda and Mazda Connect are trademarks of Mazda Motor Corporation. They are used here only to describe compatibility.
