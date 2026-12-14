<p align="right">
  🌐 <strong>Język:</strong> <a href="../../en/dev/DEVICE_TESTING_GUIDE.md">English</a> | <strong>Polski</strong>
</p>

# Instrukcja testowania na urządzeniach fizycznych (Device Testing Guide)

**Projekt:** VolleyLive (`CameraMobile4Sport`)  
**ID pakietu Android:** `com.goshawk.volleylive.volleylive`  
**Wymagany Android:** API 24+ (Android 7.0+)

---

## 1. Wymagania wstępne i konfiguracja smartfonów

Przed testami na dwóch fizycznych telefonach (Phone A — Kamera oraz Phone B — Pulpit sędziego) włącz opcje programisty i debugowanie USB na obu urządzeniach:

1. **Włączenie Opcji programisty:**
   - **Ustawienia → Informacje o telefonie → Informacje o oprogramowaniu** → dotknij **Numer kompilacji** 7 razy.
2. **Aktywacja Debugowania USB:**
   - **Ustawienia → System / Dodatkowe ustawienia → Opcje programisty**.
   - Włącz **Debugowanie USB** (*USB Debugging*).
   - *(Na urządzeniach Realme / Oppo / Xiaomi dodatkowo:)* włącz **Instaluj przez USB** oraz **Debugowanie USB (Ustawienia zabezpieczeń)**.
3. **Autoryzacja komputera:**
   - Podłącz telefon kablem USB i zatwierdź okno *„Zawsze zezwalaj z tego komputera”*.

---

## 2. Identyfikacja urządzeń (ADB / Flutter)

Na systemie Windows narzędzie `adb` znajduje się zwykle pod ścieżką:
```powershell
$adb = "$env:LOCALAPPDATA\Android\Sdk\platform-tools\adb.exe"
```

Sprawdź listę podłączonych urządzeń w katalogu głównym repozytorium:
```powershell
flutter devices
# lub bezpośrednio przez ADB:
& $adb devices -l
```

Zapisz identyfikatory urządzeń jako `<PHONE_A_ID>` oraz `<PHONE_B_ID>` (np. z pierwszej kolumny `adb devices`).

---

## 3. Budowanie i instalacja aplikacji

### Sposób A: Jednorazowa budowa APK i instalacja na obu telefonach (Zalecany)

```powershell
# 1. Zbuduj APK z lokalną konfiguracją OAuth (pominięcie flagi działa dla testów bez YouTube OAuth)
flutter build apk --debug --dart-define-from-file=config/oauth.local.json

# 2. Zainstaluj na Phone A (-r zachowuje dane i ustawienia aplikacji)
& $adb -s <PHONE_A_ID> install -r build\app\outputs\flutter-apk\app-debug.apk

# 3. Zainstaluj na Phone B
& $adb -s <PHONE_B_ID> install -r build\app\outputs\flutter-apk\app-debug.apk
```

### Sposób B: Live Debugging (`flutter run` z Hot Reload)

Otwórz dwa osobne terminale i uruchom:
```powershell
# Terminal 1 (Phone A)
flutter run -d <PHONE_A_ID> --dart-define-from-file=config/oauth.local.json

# Terminal 2 (Phone B)
flutter run -d <PHONE_B_ID> --dart-define-from-file=config/oauth.local.json
```

### Sposób C: Dystrybucja bezprzewodowa (bez kabla USB)

Po zbudowaniu `build\app\outputs\flutter-apk\app-debug.apk` (lub `app-release.apk`) prześlij plik na telefony przez **Quick Share** / dysk w chmurze i zainstaluj bezpośrednio na urządzeniu.

---

## 4. Scenariusze testowe E2E

### Scenariusz 1: Widok kamery (Phone A — `PhoneACameraScreen`)
**Cel:** Weryfikacja ergonomii, braku błędów `RenderFlex overflowed` w pionie/poziomie oraz poprawnego kadrowania.

1. Uruchom aplikację i wybierz tryb **Phone A (Kamera)**.
2. **Orientacja pionowa (Portrait):**
   - Sprawdź górny pasek telemetryczny (`MENU`, `SĘDZIA`, `STATYSTYKI`, `KADR`) oraz wiersz statusu (`REC`, parametry wideo, status sieci, bateria).
   - Kliknij **`KADR`** — wszystkie kontrolki powinny zniknąć, zostawiając czysty podgląd z tablicą wyników; dotknięcie ekranu przywraca kontrolki.
   - Sprawdź dolny pasek: przycisk `START TRANSMISJI / REC`, wskaźnik VU meter oraz przełączniki obiektywów (`0.5x`, `1x`, `2x`).
3. **Orientacja pozioma (Landscape):**
   - Obróć smartfon do poziomu i sprawdź, czy pasek górny nie zachodzi na wycięcie aparatu (punch-hole) ani krawędzie.
   - Zweryfikuj boczne kontrolki (`EV`, zoom, `AF`, `AE`) oraz bezpieczny odstęp tablicy wyników (`ScoreboardOverlay`) od paska telemetrii.

### Scenariusz 2: Pulpit sędziego (Phone B — `PhoneBScorerScreen`)
**Cel:** Weryfikacja sterowania punktacją i przełączania widoku podglądu.

1. Uruchom aplikację na drugim telefonie w trybie **Phone B (Pulpit sędziego)**.
2. Zweryfikuj 2-rzędowy nagłówek (`MENU`, `PODGLĄD / KOKPIT`, narzędzia oraz `START LIVE`, `START REC`, pigułka połączenia `Phone A`).
3. Przetestuj przełącznik **`PODGLĄD / KOKPIT`** oraz responsywność przycisków punktacji dla wybranej dyscypliny.

### Scenariusz 3: Połączenie dwutelefonowe P2P (LAN / Hotspot WebSocket)
**Cel:** Weryfikacja synchronizacji tablicy wyników oraz podglądu low-res między telefonami.

1. Połącz oba telefony z tą samą siecią Wi-Fi lub włącz **Hotspot Wi-Fi** na jednym z nich.
2. Uruchom mecz na Phone B i wyświetl kod parowania QR.
3. Na Phone A zeskanuj kod QR (lub połącz się po adresie IP).
4. Zmień wynik na Phone B → potwierdź natychmiastową aktualizację tablicy na Phone A oraz wyświetlanie opóźnienia `Phone A (XX ms)`.

---

## 5. Narzędzia diagnostyczne ADB

```powershell
# Zrzut ekranu z podłączonego telefonu:
& $adb -s <PHONE_A_ID> exec-out screencap -p > screenshot_phone_a.png

# Logi Fluttera na żywo:
& $adb -s <PHONE_A_ID> logcat -s flutter

# Stan baterii i temperatury:
& $adb -s <PHONE_A_ID> shell dumpsys battery
```

---

## 6. Rozwiązywanie problemów (ADB / Instalacja)

| Problem | Przyczyna | Rozwiązanie |
| --- | --- | --- |
| `adb` nie jest rozpoznawane | Brak `platform-tools` w zmiennej `PATH` | Użyj pełnej ścieżki: `& "$env:LOCALAPPDATA\Android\Sdk\platform-tools\adb.exe"` |
| Status `unauthorized` w `adb devices` | Brak akceptacji klucza RSA na telefonie | Odblokuj telefon i zatwierdź debugowanie USB |
| `INSTALL_FAILED_UPDATE_INCOMPATIBLE` | Konflikt podpisu APK z poprzednią instalacją | Odinstaluj starą wersję: `& $adb -s <DEVICE_ID> uninstall com.goshawk.volleylive.volleylive` |
| Realme / Xiaomi blokuje instalację USB | Zabezpieczenia nakładki systemowej | Włącz **Instaluj przez USB** w Opcjach programisty |
