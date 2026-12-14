<p align="right">
  🌐 <strong>Language:</strong> <strong>English</strong> | <a href="../../pl/dev/DEVICE_TESTING_GUIDE.md">Polski</a>
</p>

# Physical Device Testing Guide

**Project:** VolleyLive (`CameraMobile4Sport`)  
**Android Package ID:** `com.goshawk.volleylive.volleylive`  
**Minimum Android Version:** API 24+ (Android 7.0+)

---

## 1. Smartphone Prerequisites

Before running tests on physical devices (Phone A — Camera and Phone B — Scorer), enable Developer Options and USB Debugging on both phones:

1. **Enable Developer Options:**
   - **Settings → About phone → Software information** → tap **Build number** 7 times.
2. **Enable USB Debugging:**
   - **Settings → System / Additional settings → Developer options**.
   - Turn on **USB Debugging**.
   - *(On Realme / Oppo / Xiaomi devices also enable:)* **Install via USB** and **USB Debugging (Security settings)**.
3. **Authorize the computer:**
   - Connect via USB and accept *"Always allow from this computer"*.

---

## 2. Identifying Devices (ADB / Flutter)

On Windows, `adb` is typically located at:
```powershell
$adb = "$env:LOCALAPPDATA\Android\Sdk\platform-tools\adb.exe"
```

List connected devices from the repository root:
```powershell
flutter devices
# or directly via ADB:
& $adb devices -l
```

Note the device serials as `<PHONE_A_ID>` and `<PHONE_B_ID>` from the first column of `adb devices`.

---

## 3. Building & Deploying the App

### Option A: Build APK Once & Install on Both Phones (Recommended)

```powershell
# 1. Build APK with local OAuth config (omitting the flag still works for non-OAuth tests)
flutter build apk --debug --dart-define-from-file=config/oauth.local.json

# 2. Install on Phone A (-r preserves existing app data/settings)
& $adb -s <PHONE_A_ID> install -r build\app\outputs\flutter-apk\app-debug.apk

# 3. Install on Phone B
& $adb -s <PHONE_B_ID> install -r build\app\outputs\flutter-apk\app-debug.apk
```

### Option B: Live Debugging (`flutter run` with Hot Reload)

Open two terminals and run:
```powershell
# Terminal 1 (Phone A)
flutter run -d <PHONE_A_ID> --dart-define-from-file=config/oauth.local.json

# Terminal 2 (Phone B)
flutter run -d <PHONE_B_ID> --dart-define-from-file=config/oauth.local.json
```

### Option C: Wireless Distribution (No USB Cable)

After building `build\app\outputs\flutter-apk\app-debug.apk` (or `app-release.apk`), transfer the APK via **Quick Share** or cloud storage and install directly on each phone.

---

## 4. End-to-End Test Scenarios

### Scenario 1: Camera View (Phone A — `PhoneACameraScreen`)
**Goal:** Verify responsive layout, zero `RenderFlex overflowed` issues in portrait/landscape, and clean framing.

1. Launch the app and select **Phone A (Camera)**.
2. **Portrait Orientation:**
   - Check the top telemetry bar (`MENU`, `SĘDZIA`, `STATYSTYKI`, `KADR`) and status row (`REC`, video preset, network status, battery).
   - Tap **`KADR`** — all controls should hide, leaving a clean camera preview with the scoreboard overlay; tap the screen to restore controls.
   - Check the bottom bar: `START TRANSMISJI / REC`, live audio VU meter, and lens switchers (`0.5x`, `1x`, `2x`).
3. **Landscape Orientation:**
   - Rotate to landscape and verify the top bar clears camera punch-holes and screen edges.
   - Verify side controls (`EV`, zoom, `AF`, `AE`) and safe spacing between the telemetry bar and `ScoreboardOverlay`.

### Scenario 2: Scorer Cockpit (Phone B — `PhoneBScorerScreen`)
**Goal:** Verify tactile scoring controls and preview toggle.

1. Launch the app on the second phone in **Phone B (Scorer)** mode.
2. Verify the 2-row header (`MENU`, `PODGLĄD / KOKPIT`, tools, plus `START LIVE`, `START REC`, and `Phone A` connection pill).
3. Test toggling **`PODGLĄD / KOKPIT`** and tapping score pads for the selected sport.

### Scenario 3: Dual-Phone P2P Sync (LAN / Hotspot WebSocket)
**Goal:** Verify real-time scoreboard sync and low-res preview between both devices.

1. Connect both phones to the same Wi-Fi network or enable **Mobile Hotspot** on one phone.
2. Start a match on Phone B and open the QR pairing screen.
3. On Phone A, scan the QR code (or connect manually via IP).
4. Update the score on Phone B → verify instant scoreboard updates on Phone A and latency readout `Phone A (XX ms)`.

---

## 5. ADB Diagnostic Commands

```powershell
# Capture a screenshot from a connected phone:
& $adb -s <PHONE_A_ID> exec-out screencap -p > screenshot_phone_a.png

# Stream Flutter logs live:
& $adb -s <PHONE_A_ID> logcat -s flutter

# Inspect battery & temperature telemetry:
& $adb -s <PHONE_A_ID> shell dumpsys battery
```

---

## 6. ADB & Deployment Troubleshooting

| Issue | Cause | Fix |
| --- | --- | --- |
| `adb` command not found | `platform-tools` not in `PATH` | Use full path: `& "$env:LOCALAPPDATA\Android\Sdk\platform-tools\adb.exe"` |
| Device shows `unauthorized` | USB debugging RSA prompt not accepted on phone | Unlock phone and accept USB debugging |
| `INSTALL_FAILED_UPDATE_INCOMPATIBLE` | APK signing conflict with previous install | Uninstall previous build: `& $adb -s <DEVICE_ID> uninstall com.goshawk.volleylive.volleylive` |
| Realme / Xiaomi blocks USB install | Vendor security toggle enabled | Enable **Install via USB** in Developer Options |
