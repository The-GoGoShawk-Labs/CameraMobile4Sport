<p align="right">
  🌐 <strong>Język:</strong> <a href="../../en/dev/ARCHITECTURE.md">English</a> | <strong>Polski</strong>
</p>

# Architektura systemu

**VolleyLive (`CameraMobile4Sport`)** łączy wielowarstwową aplikację **Flutter** z **natywnym silnikiem Android (Kotlin)** odpowiedzialnym za sprzętowe kodowanie strumienia wideo oraz wypalanie tablicy wyników na GPU w OpenGL ES.

---

## 1. Topologia dwutelefonowa

```mermaid
flowchart LR
    subgraph PhoneB["Phone B (Pulpit sędziego / Sterowanie)"]
        UI_B["PhoneBScorerScreen"]
        MatchProv["MatchProvider / MatchEngine"]
        WS_Host["LocalSignalingService (WebSocket Host/Klient)"]
    end

    subgraph PhoneA["Phone A (Kamera i silnik transmisji)"]
        UI_A["PhoneACameraScreen"]
        Bridge["NativeStreamBurnerBridge (MethodChannel / EventChannel)"]
        RootEnc["RootEncoderLiveStreamService (Kotlin / MediaCodec)"]
        GL["VolleyballScoreboardBitmapRenderer + LowResPreviewCaptureFilterRender (OpenGL ES)"]
        KeepAlive["BroadcastKeepAliveService (Foreground Service)"]
    end

    YT["YouTube Live / Meta / RTMP (RTMPS TLS)"]
    MP4["Lokalny zapis programu MP4"]

    UI_B --> MatchProv
    MatchProv <--> WS_Host
    WS_Host <-->|"LAN / Hotspot Wi-Fi (JSON P2PMessage + Podgląd Low-Res)"| UI_A
    UI_A --> Bridge
    Bridge <--> RootEnc
    RootEnc --> GL
    RootEnc --> KeepAlive
    GL -->|"H.264 + AAC (2s GOP CBR)"| YT
    GL --> MP4
```

---

## 2. Struktura repozytorium i warstw

### Aplikacja Flutter (`lib/`)
- **`lib/core/`** — Infrastruktura i usługi przekrojowe:
  - `router/app_router.dart`: Deklaratywny routing `go_router` (`/`, `/camera`, `/camera/pair`, `/scorer`, `/scorer/setup`, `/statistician`).
  - `security/`: `OAuthConfig` (odczyt `--dart-define`), `SecureStorageService` (Android Keystore), `LogSanitizer`.
  - `services/`: `AppShutdownService`, `PowerGuardService`, `WakelockService`, `VideoStorageService`, `TempFileCleanupService`.
  - `diagnostics/`: `StreamDiagnosticsLogger`.
- **`lib/data/`** — Warstwa transportu i zewnętrznych API:
  - `models/p2p_message.dart`: Typowane komunikaty P2P (aktualizacje wyniku, komendy zdalne, heartbeat).
  - `services/local_signaling_service.dart`: Lokalny serwer i klient WebSocket w LAN/Hotspot z automatycznym wykrywaniem adresu IPv4.
  - `services/youtube_auth_service.dart` oraz `youtube_live_api_service.dart`: OAuth 2.0 + PKCE zgodny z RFC 8252 (`flutter_appauth`) oraz cykl życia transmisji YouTube Data API v3 (`create`, `bind`, `live`, `complete`).
- **`lib/domain/`** — Modele domenowe i logika biznesowa:
  - `models/`: `MatchSession` (5 dyscyplin), `StreamConfig` i `YouTubeLivePreset` (walidator zgodności z YouTube), `CourtHomography`, `ScoreboardBurnInState`, `YouTubeBroadcast`.
  - `services/`: `MatchEngine`, `NativeStreamBurnerBridge`, `StreamingService`, `RecordingService`, `VideoOverlayBurnerService`.
- **`lib/presentation/`** — Zarządzanie stanem i UI:
  - `providers/`: 6 providerów `ChangeNotifier` zarejestrowanych w `lib/main.dart` (`P2PConnectionProvider`, `MatchProvider`, `CameraProvider`, `StreamerProvider`, `CourtStatisticianProvider`, `YouTubeBroadcastProvider`).
  - `screens/` i `widgets/`: Ekran wyboru trybu, parowanie QR, widok kamery Phone A, pulpit sędziego Phone B, tryb Statystyka 2D + PiP oraz modale *Scoreboard Studio*.

### Natywny silnik streamingowy Android (`android/app/src/main/kotlin/com/goshawk/volleylive/`)
- **`volleylive/MainActivity.kt`**: Rejestruje kanały platformowe łączące Dart z Kotlinem.
- **`stream/RootEncoderLiveStreamService.kt`**: Sprzętowy enkoder H.264/AAC i klient RTMPS/RTMP oparty na **RootEncoder 2.8.2** (z fallbackiem IPv6→IPv4 i zachowaniem TLS SNI).
- **`stream/VolleyballScoreboardBitmapRenderer.kt`**: Renderuje aktualny stan tablicy wyników do bitmapy nakładanej na każdą klatkę wideo w OpenGL ES.
- **`stream/LowResPreviewCaptureFilterRender.kt`**: Pobiera lekkie klatki podglądu z potoku GPU do przesłania na ekran Phone B po sieci lokalnej.
- **`stream/BroadcastKeepAliveService.kt` oraz `SystemPowerHelper.kt`**: Usługa pierwszoplanowa (*Foreground Service*) oraz pomocniki zasilania chroniące aktywną transmisję przed ubiciem przez system.

---

## 3. Potok wideo i wypalania tablicy wyników

1. Zmiana wyniku następuje lokalnie (tryb 1-telefonowy) albo przychodzi z Phone B przez `LocalSignalingService` (`P2PMessage`).
2. `MatchProvider` aktualizuje `MatchSession` i przesyła zwięzły obiekt `ScoreboardBurnInState` przez `NativeStreamBurnerBridge`.
3. `VolleyballScoreboardBitmapRenderer` przerysowuje bitmapę tablicy i aktualizuje teksturę filtra OpenGL ES w `RootEncoderLiveStreamService`.
4. Sprzętowy `MediaCodec` koduje złożony obraz (H.264 High Profile, CBR, GOP 2.0 s, AAC-LC 128 kbps) równolegle do:
   - Szyfrowanego strumienia **RTMPS** (YouTube Live / Meta / własny RTMP) oraz/lub
   - Lokalnego pliku programu **MP4**.
5. `LowResPreviewCaptureFilterRender` odgałęzia lekki podgląd na ekran Phone B.

---

## 4. Granice bezpieczeństwa i prywatności

- **Zero sekretów w Git i APK:** Aplikacja nie używa `client_secret` (klient Android OAuth z PKCE S256). `GOOGLE_ANDROID_CLIENT_ID` wstrzykiwany jest w czasie kompilacji z ignorowanego pliku `config/oauth.local.json`.
- **Wyłącznie Android Keystore:** Tokeny odświeżania OAuth i klucze RTMP nigdy nie trafiają do `SharedPreferences` (ewentualne starsze klucze są automatycznie migrowane do `SecureStorageService`).
- **Network Security Config:** `android/app/src/main/res/xml/network_security_config.xml` wymusza HTTPS dla domen Google i YouTube, dopuszczając lokalną sygnalizację WebSocket w sieci prywatnej.
- **Automatyczny strażnik sekretów:** `test/security_secret_guard_test.dart` pilnuje czystości repozytorium podczas uruchamiania testów.
