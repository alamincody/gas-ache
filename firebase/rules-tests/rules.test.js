import { readFileSync } from "node:fs";
import { resolve } from "node:path";
import { afterAll, beforeAll, beforeEach, describe, it } from "vitest";
import { assertFails, assertSucceeds, initializeTestEnvironment } from "@firebase/rules-unit-testing";
import { collection, deleteDoc, doc, getDoc, getDocs, limit, query, setDoc, updateDoc } from "firebase/firestore";

let env;

beforeAll(async () => {
  env = await initializeTestEnvironment({
    projectId: "demo-gas-ache",
    firestore: {
      rules: readFileSync(resolve(import.meta.dirname, "../firestore.rules"), "utf8"),
      host: "127.0.0.1",
      port: 8080,
    },
  });
});

afterAll(async () => {
  await env?.cleanup();
});

beforeEach(async () => {
  await env.clearFirestore();
  await env.withSecurityRulesDisabled(async (ctx) => {
    const db = ctx.firestore();
    await setDoc(doc(db, "areaStatus/mirpur-10"), { areaId: "mirpur-10", gas: { state: "ache" } });
    await setDoc(doc(db, "areaHistory/mirpur-10_2026120116"), { areaId: "mirpur-10" });
    await setDoc(doc(db, "notices/n1"), { summaryBn: "x", areaIds: ["mirpur-10"] });
    await setDoc(doc(db, "sponsors/lpg"), { active: true });
    await setDoc(doc(db, "reports/r1"), { uid: "alice", areaId: "mirpur-10" });
    await setDoc(doc(db, "rateLimits/alice_gas"), { lastAt: 1 });
  });
});

const signedIn = () => env.authenticatedContext("alice").firestore();
const anon = () => env.unauthenticatedContext().firestore();
const admin = () => env.authenticatedContext("boss", { admin: true }).firestore();

describe("public status data", () => {
  for (const path of ["areaStatus/mirpur-10", "areaHistory/mirpur-10_2026120116", "notices/n1", "sponsors/lpg"]) {
    it(`signed-in users can read ${path}`, async () => {
      await assertSucceeds(getDoc(doc(signedIn(), path)));
    });
    it(`signed-out users cannot read ${path}`, async () => {
      await assertFails(getDoc(doc(anon(), path)));
    });
    it(`nobody, not even an admin, can write ${path} from the app`, async () => {
      await assertFails(setDoc(doc(signedIn(), path), { hacked: true }));
      await assertFails(updateDoc(doc(admin(), path), { hacked: true }));
      await assertFails(deleteDoc(doc(admin(), path)));
    });
  }
});

describe("list queries are capped", () => {
  it("allows listing area status with a limit of 100", async () => {
    await assertSucceeds(getDocs(query(collection(signedIn(), "areaStatus"), limit(100))));
  });
  it("blocks listing without a limit or above the cap", async () => {
    await assertFails(getDocs(collection(signedIn(), "areaStatus")));
    await assertFails(getDocs(query(collection(signedIn(), "areaStatus"), limit(101))));
    await assertFails(getDocs(query(collection(signedIn(), "notices"), limit(51))));
    await assertFails(getDocs(query(collection(signedIn(), "areaHistory"), limit(49))));
  });
});

describe("private data", () => {
  for (const path of ["reports/r1", "rateLimits/alice_gas", "users/alice", "anything/else"]) {
    it(`${path} is not readable or writable from the app`, async () => {
      await assertFails(getDoc(doc(signedIn(), path)));
      await assertFails(getDoc(doc(admin(), path)));
      await assertFails(setDoc(doc(signedIn(), path), { uid: "alice" }));
    });
  }
  it("raw reports cannot be listed", async () => {
    await assertFails(getDocs(query(collection(signedIn(), "reports"), limit(1))));
  });
});
