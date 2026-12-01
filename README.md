# Gas Ache? · গ্যাস আছে?

Live, crowdsourced gas and power status for Dhaka neighbourhoods. Residents tap **On / Low / Off**; when 3 or more neighbours agree, the area's status is confirmed and followers get a "gas is back" push alert.

- **App:** Flutter (Android + iOS), Bangla-first with English, light and dark themes
- **Backend:** Firebase: Firestore (read-only to the app), Cloud Functions (all writes), Cloud Messaging, App Check, Hosting
- **Money:** rewarded AdMob ads for extras, plus sponsor cards shown when an area's gas is out

To publish it, follow **[docs/DEPLOY.md](docs/DEPLOY.md)**. Store texts and form answers are in **[docs/STORE_LISTING.md](docs/STORE_LISTING.md)**.

## How it works

```
 Phone (Flutter app / Android widget)
   │  reads status ─────────────────────────► Firestore: areaStatus, areaHistory, notices, sponsors
   │                                              ▲ (rules: read-only, signed-in, capped queries)
   │  submitReport(area, utility, state) ──► Cloud Function (App Check + anonymous auth)
   │                                              │ validates input, 10-min rate limit,
   │                                              │ recomputes status in a transaction
   │                                              ▼
   │◄──── push alert ◄── FCM topic (bn_gas_back_<area>) ◄── only on a confirmed change
```

Status rule: reports from the last 45 minutes count, newer ones weigh more (1.0 → 0.25), each person counts once, and a state is **confirmed** at 3 distinct people. Alerts are rate-limited to one per area and kind every 30 minutes. Logic lives in `firebase/functions/src/status.ts` and is unit-tested.

## Repository layout

```
app/                 Flutter app
  lib/core/          theme, strings (bn/en), formatting, config
  lib/data/          models, Firestore/Functions/FCM/ads services, pure logic
  lib/state/         Riverpod providers
  lib/ui/            screens
  tool/              platform setup script, native widget sources, icon generator
  test/              unit and widget tests
firebase/
  functions/         Cloud Functions (TypeScript) + tests
  rules-tests/       Firestore security rules tests (emulator)
  firestore.rules, firestore.indexes.json (incl. auto-delete TTL), public/ (privacy policy)
shared/areas.json    the one list of supported areas (app and server)
ci/                  scripts used by GitHub Actions
docs/                deployment guide, store listing, store graphics
codemagic.yaml       iOS build and TestFlight upload
```

## Security model

- The app **cannot write** to the database. Every write is a Cloud Function that requires a signed-in user **and** a valid App Check token, validates every field against a fixed list, and rejects anything unexpected.
- Each person may report once per utility every 10 minutes (enforced in a server transaction). Each person counts once in a status, so one phone can't confirm anything alone.
- Raw reports and rate-limit records are never readable from the app. Public collections allow reads only to signed-in users and cap query sizes, which blocks bulk scraping.
- Admin actions check the `admin` custom claim on the server. The hidden admin screen in the app is only a convenience.
- The app opens only `https`, `mailto` and `tel` links. Notice and sponsor links are re-validated on the phone.
- The widget's background receiver is not exported, so other apps can't trigger reports. Device backups are off.
- No personal data is collected: anonymous auth, no location permission, and the diary stays on the phone. Reports auto-delete after 90 days (Firestore TTL).

## Checks

GitHub Actions runs on every push:

- `firebase/functions`: TypeScript strict build + unit tests (status rules, validation, push messages)
- `firebase/rules-tests`: security rules tests against the Firestore emulator
- `app`: `flutter analyze`, unit and widget tests, release APK (+ AAB when the signing key is set)

Logs of each run are pushed to the `ci-logs-*` branches.
