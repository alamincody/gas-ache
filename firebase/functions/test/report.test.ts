import { describe, expect, it } from "vitest";
import { planReport, readPrevious } from "../src/report";

const MIN = 60_000;
const NOW = Date.UTC(2026, 11, 1, 16, 30);

describe("readPrevious", () => {
  it("survives missing or malformed stored data", () => {
    expect(readPrevious("gas", undefined)).toEqual({ confirmedState: null, lastAlertAtMs: {} });
    expect(readPrevious("gas", "junk")).toEqual({ confirmedState: null, lastAlertAtMs: {} });
    expect(readPrevious("power", { confirmedState: "low", alertsMs: { power_cut: "x", gas_back: 5 } })).toEqual({
      confirmedState: null,
      lastAlertAtMs: { gas_back: 5 },
    });
  });
});

describe("planReport", () => {
  it("fires gas_back when the third person confirms gas is back", () => {
    const plan = planReport({
      utility: "gas",
      uid: "c",
      state: "ache",
      nowMs: NOW,
      windowReports: [
        { uid: "a", state: "ache", createdAtMs: NOW - 2 * MIN },
        { uid: "b", state: "ache", createdAtMs: NOW - 1 * MIN },
      ],
      storedUtilityStatus: { confirmedState: "nai", alertsMs: {} },
    });
    expect(plan.event).toBe("gas_back");
    expect(plan.status).toMatchObject({ state: "ache", confirmed: true, confirmations: 3, confirmedState: "ache" });
    expect(plan.status.alertsMs.gas_back).toBe(NOW);
  });

  it("keeps the last confirmed state while unconfirmed", () => {
    const plan = planReport({
      utility: "gas",
      uid: "z",
      state: "ache",
      nowMs: NOW,
      windowReports: [],
      storedUtilityStatus: { confirmedState: "nai", alertsMs: { gas_back: NOW - 5 * MIN } },
    });
    expect(plan.event).toBeNull();
    expect(plan.status.confirmed).toBe(false);
    expect(plan.status.confirmedState).toBe("nai");
    expect(plan.status.alertsMs.gas_back).toBe(NOW - 5 * MIN);
  });

  it("a repeat report from the same person never adds a confirmation", () => {
    const plan = planReport({
      utility: "gas",
      uid: "a",
      state: "nai",
      nowMs: NOW,
      windowReports: [
        { uid: "a", state: "nai", createdAtMs: NOW - 20 * MIN },
        { uid: "a", state: "nai", createdAtMs: NOW - 11 * MIN },
      ],
      storedUtilityStatus: undefined,
    });
    expect(plan.status.confirmations).toBe(1);
    expect(plan.status.reporters).toBe(1);
  });
});
