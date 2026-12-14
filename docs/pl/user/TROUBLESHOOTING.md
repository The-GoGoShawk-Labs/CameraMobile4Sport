<p align="right">
  🌐 <strong>Język:</strong> <a href="../../en/user/TROUBLESHOOTING.md">English</a> | <strong>Polski</strong>
</p>

# Rozwiązywanie problemów (FAQ użytkownika)

Szybkie rozwiązania najczęstszych problemów podczas konfiguracji meczu, parowania dwóch telefonów oraz transmisji na żywo.

---

## 1. Parowanie dwóch telefonów (Phone A ↔ Phone B)

| Objaw | Najczęstsza przyczyna | Rozwiązanie |
| --- | --- | --- |
| Phone A nie może połączyć się po zeskanowaniu QR | Publiczne Wi-Fi na hali ma włączoną **izolację klientów (AP Isolation)**, która blokuje ruch między telefonami | Włącz **Hotspot Wi-Fi** na jednym telefonie, podłącz do niego drugi telefon i sparuj ponownie. |
| Połączenie zrywa się lub ma duże opóźnienie (`> 300 ms`) | Słaby zasięg Wi-Fi lub agresywne oszczędzanie baterii Androida | Użyj dedykowanego Hotspota bez przeszkód po drodze i wyłącz optymalizację baterii dla VolleyLive w ustawieniach systemu. |
| Wyświetla się nieprawidłowy adres IP przy parowaniu | Aktywny VPN na telefonie | Wyłącz VPN przed uruchomieniem hosta WebSocket. |

---

## 2. Transmisja YouTube Live i RTMP

| Objaw | Najczęstsza przyczyna | Rozwiązanie |
| --- | --- | --- |
| Błąd YouTube o braku aktywnych transmisji na żywo | Nowy kanał lub funkcja Live nigdy nie była włączana | Wejdź w **YouTube Studio → Transmisja na żywo** w przeglądarce i aktywuj funkcję (pierwsza aktywacja trwa 24 godziny). |
| Logowanie YouTube nie wraca do aplikacji | Brak obsługi Chrome Custom Tabs | Upewnij się, że przeglądarka Google Chrome jest zainstalowana i włączona w systemie. |
| Transmisja klatkuje, gubi klatki lub rozłącza się | Zbyt wolny upload dla `1080p60` / `6800 kbps` | Zmień preset w **Ustawieniach transmisji** na `1080p30` (`4500 kbps`) lub `720p30` (`2500 kbps`). |
| Ostrzeżenie w YouTube Studio o interwale klatek kluczowych (GOP) | Zmodyfikowane ustawienia własne (Custom) | Wybierz jeden z wbudowanych presetów **YouTube Live** (ścisłe `2.0 s` GOP, H.264 High Profile CBR, AAC 128 kbps). |
| Przerwanie transmisji w trakcie meczu | Chwilowy zanik sieci LTE/5G/Wi-Fi | Kliknij **WZNÓW** w panelu YouTube Live — dopóki nie klikniesz **ZAKOŃCZ**, ten sam link transmisji pozostaje aktywny. |

---

## 3. Obraz, dźwięk i stabilność telefonu

| Objaw | Najczęstsza przyczyna | Rozwiązanie |
| --- | --- | --- |
| Brak dźwięku na transmisji lub nagraniu | Wyciszony mikrofon w aplikacji lub brak uprawnień Androida | Sprawdź ikonę mikrofonu i wskaźnik VU na dolnym pasku Phone A oraz uprawnienie **Mikrofon** w ustawieniach Androida. |
| Przegrzewanie się telefonu podczas długiego meczu | Maksymalna jasność + `1080p60` + pełne słońce / ładowanie | Zmniejsz jasność ekranu (użyj trybu `KADR`), osłoń telefon przed słońcem i przełącz na `1080p30` lub `720p60`. |
| Błąd zapisu lokalnego nagrania | Brak wolnej pamięci lub uprawnień do folderu | Zwolnij miejsce na telefonie i wybierz ponownie folder zapisu w ustawieniach. |

---

Diagnostyka ADB i logi techniczne znajdują się w [Instrukcji testowania na urządzeniach fizycznych](../dev/DEVICE_TESTING_GUIDE.md).
