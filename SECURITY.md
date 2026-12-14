<p align="right">
  🌐 <strong>Language:</strong> <strong>English</strong> | <a href="docs/pl/SECURITY.md">Polski</a>
</p>

# Security Policy

## Reporting a Vulnerability

If you discover a security vulnerability in **VolleyLive (`CameraMobile4Sport`)**, please **do not** open a public GitHub issue.

Instead:
1. Use GitHub's **Private Vulnerability Reporting** (Security tab → *Report a vulnerability*) if enabled on this repository.
2. If private reporting is unavailable, contact the repository maintainers directly via GitHub and include:
   - Affected component/file and version/commit hash.
   - Steps to reproduce or proof of concept.
   - Potential impact and any suggested mitigation.

We aim to acknowledge reports promptly and coordinate a fix before public disclosure.

---

## Built-in Security Architecture

VolleyLive is designed around a strict **Zero Secrets in Git / APK** model:

- **OAuth 2.0 + PKCE (RFC 8252):** YouTube Live sign-in uses system **Chrome Custom Tabs** (`flutter_appauth`) with enforced PKCE S256 and no `client_secret` embedded in the app.
- **Hardware-Backed Credential Storage:** OAuth `refresh_token` values and stream keys are stored exclusively in **Android Keystore** via `SecureStorageService` (`flutter_secure_storage`) — never in `SharedPreferences` or plaintext files.
- **Ephemeral Stream Keys:** YouTube broadcasts created by the app use single-use stream keys (`isReusable: false`) that are automatically wiped from Keystore when the broadcast ends.
- **Encrypted Transport:** YouTube Live streaming enforces **RTMPS (TLS)** with no silent downgrade to plaintext `rtmp://`, and `network_security_config.xml` restricts Google/YouTube domains to HTTPS.
- **Log Sanitization & Automated Guard:** `LogSanitizer` redacts tokens and stream keys from diagnostic logs, and `test/security_secret_guard_test.dart` verifies that tracked source files contain no hardcoded secrets.
