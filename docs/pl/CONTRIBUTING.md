<p align="right">
  🌐 <strong>Język:</strong> <a href="../../CONTRIBUTING.md">English</a> | <strong>Polski</strong>
</p>

# Zasady współpracy z projektem VolleyLive (`CameraMobile4Sport`)

Dziękujemy za zainteresowanie rozwojem **VolleyLive**! Poniżej znajdziesz zasady pracy z repozytorium, standardy kodu oraz wymagania bezpieczeństwa.

---

## Przepływ pracy (Workflow)

1. **Fork i gałąź:** Utwórz fork repozytorium oraz nową gałąź roboczą od `main` o jasnej nazwie (np. `feat/basketball-shot-clock`, `fix/rtmps-reconnect`).
2. **Konfiguracja środowiska:** Skorzystaj z przewodnika [Wprowadzenie dla deweloperów](dev/GETTING_STARTED.md), aby skonfigurować Flutter, Android SDK i lokalny plik `config/oauth.local.json`.
3. **Skupione zmiany:** Jeden Pull Request powinien dotyczyć jednej logicznej funkcji lub poprawki. Dołącz testy jednostkowe lub widgetowe.
4. **Weryfikacja przed PR:**
   - Uruchom analizę statyczną: `dart analyze` (brak błędów).
   - Sformatuj kod: `dart format .`
   - Uruchom testy: `flutter test` (w tym `test/security_secret_guard_test.dart`).
5. **Otwórz Pull Request:** Wypełnij szablon PR, opisując zakres zmian, powód oraz sposób weryfikacji (w tym testy na fizycznym telefonie przy zmianach w kamerze lub streamingu).

---

## Standardy kodu

- Stosuj się do reguł `flutter_lints` z pliku [analysis_options.yaml](../../analysis_options.yaml).
- Zachowuj podział na warstwy (`lib/core`, `lib/data`, `lib/domain`, `lib/presentation`) opisany w [Architekturze systemu](dev/ARCHITECTURE.md).
- Przy zmianach w natywnym kodzie Android (`android/app/src/main/kotlin/com/goshawk/volleylive/`) utrzymuj spójność kontraktów kanałów z `lib/domain/services/native_stream_burner_bridge.dart`.
- Przy dodawaniu nowych funkcji widocznych dla użytkownika aktualizuj dokumentację w obu językach (PL i EN).

---

## Polityka Zero-Secrets (Obowiązkowa)

**Nigdy nie umieszczaj sekretów, kluczy ani prywatnych identyfikatorów urządzeń w Git:**

- Nie dodawaj do repozytorium `config/oauth.local.json`, `.env`, `*.keystore`, `*.jks`, `google-services.json` ani `client_secret*.json`.
- Nie wpisuj na sztywno kluczy strumienia YouTube, kluczy Google API, tokenów OAuth ani `client_secret` w kodzie, testach lub dokumentacji.
- Zawsze maskuj dane wrażliwe w logach za pomocą `LogSanitizer`.
- Automatyczny test `test/security_secret_guard_test.dart` skanuje `lib/`, `android/app/src/` oraz `config/` i **musi przejść** przed zmergowaniem PR.

---

## Styl commitów

Zalecamy zwięzłe komunikaty w konwencji *Conventional Commits*:

- `feat: add 2D court zone filter to statistician screen`
- `fix: prevent RTMPS reconnect loop on airplane mode`
- `docs: add bilingual troubleshooting guide`
- `test: cover P2P watchdog reconnect timeout`
