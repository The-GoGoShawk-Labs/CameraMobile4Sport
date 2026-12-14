<p align="right">
  🌐 <strong>Language:</strong> <strong>English</strong> | <a href="../../pl/dev/YOUTUBE_OAUTH_SETUP.md">Polski</a>
</p>

# YouTube Live API Setup (Android OAuth 2.0 + PKCE) — Zero Secrets in Git

This guide describes how to securely configure **VolleyLive** with the **YouTube Live Streaming API (YouTube Data API v3)** using **OAuth 2.0 + PKCE via Chrome Custom Tabs (`flutter_appauth`)**, strictly following RFC 8252.

## Why Is This Setup Secure?

1. **Zero `client_secret` in the app, APK, or GitHub repository** (RFC 8252: *OAuth 2.0 for Native Apps* with enforced **PKCE S256**).
2. **No embedded WebView:** Sign-in runs exclusively in the system browser (**Chrome Custom Tabs**), so the app never sees user passwords and Google lets users pick a **YouTube Brand Account**.
3. **Zero secrets or Client IDs in Git / Android build files:**
   - `android/app/build.gradle.kts` contains only the public package name `com.goshawk.volleylive.volleylive` as `appAuthRedirectScheme`.
   - The public `GOOGLE_ANDROID_CLIENT_ID` is injected at build time from the Git-ignored file `config/oauth.local.json` (`--dart-define-from-file`).
4. **Encrypted storage & transport:**
   - `refresh_token` is encrypted in **Android Keystore** (`SecureStorageService`); `access_token` lives in RAM only.
   - Ephemeral single-use stream keys (`isReusable: false`) are stored only in Android Keystore and wiped automatically when the broadcast finishes (Step 7).
   - Video ingest enforces encrypted **RTMPS (TLS)** with no silent downgrade to `rtmp://`, and `network_security_config.xml` enforces HTTPS for all Google/YouTube domains.
   - Disconnecting an account calls Google's official revocation endpoint `POST https://oauth2.googleapis.com/revoke`.

---

## Step 1: Google Cloud Project & YouTube Data API v3

1. Open [Google Cloud Console](https://console.cloud.google.com/).
2. Create a new project (e.g., `VolleyLive-Android`) or select an existing one.
3. Go to **APIs & Services → Library**, search for **YouTube Data API v3**, and click **Enable**.

---

## Step 2: OAuth Consent Screen (Google Auth Platform)

1. Go to **Google Auth Platform → Branding / Audience** (or **APIs & Services → OAuth consent screen**).
2. Select audience type: **External** (supports personal Gmail accounts and YouTube Brand Accounts).
3. Fill in the app name (`VolleyLive`) and contact emails.
4. Under **Data Access (Scopes)**, add the minimal required scope:
   - `https://www.googleapis.com/auth/youtube.force-ssl`
5. Under **Audience → Test users**, add Gmail accounts that will test broadcast creation (up to 100 accounts in *Testing* mode; *OAuth App Verification* is required before Google Play release).
6. Make sure Live Streaming is enabled on the target YouTube channel (YouTube Studio → Go Live; first-time activation takes 24 hours).

---

## Step 3: Get Your Android Signing Certificate SHA-1

### Debug key (local testing)
```powershell
keytool -list -v -keystore "$env:USERPROFILE\.android\debug.keystore" -alias androiddebugkey -storepass android -keypass android
```
Copy the `SHA1:` value.

### Release key (production / Google Play)
```powershell
keytool -list -v -keystore path\to\release.jks -alias your_alias
```

---

## Step 4: Create an Android OAuth 2.0 Client ID (Only Client Needed!)

1. Go to **APIs & Services → Credentials → Create Credentials → OAuth client ID**.
2. Configure:
   - **Application type:** `Android`
   - **Name:** `VolleyLive Android`
   - **Package name:** `com.goshawk.volleylive.volleylive`
   - **SHA-1 certificate fingerprint:** paste the SHA-1 from Step 3.
3. Open the newly created client, expand **Advanced Settings**, and enable:
   - **Enable custom URI scheme** → click **Save**.
   *(Required for Chrome Custom Tabs redirect back to `com.goshawk.volleylive.volleylive:/oauth2redirect`.)*
4. Copy the **Client ID** (ending in `.apps.googleusercontent.com`).
   - *Note:* Android OAuth clients do **not** have a `client_secret`. Do not create or download `client_secret*.json` files.

---

## Step 5: Local Build Configuration (Ignored by Git)

1. Copy `config/oauth.example.json` to `config/oauth.local.json`:
   ```json
   {
     "GOOGLE_ANDROID_CLIENT_ID": "YOUR-ANDROID-CLIENT-ID.apps.googleusercontent.com"
   }
   ```
2. Run `git status` to verify `config/oauth.local.json` is **not tracked by Git**.
3. Run or build the app:
   ```powershell
   flutter run --dart-define-from-file=config/oauth.local.json
   ```
   or release APK:
   ```powershell
   flutter build apk --release --dart-define-from-file=config/oauth.local.json
   ```

---

## In-App User Flow (7 Steps)

1. Tap **START LIVE** on the camera or scorer screen.
2. Open the **YouTube Live** tab.
3. Tap **Sign in to YouTube (browser)** — sign in via Chrome Custom Tabs and select the target channel (including Brand Accounts).
4. Enter a title, choose privacy, and tap **Create YouTube Broadcast** — the broadcast enters **READY** state with a `youtu.be/...` link.
5. Tap **START** — the phone starts RTMPS streaming and YouTube transitions automatically to `LIVE`.
6. Tap **STOP** — stops video transmission immediately while keeping the YouTube session open (you can tap **RESUME**).
7. Tap **FINISH** and confirm — finalizes the broadcast on YouTube (`complete`), saves it as VOD, and deletes the single-use stream key from Android Keystore.
