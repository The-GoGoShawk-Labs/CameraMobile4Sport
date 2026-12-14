<p align="right">
  🌐 <strong>Język:</strong> <a href="../../en/user/USER_GUIDE.md">English</a> | <strong>Polski</strong>
</p>

# VolleyLive — Instrukcja obsługi użytkownika

Niniejszy przewodnik opisuje krok po kroku przygotowanie i obsługę aplikacji **VolleyLive (`CameraMobile4Sport`)** w dniu meczu — zarówno w konfiguracji z jednym smartfonem, jak i w profesjonalnym układzie dwutelefonowym ze zdalnym sędzią.

---

## 1. Wymagania

- **Smartfon Kamera (Phone A):** Android 7.0+ (API 24+), zalecane min. 4 GB RAM, statyw oraz powerbank na dłuższe turnieje.
- **Smartfon Pulpit sędziego (Phone B — opcjonalnie):** Android 7.0+ (API 24+), podłączony do tej samej sieci Wi-Fi lub Hotspota co Phone A.
- **Prędkość wysyłania internetu (Upload) dla transmisji LIVE:**
  - `720p30` (2500 kbps): min. **4 Mbps** stabilnego uploadu.
  - `1080p30` (4500–6800 kbps): min. **8–10 Mbps** stabilnego uploadu.
  - `1080p60` (8000 kbps): min. **12+ Mbps** stabilnego uploadu.

---

## 2. Tryby pracy aplikacji

Na ekranie startowym (*Wybór trybu*) wybierz scenariusz dopasowany do Twojej realizacji:

| Tryb | Zastosowanie | Opis działania |
| --- | --- | --- |
| **1 telefon (Phone A Kamera + zintegrowany scorer)** | Samodzielne nagrywanie/streaming ze statywu | Nadaje i nagrywa obraz z wypalaną tablicą wyników, pozwalając zmieniać wynik bezpośrednio na tym samym ekranie. |
| **2 telefony: Phone A (Kamera) + Phone B (Pulpit sędziego)** | Czysta realizacja na statywie z osobnym operatorem wyniku | Phone A stoi nieruchomo na statywie; Phone B steruje wynikiem, wyświetla podgląd na żywo (low-res) oraz zdalnie uruchamia `LIVE` / `REC` przez LAN/Hotspot. |
| **Tryb Statystyka** | Trenerzy i analitycy | Taktyczny widok boiska 2D z kalibracją homografii oraz podglądem wideo Picture-in-Picture (PiP). |

---

## 3. Obsługiwane dyscypliny i Scoreboard Studio

VolleyLive posiada wbudowane profile dla 5 dyscyplin:

- **Siatkówka Halowa** — sety, punkty (`+1`), wskaźnik zagrywki, czasy, zmiany.
- **Siatkówka Plażowa** — sety, punkty (`+1`), wskaźnik zagrywki.
- **Koszykówka** — kwarty, przyciski `+1 / +2 / +3`, faule, czasy, zegar meczu.
- **Piłka Nożna / Futsal** — połowy, bramki (`+1`), faule, zegar meczu.
- **Sport Ogólny / Inny** — uniwersalne rundy i punktacja `+1`.

### Personalizacja tablicy (*Scoreboard Studio*)
Dotknij ikony palety (**Scoreboard Studio**) na ekranie startowym lub w ustawieniach, aby ustawić:
- **Nazwy drużyn, 3-literowe skróty** (generowane automatycznie lub własne) oraz **kolory drużyn**.
- **5 stylów graficznych tablicy:** *TV Pro Broadcast*, *Broadcast Pro Compact (3-letter)*, *Cyber Glow Neon*, *Minimalist Clean* oraz *Beach Volley 2v2*.
- **Pozycję kotwiczenia na ekranie:** umieść tablicę w wybranym narożniku, aby nie zasłaniała kluczowej strefy boiska.

---

## 4. Konfiguracja i parowanie dwóch telefonów (Phone A + Phone B)

1. **Połącz oba smartfony w jednej sieci lokalnej:**
   - Najpewniejsze rozwiązanie na hali: włącz **Hotspot Wi-Fi** na jednym z telefonów (lub routerze mobilnym) i połącz z nim drugi telefon.
   - Alternatywnie podłącz oba telefony do tej samej sieci Wi-Fi (upewnij się, że router nie ma włączonej izolacji klientów AP).
2. **Uruchom Phone B (Pulpit sędziego):**
   - Wybierz tryb **Phone B**, uzupełnij dane meczu (dyscyplina, drużyny, kolory) i przejdź do ekranu parowania (kod QR / adres IP).
3. **Dołącz z Phone A (Kamera):**
   - Wybierz tryb **Phone A** i zeskanuj kod QR z ekranu Phone B (lub wpisz adres IP / kod parowania ręcznie).
4. **Sprawdź synchronizację:**
   - Na Phone B powinna pojawić się zielona pigułka połączenia `Phone A (XX ms)`.
   - Dodaj punkt na Phone B — tablica wyników na podglądzie kamery Phone A zaktualizuje się natychmiast.

---

## 5. Sterowanie kamerą i kadrowanie (Phone A)

- **Czysty podgląd (`KADR`):** ukrywa wszystkie przyciski interfejsu, pozostawiając wyłącznie czysty obraz z tablicą wyników. Dotknij dowolnego miejsca ekranu, aby przywrócić kontrolki.
- **Obiektywy i ekspozycja:** z paska bocznego możesz przełączać obiektywy (`0.5x`, `1x`, `2x`), regulować zoom, ekspozycję (`EV`) oraz blokować ostrość (`AF`) i ekspozycję (`AE`).
- **Audio i wskaźnik VU:** kontroluj poziom dźwięku na dolnym pasku i w razie potrzeby wycisz mikrofon jednym dotknięciem bez przerywania transmisji.

---

## 6. Transmisja na żywo i nagrywanie lokalne

### A. YouTube Live (Zalecane — przepływ 7 kroków)
> Uwaga: Na kanale YouTube musi być aktywna funkcja transmisji na żywo (YouTube Studio → Transmisja na żywo; pierwsza aktywacja trwa 24 godziny). Konfiguracja deweloperska OAuth opisana jest w [Konfiguracja YouTube OAuth](../dev/YOUTUBE_OAUTH_SETUP.md).

1. Kliknij **START LIVE** i wybierz zakładkę **YouTube Live**.
2. Kliknij **Zaloguj na YouTube (przeglądarka)** — zaloguj się w Chrome Custom Tabs i wybierz docelowy kanał (obsługiwane są także *Konta Marki / Brand Accounts*).
3. Wpisz tytuł, wybierz prywatność (*Publiczny / Niepubliczny / Prywatny*) i kliknij **Utwórz transmisję na YouTube**. Transmisja przejdzie w stan **GOTOWA DO STARTU** z gotowym linkiem `youtu.be/...`.
4. Kliknij **START** — smartfon rozpocznie szyfrowaną transmisję **RTMPS**, a YouTube automatycznie przełączy status na `LIVE`.
5. Kliknij **STOP**, aby zatrzymać wysyłanie strumienia przy zachowaniu otwartej sesji YouTube (możesz później kliknąć **WZNÓW**).
6. Kliknij **ZAKOŃCZ** i potwierdź — aplikacja sfinalizuje transmisję na YouTube (zapisze ją jako VOD) i usunie jednorazowy klucz strumienia z Android Keystore.

### B. Meta / Facebook Live oraz własny RTMP
- W **Ustawieniach transmisji** wybierz **Meta / Facebook Live (RTMPS)** lub **Generic RTMPS / RTMP**, podaj adres serwera oraz klucz strumienia (przechowywany wyłącznie w Android Keystore) i wybierz preset jakości (`720p30`, `720p60`, `1080p30`, `1080p 6800 Studio`, `1080p60` lub `Custom`).

### C. Lokalne nagrywanie programu
- Włącz opcję **Lokalne nagrywanie programu** i wybierz docelowy folder zapisu.
- Nagrywanie działa zarówno równolegle z transmisją LIVE, jak i całkowicie **offline** — tablica wyników jest na stałe wypalona w zapisanym pliku MP4.

---

## 7. Bezpieczne zamykanie aplikacji

Po zakończeniu meczu zatrzymaj najpierw nagrywanie/transmisję lub naciśnij przycisk *Wstecz* dwukrotnie na ekranie startowym. System **bezpiecznego zamykania** wyświetli ostrzeżenie, jeśli jakaś sesja (nagrywanie, LIVE lub P2P) jest nadal aktywna, chroniąc przed przypadkową utratą pliku meczu.

---

Masz problem podczas meczu? Sprawdź [Rozwiązywanie problemów](TROUBLESHOOTING.md).
