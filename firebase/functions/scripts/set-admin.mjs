// Gives (or removes) admin rights for posting official notices.
//
// Usage, from the firebase/functions folder:
//   1. Firebase console → Project settings → Service accounts → Generate new private key.
//      Save it OUTSIDE the repo, e.g. C:\keys\gas-ache-admin.json. Never commit it.
//   2. Windows (PowerShell):  $env:GOOGLE_APPLICATION_CREDENTIALS="C:\keys\gas-ache-admin.json"
//      macOS/Linux:           export GOOGLE_APPLICATION_CREDENTIALS=~/keys/gas-ache-admin.json
//   3. node scripts/set-admin.mjs you@example.com          (grant)
//      node scripts/set-admin.mjs you@example.com --remove (revoke)
//
// The account must already exist: Firebase console → Authentication → Users → Add user.
import { initializeApp, applicationDefault } from "firebase-admin/app";
import { getAuth } from "firebase-admin/auth";

const [email, flag] = process.argv.slice(2);
if (!email || !email.includes("@")) {
  console.error("Usage: node scripts/set-admin.mjs <email> [--remove]");
  process.exit(1);
}

initializeApp({ credential: applicationDefault() });
const auth = getAuth();
const user = await auth.getUserByEmail(email);
const remove = flag === "--remove";
await auth.setCustomUserClaims(user.uid, remove ? {} : { admin: true });
await auth.revokeRefreshTokens(user.uid); // forces a fresh token with the new claim
console.log(`${remove ? "Removed admin from" : "Made admin:"} ${email} (uid ${user.uid})`);
