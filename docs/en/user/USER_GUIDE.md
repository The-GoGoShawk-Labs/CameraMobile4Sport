<p align="right">
  🌐 <strong>Language:</strong> <strong>English</strong> | <a href="../../pl/user/USER_GUIDE.md">Polski</a>
</p>

# VolleyLive — User Guide

This guide explains how to set up and operate **VolleyLive (`CameraMobile4Sport`)** on match day — whether you are filming solo with one smartphone or running a two-phone broadcast with a remote scorer.

---

## 1. Requirements

- **Camera Smartphone (Phone A):** Android 7.0+ (API 24+), recommended 4 GB+ RAM, tripod mount, and a power bank for long tournaments.
- **Scorer Smartphone (Phone B — optional):** Android 7.0+ (API 24+), connected to the same Wi-Fi network or mobile hotspot as Phone A.
- **Internet Upload Speed (for Live Streaming):**
  - `720p30` (2500 kbps): at least **4 Mbps** stable upload.
  - `1080p30` (4500–6800 kbps): at least **8–10 Mbps** stable upload.
  - `1080p60` (8000 kbps): at least **12+ Mbps** stable upload.

---

## 2. Operating Modes

On the start screen (*Mode Select*), choose how you want to run the match:

| Mode | Best For | What It Does |
| --- | --- | --- |
| **Single-Phone (Phone A Camera + Unified Scorer)** | Solo filming on a tripod | Streams/records video with GPU scoreboard overlay while letting you update the score directly on the same screen. |
| **Dual-Phone: Phone A (Camera) + Phone B (Scorer)** | Clean tripod filming with a dedicated scorer | Phone A stays mounted on the tripod; Phone B controls the scoreboard, monitors live low-res preview, and triggers `LIVE` / `REC` remotely over LAN/Hotspot. |
| **Statistician Mode** | Coaches & match analysts | Provides a 2D tactical court view with homography calibration and Picture-in-Picture (PiP) video review. |

---

## 3. Supported Sports & Scoreboard Studio

VolleyLive supports 5 match profiles:

- **Indoor Volleyball** (*Siatkówka Halowa*) — sets, points (`+1`), serve indicator, timeouts, substitutions.
- **Beach Volleyball** (*Siatkówka Plażowa*) — sets, points (`+1`), serve indicator.
- **Basketball** (*Koszykówka*) — quarters, `+1 / +2 / +3` point pads, fouls, timeouts, match clock.
- **Football / Futsal** (*Piłka Nożna / Futsal*) — halves, goals (`+1`), fouls, match clock.
- **Generic Sport** (*Sport Ogólny / Inny*) — flexible rounds and `+1` scoring.

### Customizing the Scoreboard (*Scoreboard Studio*)
Open the palette icon (**Scoreboard Studio**) from the start screen or camera settings to configure:
- **Team names, 3-letter short codes** (auto-derived or custom), and **team colors**.
- **5 Broadcast Themes:** *TV Pro Broadcast*, *Broadcast Pro Compact (3-letter)*, *Cyber Glow Neon*, *Minimalist Clean*, and *Beach Volley 2v2*.
- **Screen Anchor Position:** place the scoreboard in your preferred corner/edge so it never blocks the court action.

---

## 4. Dual-Phone Setup & Pairing (Phone A + Phone B)

1. **Connect both phones to the same local network:**
   - Recommended on sports halls: enable **Mobile Hotspot** on one phone (or a pocket router) and connect the other phone to it.
   - Alternatively, connect both phones to the same local Wi-Fi (make sure AP/client isolation is disabled).
2. **Start Phone B (Scorer):**
   - Select **Phone B (Scorer)**, configure match details (sport, teams, colors), and open the pairing QR code / host IP screen.
3. **Join from Phone A (Camera):**
   - Select **Phone A (Camera)** and scan the QR code displayed on Phone B (or enter the IP/pairing code manually).
4. **Verify Sync:**
   - Confirm the green connection pill (`Phone A (XX ms)`) appears on Phone B.
   - Tap a point on Phone B — the scoreboard burned into Phone A's camera preview updates immediately.

---

## 5. Camera Controls & Framing (Phone A)

- **Clean Framing (`KADR`):** hides all UI controls to inspect the full-frame broadcast view with the scoreboard overlay. Tap anywhere on the screen to restore controls.
- **Optical / Digital Lenses & Exposure:** switch lenses (`0.5x`, `1x`, `2x`), adjust zoom, exposure (`EV`), autofocus (`AF`), and auto-exposure (`AE`) from the side controls.
- **Audio & VU Meter:** monitor live microphone levels on the bottom bar and toggle microphone mute anytime without stopping the stream.

---

## 6. Live Streaming & Local Recording

### A. YouTube Live (Recommended — 7-Step Flow)
> Note: Your YouTube channel must have Live Streaming enabled in YouTube Studio (first-time activation takes 24 hours). For developer OAuth build setup, see [YouTube OAuth Setup](../dev/YOUTUBE_OAUTH_SETUP.md).

1. Tap **START LIVE** and open the **YouTube Live** tab.
2. Tap **Sign in to YouTube (browser)** — sign in via Chrome Custom Tabs and select your personal or Brand Account channel.
3. Enter the broadcast title, choose visibility (*Public / Unlisted / Private*), and tap **Create YouTube Broadcast**. The broadcast becomes **READY** with a shareable `youtu.be/...` link.
4. Tap **START** — Phone A starts encrypted **RTMPS** streaming and YouTube transitions automatically to `LIVE`.
5. Tap **STOP** to pause sending video while keeping the YouTube session open (you can tap **RESUME**).
6. Tap **FINISH** and confirm to finalize the broadcast on YouTube (saves as VOD and wipes the single-use stream key from Android Keystore).

### B. Meta / Facebook Live & Custom RTMP
- Open **Stream Settings**, select **Meta / Facebook Live (RTMPS)** or **Generic RTMPS / RTMP**, paste the server URL and stream key (stored securely in Android Keystore), and choose a preset (`720p30`, `720p60`, `1080p30`, `1080p 6800 Studio`, `1080p60`, or `Custom`).

### C. Local Program Recording
- Enable **Local Program Recording** in settings and choose your target folder (*Storage Folder Picker*).
- You can record locally **with or without** an active internet stream. The scoreboard overlay is burned directly into the saved MP4 video.

---

## 7. Safe Shutdown

When finishing a match, stop active recording/streaming first, or press Back twice on the start screen. VolleyLive's **Safe Shutdown** sheet warns you if any recording, live stream, or P2P session is still active so you never lose a match file by accident.

---

Need help fixing an issue on court? See [Troubleshooting](TROUBLESHOOTING.md).
