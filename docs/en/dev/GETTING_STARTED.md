<p align="right">
  🌐 <strong>Language:</strong> <strong>English</strong> | <a href="../../pl/dev/GETTING_STARTED.md">Polski</a>
</p>

# Developer Getting Started

This guide walks you through setting up a local development environment, building Android APKs, and running tests for **VolleyLive (`CameraMobile4Sport`)**.

---

## 1. Prerequisites

- **Flutter SDK** with **Dart SDK `^3.10.8`** (see [pubspec.yaml](../../../pubspec.yaml))
- **Android SDK** (`minSdk = 24`, Android Studio or CLI tools + `platform-tools` / `adb`)
- **JDK 17** (required by [android/app/build.gradle.kts](../../../android/app/build.gradle.kts))
- **Git**

Verify your setup:

```powershell
flutter doctor -v
```

---

## 2. Clone & Install Dependencies

```powershell
git clone https://github.com/The-GoGoShawk-Labs/CameraMobile4Sport.git
cd CameraMobile4Sport
flutter pub get
```

---

## 3. Local OAuth Configuration (Zero Secrets in Git)

VolleyLive reads the public Android OAuth Client ID at compile time via `--dart-define-from-file` from a Git-ignored local file:

```powershell
Copy-Item config/oauth.example.json config/oauth.local.json
```

Edit `config/oauth.local.json`:

```json
{
  "GOOGLE_ANDROID_CLIENT_ID": "YOUR-ANDROID-CLIENT-ID.apps.googleusercontent.com"
}
```

- For full Google Cloud Console & SHA-1 setup, follow [YouTube OAuth Setup](YOUTUBE_OAUTH_SETUP.md).
- You can still build and test offline/RTMP/P2P features with an empty `GOOGLE_ANDROID_CLIENT_ID`, though YouTube OAuth sign-in requires a valid Android Client ID.

---

## 4. Running & Building

### Run on a connected Android device (Debug)
```powershell
flutter run --dart-define-from-file=config/oauth.local.json
```

### Build APK (Debug / Release)
```powershell
# Debug APK
flutter build apk --debug --dart-define-from-file=config/oauth.local.json

# Release APK
flutter build apk --release --dart-define-from-file=config/oauth.local.json
```

Output path:
- `build/app/outputs/flutter-apk/app-debug.apk`
- `build/app/outputs/flutter-apk/app-release.apk`

> For multi-phone ADB deployment and E2E test scenarios, see [Device Testing Guide](DEVICE_TESTING_GUIDE.md).

---

## 5. Static Analysis, Formatting & Tests

Run these checks before opening any Pull Request:

```powershell
# Static analysis
dart analyze

# Code formatting check
dart format --output=none --set-exit-if-changed lib test

# Full unit & widget test suite
flutter test
```

### Security Secret-Leak Guard
The test suite includes [test/security_secret_guard_test.dart](../../../test/security_secret_guard_test.dart), which scans `lib/`, `android/app/src/`, and `config/` for accidental leaks of OAuth secrets, API keys, or YouTube stream keys:

```powershell
flutter test test/security_secret_guard_test.dart
```

---

## Next Steps

- Understand the codebase & native streaming pipeline: [System Architecture](ARCHITECTURE.md)
- Deploy to physical phones: [Device Testing Guide](DEVICE_TESTING_GUIDE.md)
- Review contribution rules: [Contributing Guide](../../../CONTRIBUTING.md)
