<p align="right">
  🌐 <strong>Language:</strong> <strong>English</strong> | <a href="docs/pl/CONTRIBUTING.md">Polski</a>
</p>

# Contributing to VolleyLive (`CameraMobile4Sport`)

Thank you for your interest in contributing to **VolleyLive**! This guide covers our workflow, coding standards, and security rules.

---

## Development Workflow

1. **Fork & Branch:** Fork the repository and create a descriptive feature or bugfix branch from `main` (e.g., `feat/basketball-shot-clock`, `fix/rtmps-reconnect`).
2. **Setup Environment:** Follow [docs/en/dev/GETTING_STARTED.md](docs/en/dev/GETTING_STARTED.md) to configure Flutter, Android SDK, and `config/oauth.local.json`.
3. **Keep Changes Focused:** One logical feature or fix per Pull Request. Update or add unit/widget tests alongside your changes.
4. **Verify Before Opening a PR:**
   - Run static analysis: `dart analyze` (must pass with zero errors).
   - Format Dart code: `dart format .`
   - Run the test suite: `flutter test` (including `test/security_secret_guard_test.dart`).
5. **Open a Pull Request:** Fill out the PR template clearly, describing what changed, why, and how it was tested (including physical device tests if camera/streaming code was touched).

---

## Coding Standards

- Follow `flutter_lints` configured in [analysis_options.yaml](analysis_options.yaml).
- Respect the clean layered architecture (`lib/core`, `lib/data`, `lib/domain`, `lib/presentation`) described in [docs/en/dev/ARCHITECTURE.md](docs/en/dev/ARCHITECTURE.md).
- For native Android streaming changes (`android/app/src/main/kotlin/com/goshawk/volleylive/`), keep platform channel contracts synchronized with `lib/domain/services/native_stream_burner_bridge.dart`.
- Keep documentation bilingual (English + Polish) when adding user-facing features or setup steps.

---

## Zero-Secrets Policy (Mandatory)

**Never commit secrets, credentials, or personal device identifiers to Git:**

- Do not commit `config/oauth.local.json`, `.env`, `*.keystore`, `*.jks`, `google-services.json`, or `client_secret*.json`.
- Never hardcode YouTube stream keys, Google API keys, OAuth tokens, or `client_secret` values in source code, tests, or documentation.
- Always sanitize sensitive values in logs via `LogSanitizer`.
- The automated test `test/security_secret_guard_test.dart` scans `lib/`, `android/app/src/`, and `config/` and **must pass** before merging.

---

## Commit Message Style

We recommend concise, descriptive commit messages (Conventional Commits style):

- `feat: add 2D court zone filter to statistician screen`
- `fix: prevent RTMPS reconnect loop on airplane mode`
- `docs: add bilingual troubleshooting guide`
- `test: cover P2P watchdog reconnect timeout`
