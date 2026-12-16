<p align="right">
  🌐 <strong>Język:</strong> <a href="../../en/dev/GETTING_STARTED.md">English</a> | <strong>Polski</strong>
</p>

# Wprowadzenie dla deweloperów (Getting Started)

Ten przewodnik opisuje konfigurację lokalnego środowiska programistycznego, budowanie paczek APK dla Androida oraz uruchamianie testów projektu **VolleyLive (`CameraMobile4Sport`)**.

---

## 1. Wymagania wstępne

- **Flutter SDK** z **Dart SDK `^3.10.8`** (zobacz [pubspec.yaml](../../../pubspec.yaml))
- **Android SDK** (`minSdk = 24`, Android Studio lub narzędzia CLI + `platform-tools` / `adb`)
- **JDK 17** (wymagane przez [android/app/build.gradle.kts](../../../android/app/build.gradle.kts))
- **Git**

Sprawdzenie środowiska:

```powershell
flutter doctor -v
```

---

## 2. Klonowanie i instalacja zależności

```powershell
git clone https://github.com/The-GoGoShawk-Labs/CameraMobile4Sport.git
cd CameraMobile4Sport
flutter pub get
```

---

## 3. Lokalna konfiguracja OAuth (Zero sekretów w Git)

VolleyLive wczytuje publiczny Android OAuth Client ID w czasie kompilacji przez `--dart-define-from-file` z lokalnego pliku ignorowanego przez Git:

```powershell
Copy-Item config/oauth.example.json config/oauth.local.json
```

Uzupełnij `config/oauth.local.json`:

```json
{
  "GOOGLE_ANDROID_CLIENT_ID": "TWOJ-ANDROID-CLIENT-ID.apps.googleusercontent.com"
}
```

- Pełna instrukcja konfiguracji Google Cloud Console i odcisku SHA-1 znajduje się w [Konfiguracja YouTube OAuth](YOUTUBE_OAUTH_SETUP.md).
- Funkcje offline, lokalnego nagrywania, RTMP i P2P można budować i testować również bez ustawionego `GOOGLE_ANDROID_CLIENT_ID`.

---

## 4. Uruchamianie i budowanie

### Uruchomienie na podłączonym telefonie Android (Debug)
```powershell
flutter run --dart-define-from-file=config/oauth.local.json
```

### Budowanie pliku APK (Debug / Release)
```powershell
# Paczka Debug APK
flutter build apk --debug --dart-define-from-file=config/oauth.local.json

# Paczka Release APK
flutter build apk --release --dart-define-from-file=config/oauth.local.json
```

Pliki wyjściowe:
- `build/app/outputs/flutter-apk/app-debug.apk`
- `build/app/outputs/flutter-apk/app-release.apk`

> Instrukcja instalacji na wielu smartfonach przez ADB i scenariusze E2E: [Instrukcja testowania na urządzeniach fizycznych](DEVICE_TESTING_GUIDE.md).

---

## 5. Analiza statyczna, formatowanie i testy

Uruchom poniższe polecenia przed każdym Pull Requestem:

```powershell
# Analiza statyczna
dart analyze

# Weryfikacja formatowania kodu
dart format --output=none --set-exit-if-changed lib test

# Pełny zestaw testów jednostkowych i widgetowych
flutter test
```

### Automatyczny strażnik wycieku sekretów
Zestaw testów zawiera [test/security_secret_guard_test.dart](../../../test/security_secret_guard_test.dart), który skanuje `lib/`, `android/app/src/` oraz `config/` pod kątem przypadkowego dodania sekretów OAuth, kluczy API lub kluczy strumienia YouTube:

```powershell
flutter test test/security_secret_guard_test.dart
```

---

## Kolejne kroki

- Poznaj budowę aplikacji i natywnego potoku wideo: [Architektura systemu](ARCHITECTURE.md)
- Przetestuj na fizycznych telefonach: [Instrukcja testowania na urządzeniach fizycznych](DEVICE_TESTING_GUIDE.md)
- Zapoznaj się z zasadami PR: [Zasady współpracy](../CONTRIBUTING.md)
