<p align="right">
  🌐 <strong>Language:</strong> <strong>English</strong> | <a href="README.pl.md">Polski</a>
</p>

# VolleyLive (`CameraMobile4Sport`)

[![Flutter](https://img.shields.io/badge/Flutter-3.x-02569B?logo=flutter&logoColor=white)](https://flutter.dev)
[![Dart SDK](https://img.shields.io/badge/Dart-%5E3.10.8-0175C2?logo=dart&logoColor=white)](https://dart.dev)
[![Android](https://img.shields.io/badge/Android-API%2024%2B-3DDC84?logo=android&logoColor=white)](https://developer.android.com)
[![License](https://img.shields.io/badge/License-Apache%202.0-blue.svg)](LICENSE)

**VolleyLive** is a Flutter + native Android sports broadcasting system that turns one or two smartphones into a live production setup with real-time GPU scoreboard burn-in, multi-sport scoring, local recording, and encrypted YouTube Live / RTMP streaming.

---

## Key Capabilities

- **Single-Phone & Dual-Phone Workflows**
  - **Phone A (Camera):** Tripod-mounted capture, hardware MediaCodec H.264/AAC encoding via RootEncoder, OpenGL ES real-time scoreboard burn-in, and clean framing mode (`KADR`).
  - **Phone B (Scorer / Remote Control):** Tactile match scoreboard, live low-res camera preview, remote `LIVE` / `REC` triggers, and LAN/Hotspot P2P sync via WebSocket + QR pairing.
  - **Statistician Mode:** 2D tactical court view with homography calibration and Picture-in-Picture (PiP) video review.
- **Multi-Sport Scoreboarding:** Indoor Volleyball, Beach Volleyball, Basketball, Football / Futsal, and Generic Sport — with 5 customizable scoreboard themes (*Scoreboard Studio*).
- **Live Streaming & Local Recording:**
  - Native **YouTube Live** integration using **OAuth 2.0 + PKCE (RFC 8252)** via Chrome Custom Tabs (zero `client_secret` in Git/APK) and encrypted **RTMPS**.
  - Support for **Meta / Facebook Live (RTMPS)** and **Custom RTMP/RTMPS** servers.
  - Broadcast presets from `720p30` up to `1080p60` plus simultaneous local MP4 program recording.
- **Field-Ready Reliability:** Foreground keep-alive service, wakelock, power/shutdown guard, automatic temp file cleanup, and hardware-backed Android Keystore credential storage.

---

## Quick Start (Developers)

```powershell
# 1. Clone and install dependencies
git clone https://github.com/The-GoGoShawk-Labs/CameraMobile4Sport.git
cd CameraMobile4Sport
flutter pub get

# 2. Configure local YouTube OAuth Client ID (ignored by Git)
Copy-Item config/oauth.example.json config/oauth.local.json
# Edit config/oauth.local.json and set GOOGLE_ANDROID_CLIENT_ID

# 3. Run on a connected Android device
flutter run --dart-define-from-file=config/oauth.local.json
```

> Full environment setup, build commands, and tests: [Developer Getting Started](docs/en/dev/GETTING_STARTED.md).

---

## Documentation Hub

| Audience | Document | Description |
| --- | --- | --- |
| **Users** | [User Guide](docs/en/user/USER_GUIDE.md) | Modes, sports, QR pairing, Scoreboard Studio, live streaming & recording |
| **Users** | [Troubleshooting](docs/en/user/TROUBLESHOOTING.md) | Wi-Fi/Hotspot pairing, YouTube Live activation, audio, battery & thermal tips |
| **Developers** | [Getting Started](docs/en/dev/GETTING_STARTED.md) | Prerequisites, local config, debug/release builds, static analysis & tests |
| **Developers** | [Architecture](docs/en/dev/ARCHITECTURE.md) | Flutter layers, LAN WebSocket P2P, Kotlin/RootEncoder OpenGL ES pipeline |
| **Developers** | [YouTube OAuth Setup](docs/en/dev/YOUTUBE_OAUTH_SETUP.md) | Google Cloud OAuth 2.0 + PKCE (Android) setup with zero secrets in Git |
| **Developers** | [Device Testing Guide](docs/en/dev/DEVICE_TESTING_GUIDE.md) | ADB deployment, E2E test scenarios, screenshots & live log diagnostics |
| **Community** | [Contributing](CONTRIBUTING.md) · [Security](SECURITY.md) | PR workflow, code standards, secret-leak guard & vulnerability reporting |

Browse the full index in [docs/README.md](docs/README.md) ([Polski](docs/pl/README.md)).

---

## Tech Stack

- **App Framework:** Flutter (Dart `^3.10.8`), `provider`, `go_router`, `flutter_appauth`, `flutter_secure_storage`, `mobile_scanner`, `qr_flutter`
- **Native Android Streaming:** Kotlin, [RootEncoder](https://github.com/pedroSG94/RootEncoder) (`2.8.2`), MediaCodec (H.264/AAC), OpenGL ES bitmap overlay renderer, Android Foreground Service
- **Local P2P & Media:** LAN/Hotspot WebSocket signaling, `camera`, `video_player`, `ffmpeg_kit_flutter_new`

---

## License

Licensed under the **Apache License, Version 2.0** — see [LICENSE](LICENSE) for details.
