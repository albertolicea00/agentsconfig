# BlueCricialX10 (Crucial X10 1 TB - APFS)

Complete setup and reference guide for using the **Crucial X10 1 TB** external SSD on macOS for game engines, mobile/desktop SDKs, local AI models, Docker, and backups.

---

## 1. Hardware, Format & macOS Tuning

* **Drive:** Crucial X10 (1 TB)
* **Filesystem:** **APFS (GUID Partition Map)**
  * **Why APFS instead of ExFAT:** APFS is native to macOS SSDs, supports UNIX permissions and real symlinks, and avoids build/script failures common on ExFAT (e.g. Android NDK, Gradle, Unreal, CocoaPods).
* **Measured Speed:** **~828 MB/s** sequential write (USB 3.2 Gen 2 — 10 Gbps).
  * **Note:** Connect directly to a Mac USB-C/Thunderbolt port with the original USB-C cable. Hubs or non-10Gbps cables drop speed to ~400 MB/s (USB 3.0 / 5 Gbps).
* **Spotlight Exclusion:** Excluded `BlueCricialX10` in *System Settings → Siri & Spotlight → Spotlight Privacy* so macOS does not index thousands of temporary build/cache files.

---

## 2. Folder Structure (`/Volumes/BlueCricialX10/`)

| Folder | Purpose |
| :--- | :--- |
| `AI/LMStudio/models/` | *Models Directory* in LM Studio (heavy GGUF/MLX models) |
| `AI/Ollama/models/` | `OLLAMA_MODELS` target for Ollama |
| `Assets/` | Shared asset packs, 3D models, textures, audio |
| `Docker/DockerDesktop/` | *Disk image location* (`Docker.raw`) in Docker Desktop |
| `Engines/Godot/` | Backup of Godot `Application Support` (export templates) and `Caches` |
| `Engines/Unity/` | `Installs/`, `Downloads/`, and `Templates/` for Unity Hub |
| `Engines/Unreal/` | *Install location for developer tools* (Unreal Engine) in Epic Games Launcher |
| `Games/` | Games (`Epic`, `Steam`, `RetroArch`, `Other`) |
| `SDKs/Android/SDK/` | Android SDK (`ANDROID_HOME` / `ANDROID_SDK_ROOT`) |
| `SDKs/Android/AVD/` | Android Virtual Devices / emulators (`ANDROID_AVD_HOME`) |
| `SDKs/Android/Extras/` | `apache-maven-3.9.9` and `gmaven-agp3.4.0-support28-androidx1` |
| `SDKs/Android/JDK/` | Reserved for standalone JDKs if needed |
| `SDKs/Android/NDK/` | Reserved for standalone NDKs if needed |
| `SDKs/Backups/CoreSimulator/` | Backup copy of `~/Library/Developer/CoreSimulator` |
| `SDKs/Gradle/` | Shared Gradle cache (`GRADLE_USER_HOME`) |
| `SDKs/iOS_DeviceSupport/` | Xcode iOS device debug symbols |

---

## 3. Symlinks & Environment Variables

### Why both symlinks and `~/.zshrc`?
GUI apps launched from the macOS Dock/Finder (Unity, Godot, Android Studio, Xcode) do **not** always read `~/.zshrc`. Leaving symlinks at the default macOS paths guarantees that **100% of tools** (CLI and GUI) read/write directly to the SSD.

### Active Symlinks (`~/`)
* `~/.gradle` → `/Volumes/BlueCricialX10/SDKs/Gradle`
* `~/.android/avd` → `/Volumes/BlueCricialX10/SDKs/Android/AVD`
* `~/Library/Android/sdk` → `/Volumes/BlueCricialX10/SDKs/Android/SDK`
* `~/Library/Developer/Xcode/iOS DeviceSupport` → `/Volumes/BlueCricialX10/SDKs/iOS_DeviceSupport`
* `~/Library/Containers/com.docker.docker/Data/vms/0/data` → `/Volumes/BlueCricialX10/Docker/DockerDesktop`

### `~/.zshrc` Configuration
```zsh
# Android SDK & Tools (Crucial X10 SSD)
export ANDROID_HOME="/Volumes/BlueCricialX10/SDKs/Android/SDK"
export ANDROID_SDK_ROOT="$ANDROID_HOME"
export ANDROID_AVD_HOME="/Volumes/BlueCricialX10/SDKs/Android/AVD"
export GRADLE_USER_HOME="/Volumes/BlueCricialX10/SDKs/Gradle"
export OLLAMA_MODELS="/Volumes/BlueCricialX10/AI/Ollama/models"
export PATH="$PATH:$ANDROID_HOME/platform-tools:$ANDROID_HOME/cmdline-tools/latest/bin:/Volumes/BlueCricialX10/SDKs/Android/Extras/apache-maven-3.9.9/bin"

export ANDROID_NDK_HOME="/opt/homebrew/share/android-ndk"
```

---

## 4. Per-App Configuration

* **Unity Hub (*Settings*):**
  * Installs: `/Volumes/BlueCricialX10/Engines/Unity/Installs` (use `Cmd + Shift + G` in picker if external volumes are hidden; grant *Removable Volumes* / *Full Disk Access* if needed)
  * Downloads: `/Volumes/BlueCricialX10/Engines/Unity/Downloads`
  * Templates: `/Volumes/BlueCricialX10/Engines/Unity/Templates`
* **Epic Games Launcher (*Settings*):**
  * Install location for developer tools: `/Volumes/BlueCricialX10/Engines/Unreal`
  * Install location for games: `/Volumes/BlueCricialX10/Games/Epic`
* **Android Studio (*Settings*):**
  * *Languages & Frameworks → Android SDK:* `/Volumes/BlueCricialX10/SDKs/Android/SDK`
  * *Build, Execution, Deployment → Build Tools → Gradle → Gradle user home:* `/Volumes/BlueCricialX10/SDKs/Gradle`
  * *Gradle JDK:* keep default (`Android Studio.app/Contents/jbr/Contents/Home`)
* **LM Studio (*My Models / Settings*):**
  * *Models Directory:* `/Volumes/BlueCricialX10/AI/LMStudio/models`
  * *App home directory:* keep default (`~/.lmstudio`)
* **Docker Desktop (*Settings → Resources → Advanced*):**
  * *Disk image location:* `/Volumes/BlueCricialX10/Docker`

---

## 5. What Belongs on the SSD vs. What Stays on the Mac

### Move / Store on SSD
* Game engines (Unreal, Unity) and large asset packs
* Android SDK, Android AVDs, Gradle cache
* Xcode `iOS DeviceSupport` (via symlink)
* Local AI models (Ollama, LM Studio)
* Docker disk image (`Docker.raw`)
* Backups of heavy folders (e.g., `SDKs/Backups/CoreSimulator/`)

### Keep on Internal Mac SSD
* **`~/Library/Developer/CoreSimulator` (7.3 GB):** Xcode's `CoreSimulatorService` daemon can fail or misbehave if simulators live on an external drive. Keep it internal (and back up to `SDKs/Backups/CoreSimulator/` if needed; clean old ones with `xcrun simctl delete unavailable`).
* **`~/Library/Developer/Xcode/DerivedData` & `~/Library/Caches`:** Ephemeral build/app caches; safe to delete when low on space, no need to move.
* **`~/.lmstudio` & `Android Studio.app/Contents/jbr`:** Lightweight app config and bundled JDK.

### What Does NOT Work Natively on macOS
* **Windows Android SDK binaries (`platform-tools`, `build-tools`, `tools` with `.exe`):** Only platform-independent folders (`platforms/`, `system-images/`, `sources/`, `skins/`) can be reused on macOS.
* **Retro Console SDK `.7z` archives (3DO, N64, GameCube, Dreamcast, Saturn, PS1, etc.):** Official 90s/2000s installers are Windows/DOS-only. Only documentation/PDFs/headers inside them are usable directly on macOS; use modern toolchains (`devkitPro`, `libdragon`) and native emulators (`Dolphin`, `RetroArch`) instead.
