<p align="right">
  🌐 <strong>Język:</strong> <a href="README.md">English</a> | <strong>Polski</strong>
</p>

# VolleyLive (`CameraMobile4Sport`)

[![Flutter](https://img.shields.io/badge/Flutter-3.x-02569B?logo=flutter&logoColor=white)](https://flutter.dev)
[![Dart SDK](https://img.shields.io/badge/Dart-%5E3.10.8-0175C2?logo=dart&logoColor=white)](https://dart.dev)
[![Android](https://img.shields.io/badge/Android-API%2024%2B-3DDC84?logo=android&logoColor=white)](https://developer.android.com)
[![Licencja](https://img.shields.io/badge/Licencja-Apache%202.0-blue.svg)](LICENSE)

**VolleyLive** to system transmisji sportowych oparty na Flutterze i natywnym Androidzie, który zamienia jeden lub dwa smartfony w mobilne studio realizacyjne z wypalaniem tablicy wyników na GPU w czasie rzeczywistym, obsługą wielu dyscyplin, lokalnym nagrywaniem oraz szyfrowanym streamingiem YouTube Live / RTMP.

---

## Kluczowe możliwości

- **Praca na jednym lub dwóch telefonach**
  - **Phone A (Kamera):** Ujęcie ze statywu, sprzętowe kodowanie MediaCodec H.264/AAC (RootEncoder), wypalanie tablicy wyników w OpenGL ES w czasie rzeczywistym oraz czysty tryb kadrowania (`KADR`).
  - **Phone B (Pulpit sędziego):** Dotykowy panel punktacji, podgląd na żywo z kamery (low-res), zdalne wyzwalanie `LIVE` / `REC` oraz synchronizacja P2P po LAN/Hotspot (WebSocket + parowanie QR).
  - **Tryb Statystyka:** Taktyczny widok boiska 2D z kalibracją homografii oraz podglądem wideo Picture-in-Picture (PiP).
- **Wiele dyscyplin sportowych:** Siatkówka Halowa, Siatkówka Plażowa, Koszykówka, Piłka Nożna / Futsal oraz Sport Ogólny — z 5 stylami tablicy wyników (*Scoreboard Studio*).
- **Transmisja na żywo i nagrywanie lokalne:**
  - Natywna integracja z **YouTube Live** w modelu **OAuth 2.0 + PKCE (RFC 8252)** przez Chrome Custom Tabs (zero `client_secret` w Git i APK) oraz szyfrowany transport **RTMPS**.
  - Obsługa **Meta / Facebook Live (RTMPS)** oraz własnych serwerów **RTMP/RTMPS**.
  - Presety jakości od `720p30` do `1080p60` oraz równoległy zapis programu lokalnie (MP4).
- **Niezawodność na hali i boisku:** Usługa pierwszoplanowa (*Foreground Service*), blokada wygaszania (*wakelock*), bezpieczne zamykanie sesji, automatyczne czyszczenie plików tymczasowych oraz szyfrowany magazyn **Android Keystore**.

---

## Szybki start (dla deweloperów)

```powershell
# 1. Klonowanie repozytorium i instalacja zależności
git clone https://github.com/The-GoGoShawk-Labs/CameraMobile4Sport.git
cd CameraMobile4Sport
flutter pub get

# 2. Lokalna konfiguracja YouTube OAuth Client ID (ignorowana przez Git)
Copy-Item config/oauth.example.json config/oauth.local.json
# Edytuj config/oauth.local.json i wpisz GOOGLE_ANDROID_CLIENT_ID

# 3. Uruchomienie na podłączonym telefonie z Androidem
flutter run --dart-define-from-file=config/oauth.local.json
```

> Pełna konfiguracja środowiska, budowanie paczek APK i testy: [Wprowadzenie dla deweloperów](docs/pl/dev/GETTING_STARTED.md).

---

## Centrum dokumentacji

| Odbiorca | Dokument | Opis |
| --- | --- | --- |
| **Użytkownicy** | [Instrukcja obsługi](docs/pl/user/USER_GUIDE.md) | Tryby pracy, dyscypliny, parowanie QR, Scoreboard Studio, transmisja i nagrywanie |
| **Użytkownicy** | [Rozwiązywanie problemów](docs/pl/user/TROUBLESHOOTING.md) | Parowanie Wi-Fi/Hotspot, aktywacja YouTube Live, audio, bateria i temperatura |
| **Deweloperzy** | [Wprowadzenie (Getting Started)](docs/pl/dev/GETTING_STARTED.md) | Wymagania, konfiguracja lokalna, budowanie debug/release, analiza i testy |
| **Deweloperzy** | [Architektura systemu](docs/pl/dev/ARCHITECTURE.md) | Warstwy Flutter, sygnalizacja LAN WebSocket, potok Kotlin/RootEncoder + OpenGL ES |
| **Deweloperzy** | [Konfiguracja YouTube OAuth](docs/pl/dev/YOUTUBE_OAUTH_SETUP.md) | Konfiguracja Google Cloud OAuth 2.0 + PKCE (Android) bez sekretów w Git |
| **Deweloperzy** | [Testy na urządzeniach fizycznych](docs/pl/dev/DEVICE_TESTING_GUIDE.md) | Wdrażanie przez ADB, scenariusze E2E, zrzuty ekranu i diagnostyka logów |
| **Społeczność** | [Zasady współpracy](docs/pl/CONTRIBUTING.md) · [Bezpieczeństwo](docs/pl/SECURITY.md) | Workflow PR, standardy kodu, strażnik sekretów i zgłaszanie podatności |

Pełny indeks dokumentacji: [docs/pl/README.md](docs/pl/README.md) ([English](docs/README.md)).

---

## Stack technologiczny

- **Aplikacja mobilna:** Flutter (Dart `^3.10.8`), `provider`, `go_router`, `flutter_appauth`, `flutter_secure_storage`, `mobile_scanner`, `qr_flutter`
- **Natywny streaming Android:** Kotlin, [RootEncoder](https://github.com/pedroSG94/RootEncoder) (`2.8.2`), MediaCodec (H.264/AAC), renderer tablicy OpenGL ES, Android Foreground Service
- **Komunikacja P2P i multimedia:** Lokalny WebSocket (LAN/Hotspot), `camera`, `video_player`, `ffmpeg_kit_flutter_new`

---

## Licencja

Projekt udostępniany na licencji **Apache License, Version 2.0** — szczegóły w pliku [LICENSE](LICENSE).
