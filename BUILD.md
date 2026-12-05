# Build & Release Guide

How to compile **Drone Battle** into a Windows `.exe` and an Android `.apk`, and how to handle **code signing without paying**.

---

## 0. The signing reality (read this first)

Your worry — "signing costs money, so I can't" — is mostly a myth for this project:

| Target | Signed? | Cost | What the user sees |
|---|---|---|---|
| **Android APK (sideload)** | **Required**, but **self-signed** | **$0** | "Unknown sources / not from Play" warning → *Settings → allow*. Normal for every indie APK. |
| **Android via Google Play** | Play re-signs for you | **$25 one-time** (developer account) | No warning; Play Protect managed. |
| **Windows EXE (unsigned)** | Optional | **$0** | SmartScreen "unknown publisher" → *More info → Run anyway*. |
| **Windows EXE (OSS-signed)** | Free via **SignPath Foundation** | **$0** (open-source projects) | Removes SmartScreen prompt, fewer AV flags. |
| Windows paid certs | OV ~$70–100/yr, EV ~$200–400/yr, Azure Trusted Signing ~$10/mo | 💰 | Instant reputation (EV). Not needed here. |

**Bottom line:** you can ship both targets for **$0**. Android certificates are *always* self-signed and free — a paid cert changes nothing for sideloading. On Windows, because you'll be open-source on GitHub, **SignPath Foundation signs your `.exe` for free**.

---

## 1. One-time toolchain setup

### 1a. Godot export templates (both targets)
Editor → **Project → Manage Export Templates → Download** (matches your **4.7.2.stable** editor, ~1 GB). Without these, export does nothing.

### 1b. Android only
1. **JDK 17** (Temurin/Adoptium). Provides `keytool` and the signing tools.
2. **Android SDK** — install via Android Studio or the `cmdline-tools`:
   - `platform-tools` (adb)
   - `build-tools;34.0.0` (zipalign, apksigner)
   - `platforms;android-34` (or 35)
   - `ndk;...` **only if** you enable Gradle build (native plugins / custom permissions). A plain APK does not need the NDK.
3. In Godot: **Editor → Editor Settings → Export → Android** → set **Java SDK Path**, **Android SDK Path**.

### 1c. Windows only
Nothing beyond Godot + export templates.

---

## 2. Windows `.exe`

### Build (editor)
**Project → Export → Windows Desktop → Export Project**. Output: `build/DroneBattle.exe` (single file; `embed_pck=true`).

### Build (headless / CI)
```bash
./Godot_v4.7.2-stable_win64_console.exe --headless \
  --path game --export-release "Windows Desktop" ../build/DroneBattle.exe
```

### Code signing
- **Unsigned (fine):** ship as-is. Users bypass SmartScreen with *More info → Run anyway*.
- **Free OSS signing (recommended):** register the repo at [SignPath Foundation](https://signpath.org/), add a GitHub Action that calls `signpath`. See <https://signpath.org/projects/>. This removes the SmartScreen prompt and cuts antivirus false-positives.

### Reducing antivirus false-positives (the "security software blocks it" issue)
- **Do not** pack the exe (no UPX) — packers are the #1 false-positive trigger.
- Keep stable file/version metadata (`application/product_name`, versions).
- Submit the build once to **Microsoft Defender** (free [submission portal](https://www.microsoft.com/wdsi/filesubmission)) and scan on [VirusTotal](https://www.virustotal.com) to pre-clear AV vendors.
- Distribute via **GitHub Releases** — download reputation builds over time.
- A real Authenticode signature (SignPath/EV) is the strongest signal to AV engines.

---

## 3. Android `.apk`

### 3a. Generate a free self-signed keystore (once, keep it forever)
```bash
keytool -genkeypair -v -keystore dronebattle.keystore -alias dronebattle \
  -keyalg RSA -keysize 2048 -validity 10000
```
- **`-validity 10000`** ≈ 27 years — Android 14+ and Play require the cert to stay valid well past 2033.
- **Back this file up.** Losing it means you can never update the same app. Store the password safely.

### 3b. Point Godot at it
**Project → Export → Android → Release** section → set **Release Keystore** = `dronebattle.keystore` and the **store/alias passwords**. (Debug keystore is auto-generated.)

### 3c. Set the package name
In the Android preset, `package/unique_name` (e.g. `com.yourname.dronebattle`). This is the app's permanent ID on devices — **never change it after release.**

### 3d. Export
**Project → Export → Android → Export APK** → `build/drone-battle.apk`.
- Keep **Gradle Build OFF** for a plain APK (faster, fewer deps). Turn it ON only for native plugins or extra permissions.
- For Google Play upload, export **AAB** instead of APK (Play requires AAB).

### 3e. Install on a phone (the main hurdle — and it's free)
1. Upload the `.apk` to **GitHub Releases**.
2. On the phone: open the release link → download → *Allow from unknown sources* for the browser → install.
3. Android shows a **"not verified / Play Protect"** notice for any self-signed APK. This is **expected** and unrelated to paying for a cert — it appears for every non-Play app. The user taps through it.
4. **To remove that notice entirely:** publish to **Google Play** ($25 one-time). For a personal/small release, sideloading is the standard $0 path.

---

## 4. Release checklist

- [ ] Export templates installed for **4.7.2.stable**.
- [ ] Android keystore generated, **backed up**, and wired into the preset.
- [ ] Package `unique_name` chosen and frozen.
- [ ] Version `code` + `name` bumped for updates.
- [ ] Windows: no packer; metadata set; (optional) SignPath signing.
- [ ] Both builds smoke-tested on real hardware (HD 4000 PC + a mid-range Android).
- [ ] Upload `.exe` + `.apk` to GitHub Releases with install notes.

---

## 5. Notes specific to this project

- **Renderer:** GL Compatibility (works on Intel HD 4000 / ANGLE and mobile). VRAM compression ETC2/ASTC is already enabled in `project.godot` — good for Android memory.
- **Orientation:** handheld landscape (set in `project.godot`).
- **Save data:** stored in `user://pilot_inventory.json` (device-local; validated on load).
- **No network permissions needed** — the Android preset leaves `INTERNET=false`.
