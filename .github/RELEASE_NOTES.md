## VOID 1.5 🕳️

VOID has a logo now: three rings of light sinking into an event horizon. It's on the Windows shortcuts, the Mac app and the README.

### 🛡️ Safer cleanup
- **Leftover scans can't reach your own folders.** Your profile, Desktop, Documents, a whole drive, Program Files, Windows and Steam libraries are never offered as an app's leftovers. An app's install folder is only offered when it's named after the app.
- **Nothing in use gets touched.** Temp files from the last 24 hours stay, caches of browsers and apps that are open are skipped (Chrome, Edge, Brave, Discord, Xcode, the Simulator, any running Mac app), and so is iCloud's sync data. Windows Update's downloads are left alone while an update waits for a restart.
- **Backups first, or nothing.** Registry entries and launch items are only removed after their backup is written.
- **The Trash means the Trash.** On a Mac, a leftover Finder can't trash stays where it is. Only caches and temp files are ever deleted outright.
- **Sibling apps are safe.** Uninstalling Chrome or Edge no longer matches Canary or Beta data, and a second copy of an app keeps its settings.
- **Removing VOID keeps your backups.** They move to `Documents/VOID backups`.
- Mounted disk images, ISO files and portable apps next to your installers start unticked. Windows services that were already stopped stay stopped after a clean.

### 📈 Live status you can trust
- **Windows:** CPU matches Task Manager (it counts turbo boost), each frame is about 3x faster to read, disk shows real active time, and VPN or virtual adapters no longer double your network speed. AMD and Intel GPUs get a load and VRAM row too, and NVIDIA temperatures stop showing decimals that pushed the box out of line.
- **macOS:** CPU now reacts within a second instead of averaging over a minute, network speeds are timed to the millisecond, and Macs that report it get a GPU row.
- Every row lines up on one grid now: meters, graphs and labels.

### ⬇️ Downloads
| | |
|---|---|
| 🍎 **macOS** | `VOID-macOS.dmg`: open it, drag **VOID** to **Applications** |
| 🪟 **Windows** | `VOID-windows.zip`: unzip, double-click **Install VOID.cmd** |

Or install with one line: see the [README](https://github.com/kelcum/void#-install).

### 🍎 First time opening the Mac app
VOID isn't notarized by Apple (that needs a paid developer account). The first time, open it, click **Done**, then go to **System Settings → Privacy & Security → Open Anyway**, and allow it to control **Terminal**. Terminal fans: `xattr -dr com.apple.quarantine /Applications/VOID.app`
