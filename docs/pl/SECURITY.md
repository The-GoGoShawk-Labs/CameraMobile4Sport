<p align="right">
  🌐 <strong>Język:</strong> <a href="../../SECURITY.md">English</a> | <strong>Polski</strong>
</p>

# Polityka bezpieczeństwa

## Zgłaszanie podatności

Jeśli odkryjesz lukę bezpieczeństwa w **VolleyLive (`CameraMobile4Sport`)**, **nie zakładaj** publicznego zgłoszenia (GitHub Issue).

Zamiast tego:
1. Skorzystaj z funkcji **Private Vulnerability Reporting** na GitHubie (zakładka *Security* → *Report a vulnerability*), jeśli jest aktywna w repozytorium.
2. Jeśli opcja prywatnego zgłoszenia jest niedostępna, skontaktuj się bezpośrednio z opiekunami repozytorium i podaj:
   - Dotknięty komponent/plik oraz wersję lub hash commita.
   - Kroki reprodukcji lub opis dowodu koncepcji (PoC).
   - Potencjalny wpływ oraz ewentualną sugestię poprawki.

Staramy się potwierdzać zgłoszenia możliwie szybko i skoordynować wydanie poprawki przed publicznym ujawnieniem szczegółów.

---

## Wbudowany model bezpieczeństwa

VolleyLive został zaprojektowany w oparciu o zasadę **Zero sekretów w Git i APK**:

- **OAuth 2.0 + PKCE (RFC 8252):** Logowanie do YouTube Live odbywa się wyłącznie w systemowym **Chrome Custom Tabs** (`flutter_appauth`) z wymuszonym PKCE S256 — bez `client_secret` w kodzie aplikacji.
- **Szyfrowany magazyn sprzętowy:** Tokeny `refresh_token` oraz klucze strumienia trafiają wyłącznie do **Android Keystore** przez `SecureStorageService` (`flutter_secure_storage`), nigdy do `SharedPreferences`.
- **Jednorazowe klucze strumienia:** Transmisje tworzone przez aplikację wykorzystują jednorazowe klucze (`isReusable: false`), automatycznie usuwane z Keystore po zakończeniu transmisji.
- **Szyfrowany transport:** Transmisja YouTube Live wymusza **RTMPS (TLS)** bez cichego downgrade'u do `rtmp://`, a `network_security_config.xml` wymusza HTTPS dla domen Google i YouTube.
- **Sanityzacja logów i automatyczny strażnik:** `LogSanitizer` maskuje tokeny i klucze w logach diagnostycznych, a test `test/security_secret_guard_test.dart` sprawdza, czy w śledzonych plikach źródłowych nie ma zakodowanych sekretów.
