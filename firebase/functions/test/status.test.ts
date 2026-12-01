import { describe, expect, it } from "vitest";
import {
  aggregate,
  ALERT_COOLDOWN_MS,
  cooldownRemainingSec,
  decideAlert,
  hourKey,
  hourStartMs,
  reportWeight,
  WINDOW_MS,
  type Aggregate,
  type ReportInput,
} from "../src/status";

const MIN = 60_000;
const NOW = Date.UTC(2026, 11, 1, 16, 30); // 22:30 in Dhaka

function r(uid: string, state: ReportInput["state"], minutesAgo: number): ReportInput {
  return { uid, state, createdAtMs: NOW - minutesAgo * MIN };
}

describe("reportWeight", () => {
  it("is 1 for a fresh report and 0.25 at the end of the window", () => {
    expect(reportWeight(0)).toBe(1);
    expect(reportWeight(WINDOW_MS)).toBeCloseTo(0.25);
  });
  it("is 0 outside the window and clamps future reports to 1", () => {
    expect(reportWeight(WINDOW_MS + 1)).toBe(0);
    expect(reportWeight(-5 * MIN)).toBe(1);
  });
});

describe("aggregate", () => {
  it("returns an empty result with no reports", () => {
    expect(aggregate([], NOW)).toEqual({ state: null, confirmations: 0, reporters: 0, confirmed: false, lastReportAtMs: null });
  });

  it("ignores reports older than 45 minutes", () => {
    const res = aggregate([r("a", "nai", 46), r("b", "ache", 5)], NOW);
    expect(res.state).toBe("ache");
    expect(res.reporters).toBe(1);
  });

  it("counts only each person's latest report", () => {
    const res = aggregate([r("a", "nai", 30), r("a", "ache", 2), r("a", "ache", 1)], NOW);
    expect(res.reporters).toBe(1);
    expect(res.confirmations).toBe(1);
    expect(res.state).toBe("ache");
  });

  it("needs 3 distinct people to confirm", () => {
    expect(aggregate([r("a", "nai", 1), r("b", "nai", 2)], NOW).confirmed).toBe(false);
    const res = aggregate([r("a", "nai", 1), r("b", "nai", 2), r("c", "nai", 3)], NOW);
    expect(res.confirmed).toBe(true);
    expect(res.confirmations).toBe(3);
  });

  it("lets two fresh reports outweigh three stale ones", () => {
    // 3 x ~0.27 (44 min old) = 0.8 vs 2 x ~0.98 = 1.97
    const res = aggregate([r("a", "nai", 44), r("b", "nai", 44), r("c", "nai", 44), r("d", "ache", 1), r("e", "ache", 2)], NOW);
    expect(res.state).toBe("ache");
    expect(res.confirmed).toBe(false);
    expect(res.reporters).toBe(5);
  });

  it("breaks exact ties in favour of the most recent state", () => {
    const res = aggregate([r("a", "nai", 10), r("b", "ache", 10)].map((x, i) => ({ ...x, createdAtMs: x.createdAtMs + i })), NOW);
    // both ~equal weight; "ache" is 1 ms newer but weights differ by a hair, so it must still win
    expect(res.state).toBe("ache");
  });

  it("reports the newest report time", () => {
    expect(aggregate([r("a", "low", 20), r("b", "low", 3)], NOW).lastReportAtMs).toBe(NOW - 3 * MIN);
  });

  it("drops reports far in the future (clock skew guard)", () => {
    expect(aggregate([{ uid: "a", state: "ache", createdAtMs: NOW + 5 * MIN }], NOW).reporters).toBe(0);
  });
});

function confirmed(state: Aggregate["state"]): Aggregate {
  return { state, confirmations: 3, reporters: 3, confirmed: true, lastReportAtMs: NOW };
}

describe("decideAlert", () => {
  it("sends gas_back when confirmed gas returns after nai or low", () => {
    expect(decideAlert("gas", { confirmedState: "nai", lastAlertAtMs: {} }, confirmed("ache"), NOW)).toBe("gas_back");
    expect(decideAlert("gas", { confirmedState: "low", lastAlertAtMs: {} }, confirmed("ache"), NOW)).toBe("gas_back");
  });

  it("sends gas_gone only on ache -> nai", () => {
    expect(decideAlert("gas", { confirmedState: "ache", lastAlertAtMs: {} }, confirmed("nai"), NOW)).toBe("gas_gone");
    expect(decideAlert("gas", { confirmedState: "ache", lastAlertAtMs: {} }, confirmed("low"), NOW)).toBeNull();
    expect(decideAlert("gas", { confirmedState: "low", lastAlertAtMs: {} }, confirmed("nai"), NOW)).toBeNull();
  });

  it("handles power cut and power back", () => {
    expect(decideAlert("power", { confirmedState: "ache", lastAlertAtMs: {} }, confirmed("nai"), NOW)).toBe("power_cut");
    expect(decideAlert("power", { confirmedState: "nai", lastAlertAtMs: {} }, confirmed("ache"), NOW)).toBe("power_back");
  });

  it("never alerts without confirmation, without a previous state, or with no change", () => {
    const unconfirmed: Aggregate = { ...confirmed("ache"), confirmed: false, confirmations: 2 };
    expect(decideAlert("gas", { confirmedState: "nai", lastAlertAtMs: {} }, unconfirmed, NOW)).toBeNull();
    expect(decideAlert("gas", { confirmedState: null, lastAlertAtMs: {} }, confirmed("ache"), NOW)).toBeNull();
    expect(decideAlert("gas", { confirmedState: "ache", lastAlertAtMs: {} }, confirmed("ache"), NOW)).toBeNull();
  });

  it("respects the 30-minute cooldown per event", () => {
    const recent = { confirmedState: "nai" as const, lastAlertAtMs: { gas_back: NOW - ALERT_COOLDOWN_MS + MIN } };
    expect(decideAlert("gas", recent, confirmed("ache"), NOW)).toBeNull();
    const old = { confirmedState: "nai" as const, lastAlertAtMs: { gas_back: NOW - ALERT_COOLDOWN_MS } };
    expect(decideAlert("gas", old, confirmed("ache"), NOW)).toBe("gas_back");
  });
});

describe("cooldownRemainingSec", () => {
  it("is 0 with no previous report or after 10 minutes", () => {
    expect(cooldownRemainingSec(null, NOW)).toBe(0);
    expect(cooldownRemainingSec(NOW - 10 * MIN, NOW)).toBe(0);
  });
  it("rounds the remaining wait up to whole seconds", () => {
    expect(cooldownRemainingSec(NOW - 9 * MIN - 59_500, NOW)).toBe(1);
    expect(cooldownRemainingSec(NOW, NOW)).toBe(600);
  });
});

describe("hour buckets", () => {
  it("uses UTC hours", () => {
    expect(hourKey(NOW)).toBe("2026120116");
    expect(hourStartMs(NOW)).toBe(Date.UTC(2026, 11, 1, 16, 0));
  });
});
