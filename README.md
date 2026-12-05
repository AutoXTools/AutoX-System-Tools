# AutoX System Tools

**System tools and a plugin platform for the Mazda Connect (CMU) infotainment unit.**

AutoX System Tools adds an **AutoX System Tools** entry to the head unit's Applications menu. From there you can turn tweaks and plugins on and off, check storage, and update AutoX, all from the touchscreen.

> 🧪 **Status: Pre-release.** AutoX System Tools is currently in pre-release testing. All downloads are on the [`PreRelease-Branch`](https://github.com/AutoXTools/AutoX-System-Tools/tree/PreRelease-Branch). `Release-Branch` will be populated with the first stable release.

> ⚠️ **Use at your own risk.** AutoX System Tools modifies the software on your car's infotainment unit. A power loss during install, removing the USB stick too early, or unsupported firmware can leave the CMU unbootable. You are responsible for your vehicle. This project is not affiliated with, endorsed by, or supported by Mazda Motor Corporation.

---

## Screenshots

| Dashboard | Recovery Tools |
|---|---|
| ![AutoX System Tools dashboard, Tweak tab](images/01-dashboard-tweaks.png) | ![Recovery Tools: boot-loop protection and crash log](images/02-recovery-tools.png) |
| **Drive Tools** | **OTA Tools** |
| ![Drive Tools: internal storage, SD card and USB usage](images/03-drive-tools.png) | ![OTA Tools: install and update plugins over Wi-Fi](images/04-ota-tools-prod-tweaks.png) |

*Screenshots taken on the head unit. Pre-release; screens may change.*

## 📡 Over-the-air: install once, then never need a USB stick again

Most head unit mods mean copying files to a USB stick, walking out to the car, and plugging it in, every time you want to change something. **AutoX System Tools only needs USB once, for the first install.** After that, everything is done from **OTA Tools** on the head unit over Wi-Fi.

| With OTA Tools you can… | |
|---|---|
| 🧩 **Install plugins** | Browse the available plugins and install one with a tap. |
| 🔄 **Update plugins** | Get the latest version of a plugin with a tap, right from the car. |
| 🗑️ **Uninstall plugins** | Remove a plugin just as easily. Original Mazda files are put back. |
| ⬆️ **Update AutoX itself** | System Tools updates over the air too, and keeps your enabled plugins and settings. |
| ✅ **Check what's installed** | The *Installed* tab shows everything on your head unit. |
| 💾 **Still use USB if you want** | No Wi-Fi in the garage? OTA Tools can also install plugins from a USB stick. |

Every plugin download is checked against the size and MD5 checksum published in the plugin catalog before it is installed, so a broken or incomplete download is never applied.

## 🛟 Recovery Tools: a safety net built in

The biggest fear with any head unit mod is a **boot loop**: the screen never finishes starting, and you're stuck. AutoX System Tools includes **Recovery Tools**, which starts at the very beginning of every boot. It watches for this and fixes it automatically, with no laptop, USB stick or dealer visit needed.

### How it protects you

| Step | What happens |
|---|---|
| 1️⃣ **Every startup is checked** | Recovery checks whether the last shutdown was clean, using Mazda's own unexpected-shutdown flag. Once the screen has fully loaded and stayed stable, the crash counter resets to zero. |
| 2️⃣ **Crashes 1 and 2** | Each failed startup is counted (one *strike*), and a crash snapshot is saved to USB if a stick is inserted. Nothing is changed yet, since a single bad start can be a one-off. |
| 3️⃣ **Third crash in a row** | Recovery **rolls back the plugins you installed most recently** and keeps the rest of AutoX. A message on screen lists which plugins were removed. |
| 4️⃣ **Still not stable?** | Recovery **removes AutoX System Tools** so the head unit starts like a stock Mazda unit again. Crash logs are saved to USB so the problem can be found. |

### What you can do from the Recovery Tools screen

- **See recent crashes:** shows how many consecutive crashes have been counted.
- **Clear** the crash counter.
- **Logs To USB:** saves a diagnostic snapshot to `autox/crash_logs/` on your USB stick, ready to attach to a bug report. It includes Mazda error logs, kernel messages (`dmesg`), running processes, memory use and the recent system log.
- **Invoke A Crash Test:** forces a real hardware reset so you can watch Recovery do its job.
  > ⚠️ **The crash test really crashes the head unit.** The screen goes dark and the unit resets within a few seconds, just like a real crash. Recovery counts it as a strike, then resets the counter once the unit has restarted cleanly. **Only run it while parked.** Navigation, audio, the backup camera and phone calls will cut out until the unit restarts.
- **Live log:** see the recovery service's status as it runs.

> 🔒 **Hands off the watchdog.** The CMU has a hardware watchdog that resets the unit if it freezes. Recovery Tools never modifies or disables it. Mazda's own safety reset stays fully in control.

## Features

- **On-screen dashboard:** an AutoX System Tools entry in the Applications menu opens the dashboard on the head unit. Plugins are grouped into Core, Access, Trim and Tweak tabs, and each one turns on or off with a tap.
- **OTA Tools:** install, reinstall, update and uninstall plugins, and update AutoX itself, over Wi-Fi. No USB stick needed after the first install.
- **Recovery Tools:** automatic boot-loop protection and crash logs. See [Recovery Tools](#-recovery-tools-a-safety-net-built-in) above.
- **Drive Tools:** internal storage usage by partition, SD card and USB usage, and an eMMC read check that scans the storage chip for unreadable blocks.
- **Safe install:** original Mazda files are saved before anything is changed, and the uninstaller restores them.
- **Optional full backup:** the installer can copy the CMU's internal storage to your USB stick before installing.

## Plugins

Plugins are installed, updated and removed from **OTA Tools**. They come from the [AutoX-System-Tools-Plugins](https://github.com/AutoXTools/AutoX-System-Tools-Plugins) repository.

Every plugin can be turned off again. When a plugin changes a Mazda file, it keeps the original line next to its change and puts it back on removal. If a file doesn't look exactly as expected, the plugin stops and rolls back instead of making a partial change.

### Core plugins

Core plugins are always installed with System Tools and are updated with it. They can't be uninstalled.

| Plugin | What it does |
|---|---|
| **Enable Wi-Fi Service** | Connects the head unit to a Wi-Fi network, or runs it as a Wi-Fi hotspot. Supports a backup network and an automatic mode. Tap to turn Wi-Fi on or off; press and hold to configure. Wi-Fi is needed for over-the-air updates. |
| **OTA Tools** | Installs, reinstalls, updates and uninstalls plugins over Wi-Fi, and updates AutoX System Tools itself. Also installs plugins from a USB stick. |
| **Recovery Tools** | Boot-loop protection. If the head unit fails to start cleanly 3 times in a row, it removes the most recently installed plugins. If it still cannot reach a stable state, it removes AutoX System Tools completely. Shows recent crashes and can save logs to USB. |
| **Drive Tools** | Shows storage use for every internal partition, the RAM disk, the SD card and USB drives. Includes an on-demand eMMC read check that scans the storage chip for unreadable blocks. Read-only: it never changes your storage. |
| **Console** | A full-screen view of the AutoX system output log. Clear the view or save the log to a file. |

### Optional plugins

| Plugin | What it does |
|---|---|
| **Enable SSH Service** | Starts an SSH server on port 36000 for remote diagnostics. ⚠️ SSH gives full root access to the head unit. Turn it off when you are not using it. |
| **Remove Disclaimer** | Skips the disclaimer screen that appears every time the head unit starts. |
| **Disable Logging Service** | Lowers the head unit's system logging from *Info* to *Error*, so it writes far fewer log messages. This means less background work and less wear on internal storage. |
| **Disable Pandora Service** | Stops the Pandora service from starting and removes Pandora from the menus. |
| **Disable SiriusXM Service** | Stops the SiriusXM satellite radio services and removes the SiriusXM entries from the menus. Only use this if you don't subscribe to SiriusXM. |
| **Disable DVD, CD & TV Services** | Stops the CD, DVD and TV services and removes them from the menus. For cars without a CD/DVD player or TV tuner. |
| **Remove Aha Service** | Stops the Aha radio service from starting and removes Aha from the menus. |
| **Remove Stitcher Service** | Stops the Stitcher service from starting and removes Stitcher from the menus. |
| **Touchscreen Unlock** | Keeps the touchscreen working while the car is moving. Normally Mazda Connect disables touch above walking speed. ⚠️ Intended for passenger use. Don't operate the screen while driving. |

The Pandora, SiriusXM, DVD/CD/TV, Aha and Stitcher plugins all **speed up startup** by not loading services you don't use.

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

Uninstall from inside AutoX System Tools. The uninstaller restores the original Mazda files and restarts the head unit.

## Branches

| Branch | Purpose |
|---|---|
| `Release-Branch` | Stable releases. Empty until the first stable release. |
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
