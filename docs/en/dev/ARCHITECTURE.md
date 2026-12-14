<p align="right">
  🌐 <strong>Language:</strong> <strong>English</strong> | <a href="../../pl/dev/ARCHITECTURE.md">Polski</a>
</p>

# System Architecture

**VolleyLive (`CameraMobile4Sport`)** combines a clean-layered **Flutter** application with a **native Android (Kotlin)** hardware-accelerated streaming and OpenGL ES scoreboard burn-in engine.

---

## 1. High-Level Dual-Phone Topology

```mermaid
flowchart LR
    subgraph PhoneB["Phone B (Scorer / Remote Control)"]
        UI_B["PhoneBScorerScreen"]
        MatchProv["MatchProvider / MatchEngine"]
        WS_Host["LocalSignalingService (WebSocket Host/Client)"]
    end

    subgraph PhoneA["Phone A (Camera & Broadcast Engine)"]
        UI_A["PhoneACameraScreen"]
        Bridge["NativeStreamBurnerBridge (MethodChannel / EventChannel)"]
        RootEnc["RootEncoderLiveStreamService (Kotlin / MediaCodec)"]
        GL["VolleyballScoreboardBitmapRenderer + LowResPreviewCaptureFilterRender (OpenGL ES)"]
        KeepAlive["BroadcastKeepAliveService (Foreground Service)"]
    end

    YT["YouTube Live / Meta / RTMP (RTMPS TLS)"]
    MP4["Local MP4 Program Recording"]

    UI_B --> MatchProv
    MatchProv <--> WS_Host
    WS_Host <-->|"LAN / Wi-Fi Hotspot (JSON P2PMessage + Low-Res Preview)"| UI_A
    UI_A --> Bridge
    Bridge <--> RootEnc
    RootEnc --> GL
    RootEnc --> KeepAlive
    GL -->|"H.264 + AAC (2s GOP CBR)"| YT
    GL --> MP4
```

---

## 2. Repository & Layer Structure

### Flutter Application (`lib/`)
- **`lib/core/`** — Infrastructure & cross-cutting concerns:
  - `router/app_router.dart`: Declarative routing via `go_router` (`/`, `/camera`, `/camera/pair`, `/scorer`, `/scorer/setup`, `/statistician`).
  - `security/`: `OAuthConfig` (`--dart-define` loader), `SecureStorageService` (Android Keystore), `LogSanitizer`.
  - `services/`: `AppShutdownService`, `PowerGuardService`, `WakelockService`, `VideoStorageService`, `TempFileCleanupService`.
  - `diagnostics/`: `StreamDiagnosticsLogger`.
- **`lib/data/`** — External I/O & transport:
  - `models/p2p_message.dart`: Typed P2P signaling payloads (score updates, remote commands, heartbeats).
  - `services/local_signaling_service.dart`: Local LAN/Hotspot WebSocket server & client with IPv4 interface auto-detection.
  - `services/youtube_auth_service.dart` & `youtube_live_api_service.dart`: RFC 8252 OAuth 2.0 + PKCE (`flutter_appauth`) and YouTube Data API v3 lifecycle (`create`, `bind`, `live`, `complete`).
- **`lib/domain/`** — Pure business models & services:
  - `models/`: `MatchSession` (5 sports), `StreamConfig` & `YouTubeLivePreset` (strict YouTube compliance validator), `CourtHomography`, `ScoreboardBurnInState`, `YouTubeBroadcast`.
  - `services/`: `MatchEngine`, `NativeStreamBurnerBridge`, `StreamingService`, `RecordingService`, `VideoOverlayBurnerService`.
- **`lib/presentation/`** — State & UI:
  - `providers/`: 6 `ChangeNotifier` providers wired in `lib/main.dart` (`P2PConnectionProvider`, `MatchProvider`, `CameraProvider`, `StreamerProvider`, `CourtStatisticianProvider`, `YouTubeBroadcastProvider`).
  - `screens/` & `widgets/`: Mode selector, pairing screens, Phone A camera UI, Phone B scorer UI, Statistician 2D court + PiP, and Scoreboard Studio modals.

### Native Android Streaming Engine (`android/app/src/main/kotlin/com/goshawk/volleylive/`)
- **`volleylive/MainActivity.kt`**: Registers Flutter platform channels bridging Dart ↔ Kotlin.
- **`stream/RootEncoderLiveStreamService.kt`**: Hardware H.264/AAC encoder and RTMPS/RTMP streamer built on **RootEncoder 2.8.2** (with IPv6→IPv4 TCP fallback and TLS SNI preservation).
- **`stream/VolleyballScoreboardBitmapRenderer.kt`**: Renders live scoreboard state into an OpenGL ES overlay bitmap burned directly onto the encoded video frames.
- **`stream/LowResPreviewCaptureFilterRender.kt`**: Captures lightweight preview frames from the GPU pipeline to stream back to Phone B over LAN.
- **`stream/BroadcastKeepAliveService.kt` & `SystemPowerHelper.kt`**: Android Foreground Service and power/thermal helpers keeping broadcasts alive during screen dimming or background transitions.

---

## 3. Video & Scoreboard Burn-In Pipeline

1. Score changes originate either locally (Single-Phone mode) or from Phone B via `LocalSignalingService` (`P2PMessage`).
2. `MatchProvider` updates `MatchSession` and pushes a compact `ScoreboardBurnInState` payload across `NativeStreamBurnerBridge`.
3. `VolleyballScoreboardBitmapRenderer` redraws the scoreboard bitmap and updates the OpenGL ES filter texture inside `RootEncoderLiveStreamService`.
4. Hardware `MediaCodec` encodes the composited frame (H.264 High Profile, CBR, 2.0 s GOP, AAC-LC 128 kbps) simultaneously to:
   - Encrypted **RTMPS** ingest (YouTube Live / Meta / custom RTMP), and/or
   - Local **MP4** program file on device storage.
5. `LowResPreviewCaptureFilterRender` taps a low-resolution frame for Phone B's live monitor.

---

## 4. Security & Privacy Boundaries

- **Zero Secrets in Git/APK:** No `client_secret` exists (Android OAuth client uses PKCE S256). `GOOGLE_ANDROID_CLIENT_ID` is injected at build time from Git-ignored `config/oauth.local.json`.
- **Android Keystore Only:** OAuth refresh tokens and RTMP stream keys are never saved in `SharedPreferences`; legacy plaintext keys are auto-migrated into `SecureStorageService`.
- **Network Security Config:** `android/app/src/main/res/xml/network_security_config.xml` enforces HTTPS for Google/YouTube endpoints while allowing local LAN WebSocket signaling on private networks.
- **Automated Secret Guard:** `test/security_secret_guard_test.dart` enforces secret hygiene in CI/local test runs.
