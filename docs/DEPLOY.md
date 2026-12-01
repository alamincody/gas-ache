# Publishing Gas Ache? — step by step

This guide takes you from this repository to the app being live on Google Play and the App Store. Do the parts in order. Each part says what it costs and roughly how long it takes.

**You do not need a Mac.** The iPhone version is built on Codemagic's Macs. The Android version is built by GitHub Actions. You only need a computer with Python and Node.js for a few one-time commands.

| Account | Cost | Needed for |
| --- | --- | --- |
| Google account + Firebase project | Free tier, but the **Blaze (pay-as-you-go) plan** is required for Cloud Functions; needs a card | Backend |
| Google Play Console | US$25 once | Android |
| Apple Developer Program | US$99 per year | iPhone |
| Google AdMob | Free | Ads |
| Codemagic | Free tier available | Building the iPhone app |
| GitHub | Free (you already have it) | Code + Android builds |

> Words you'll see: **bundle ID / package name** = the app's unique ID, here `com.gasache.app`. **Keystore** = the file that proves updates come from you (keep it safe forever). **Secret** = a hidden value stored in GitHub, never in the code.

---

## Part 1 · Firebase project (about 30 minutes)

1. Go to <https://console.firebase.google.com> → **Add project** → name it `gas-ache` (Firebase adds a suffix; note the final **project ID**).
2. **Upgrade to Blaze**: bottom-left "Spark plan" → Upgrade. Then Google Cloud console → Billing → **Budgets & alerts** → create a budget of, say, US$5 with email alerts. Small apps usually stay inside the free quota.
3. **Firestore**: Build → Firestore Database → Create database → location **asia-south1 (Mumbai)** → start in **production mode**.
4. **Authentication**: Build → Authentication → Get started → Sign-in method → enable **Anonymous** and **Email/Password**.
5. **Register the apps** (Project settings → Your apps):
   - **Android**: package name `com.gasache.app` → download `google-services.json` → put it at `app/android/app/google-services.json`. (Create the folders if they don't exist yet.)
   - **iOS**: bundle ID `com.gasache.app` → download `GoogleService-Info.plist` → put it at `app/ios/Runner/GoogleService-Info.plist`.
6. Generate the app's Firebase settings file (needs Python 3):
   ```
   python scripts/firebase_options_from_files.py
   ```
   This rewrites `app/lib/firebase_options.dart`. These values are **not secret**; access is protected by the security rules, App Check and the server functions. Commit all three files.
7. Edit `firebase/.firebaserc` and replace `YOUR_FIREBASE_PROJECT_ID` with your project ID.

## Part 2 · Deploy the backend (about 15 minutes)

Install [Node.js 22](https://nodejs.org) first. Then, in a terminal at the repo root:

```
npm install -g firebase-tools
firebase login
```

Open `firebase/public/privacy.html` and replace both `SUPPORT_EMAIL` with your real support email.

```
cd firebase/functions
npm ci
cd ..
firebase deploy --only firestore,functions,hosting
```

This uploads the security rules, database indexes, auto-delete (TTL) rules, the three Cloud Functions and the privacy policy page. Your privacy policy is now at `https://<project-id>.web.app/privacy.html`. Index creation can take a few minutes the first time.

## Part 3 · Your admin account (5 minutes)

You need this to post official Titas/DESCO/DPDC notices.

1. Firebase console → Authentication → Users → **Add user** → your email + a strong password.
2. Project settings → Service accounts → **Generate new private key**. Save it **outside** this folder (for example `C:\keys\gas-ache-admin.json`). Never commit it or share it.
3. In a terminal:
   ```
   cd firebase/functions
   # Windows PowerShell:
   $env:GOOGLE_APPLICATION_CREDENTIALS="C:\keys\gas-ache-admin.json"
   # macOS/Linux:
   # export GOOGLE_APPLICATION_CREDENTIALS=~/keys/gas-ache-admin.json
   node scripts/set-admin.mjs you@example.com
   ```
4. In the app: Settings → tap **Version** 7 times → sign in. You'll see "Post an official notice".

## Part 4 · AdMob (15 minutes, optional at first)

Until you do this the app shows Google's **test ads**, which are safe but earn nothing.

1. <https://admob.google.com> → Apps → Add app → Android (not yet published) → name "Gas Ache?". Repeat for iOS.
2. In each app create a **Rewarded** ad unit.
3. GitHub → your repo → Settings → Secrets and variables → Actions → **Variables** tab → add:
   - `ADMOB_APP_ID_ANDROID` = the Android **app ID** (`ca-app-pub-…~…`)
   - `ADMOB_REWARDED_ANDROID` = the Android rewarded **ad unit ID** (`ca-app-pub-…/…`)
   - `SUPPORT_EMAIL` = your support email (shows "Send feedback" and "Advertise here")
4. The iOS values go into Codemagic in Part 7.

## Part 5 · Android signing key (10 minutes, once in your life)

The upload keystore proves future updates come from you. **Back it up** (two places, for example an encrypted USB drive and a password manager). If you lose it, Google can reset it, but it takes days.

Install Java (any JDK 17+), then:

```
keytool -genkey -v -keystore upload-keystore.jks -keyalg RSA -keysize 2048 -validity 10000 -alias upload
```

Convert it to text for GitHub:

- Windows PowerShell: `[Convert]::ToBase64String([IO.File]::ReadAllBytes("upload-keystore.jks")) | Set-Clipboard`
- macOS/Linux: `base64 -i upload-keystore.jks | pbcopy` (or `base64 -w0 upload-keystore.jks`)

GitHub → Settings → Secrets and variables → Actions → **Secrets** tab → add:

| Secret | Value |
| --- | --- |
| `ANDROID_KEYSTORE_B64` | the base64 text |
| `ANDROID_KEYSTORE_PASSWORD` | the keystore password |
| `ANDROID_KEY_ALIAS` | `upload` |
| `ANDROID_KEY_PASSWORD` | the key password |

Push any commit (or Actions → CI → Run workflow). When the run is green, open it and download **android-builds**: it contains `app-release.aab` (for Play) and `app-release.apk` (to install on your own phone).

## Part 6 · Google Play (1 day of work + 14 days of testing)

1. <https://play.google.com/console> → pay the US$25 → verify your identity (can take a few days).
2. **Create app** → name "Gas Ache? – গ্যাস আছে?", default language English or Bangla, App, Free.
3. **Set up your app** (left menu → Dashboard). Answers for every form are in [STORE_LISTING.md](STORE_LISTING.md):
   - Privacy policy URL: `https://<project-id>.web.app/privacy.html`
   - App access: all functionality is available without login.
   - Ads: **Yes, contains ads**.
   - Content rating, Target audience (18+ or 13+, not children), News app: No.
   - Data safety: copy the table from STORE_LISTING.md.
   - Government apps: **not** a government app. Financial features: none.
   - Advertising ID: **Yes**, used for advertising (AdMob).
4. **Store listing**: texts from STORE_LISTING.md; graphics from `docs/store/` (icon 512, feature graphic). Take 4–8 phone screenshots from the APK on your phone.
5. **Closed testing** (new personal accounts must do this): Testing → Closed testing → Create track → upload `app-release.aab` → add **at least 12 testers** (their Gmail addresses) → they must opt in and keep the app for **14 days in a row**. Recruit people from your launch area: they are also your first reporters.
6. **App Check for Android** (do this while testing): Play Console → Test and release → App integrity → copy the **App signing key certificate SHA-256**. Firebase console → Project settings → your Android app → **Add fingerprint** → paste it. Then Firebase → App Check → Apps → Android → **Play Integrity** → Register (link the Google Cloud project when asked).
7. After 14 days: Dashboard → **Apply for production** → answer the questions → when approved, Production → create release → upload the same or a newer `.aab`.

## Part 7 · iPhone / App Store (about 2 hours)

1. Join the Apple Developer Program (US$99/year). As an individual you'll be listed under your own name.
2. <https://developer.apple.com/account> → Certificates, IDs & Profiles:
   - **Identifiers** → + → App IDs → App → bundle ID `com.gasache.app` (Explicit) → tick **Push Notifications** and **App Attest** → Register.
   - **Keys** → + → name "Gas Ache APNs" → tick **Apple Push Notifications service (APNs)** → download the `.p8` (only possible once) and note the **Key ID** and your **Team ID**.
3. Firebase console → Project settings → **Cloud Messaging** → Apple app configuration → upload the `.p8` with Key ID and Team ID.
4. Firebase → App Check → Apps → iOS → **App Attest** → Register.
5. <https://appstoreconnect.apple.com> → My Apps → + New App → iOS, name "Gas Ache?", primary language, bundle ID `com.gasache.app`, SKU `gasache1`.
6. App Store Connect → Users and Access → **Integrations** → App Store Connect API → generate a key with **App Manager** access → download it, note Issuer ID and Key ID.
7. <https://codemagic.io> → sign in with GitHub → add the `gas-ache` repo.
   - Team settings → **Integrations** → Developer Portal → add the API key from step 6 and name it exactly `GasAche ASC key`.
   - Team settings → **Code signing identities** → iOS certificates → **Generate certificate** (Apple Distribution) and fetch the App Store **provisioning profile** for `com.gasache.app`.
   - App settings → **Environment variables** → group `gas_ache`: `SUPPORT_EMAIL`, `ADMOB_REWARDED_IOS` (iOS rewarded ad unit ID), `GAD_APP_ID_IOS` (iOS AdMob app ID).
8. Release: create a git tag and push it:
   ```
   git tag v1.0.0
   git push origin v1.0.0
   ```
   Codemagic builds, tests and uploads to **TestFlight**. Install it on your iPhone via the TestFlight app and check alerts and reporting.
9. App Store Connect → your app → fill in description, keywords, screenshots (STORE_LISTING.md), **App Privacy** (answers in STORE_LISTING.md), age rating → choose the TestFlight build → **Submit for Review**. Review usually takes 1–3 days.

## Part 8 · After launch

- **Post a notice**: Settings → Post an official notice. Type a 2-line Bangla summary, pick areas and times, paste the source link. Followers of those areas get a push.
- **Sponsor cards**: Firestore → create collection `sponsors` → document ID `lpg`, `cooker` or `ips` with fields:
  `active` (boolean true), `titleBn`, `titleEn`, `bodyBn`, `bodyEn` (strings, short), `url` (an `https://` link or `tel:+8801…`), `ctaBn`, `ctaEn` (button text). Set `active` false to hide it. It only shows on an area's screen while gas there is Low or Off.
- **Add or rename areas**: edit `shared/areas.json`, copy it to `app/assets/areas.json`, then redeploy functions (`firebase deploy --only functions`) **before** releasing the app update. Never remove an area ID that people already use; rename it instead.
- **New version**: bump `version:` in `app/pubspec.yaml` (for example `1.0.1+2`; the number after `+` must always go up), push, download the new `.aab` from Actions for Play, and push a new tag (`v1.0.1`) for iOS.
- **Watch costs**: Firebase console → Usage and billing. The budget alert from Part 1 emails you early.
- **Make App Check stricter** once real users are on the store build: Firebase → App Check → APIs → Cloud Firestore → **Enforce**, and the same for **Authentication** if it is listed there. (Cloud Functions already require it.) This blocks scripts that try to read data in bulk or create fake anonymous users.
- **Known limit:** someone determined could reinstall the app on several phones to fake 3 confirmations in their own area. Rate limits, App Check and the 45-minute window make this slow and local. If it happens, watch Firestore → `reports` for one area and consider raising the confirmation threshold in `firebase/functions/src/status.ts` (and `AppConfig.confirmThreshold`).

## Testing a debug build against the real backend

Debug builds use an App Check **debug token** instead of Play Integrity/App Attest. Run the app once from your computer (`flutter run`), copy the debug token it prints in the log, then Firebase → App Check → Apps → ⋮ → **Manage debug tokens** → add it. Without this, debug builds can read status but reports fail with "couldn't verify this app".

## Building on your own computer (optional)

Install Flutter (stable) and, for Android, Android Studio. Then:

```
cd app
flutter create --org com.gasache --project-name gas_ache --platforms android,ios .
python tool/prepare_platforms.py
flutter pub get
dart run flutter_launcher_icons
flutter test
flutter run
```

After CI's first successful run, the `android/` and `ios/` folders are already in the repo, so only `flutter pub get` and `flutter run` are needed.
