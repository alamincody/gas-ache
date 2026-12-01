/**
 * Pure status logic. No Firebase imports here so every rule is unit-testable.
 */

export type Utility = "gas" | "power";
export type ReportState = "ache" | "low" | "nai";
export type AlertEvent = "gas_back" | "gas_gone" | "power_cut" | "power_back";

export const UTILITIES: readonly Utility[] = ["gas", "power"];
export const STATES_BY_UTILITY: Readonly<Record<Utility, readonly ReportState[]>> = {
  gas: ["ache", "low", "nai"],
  power: ["ache", "nai"],
};
export const ALERT_EVENTS: readonly AlertEvent[] = ["gas_back", "gas_gone", "power_cut", "power_back"];

const MINUTE = 60 * 1000;
/** Reports older than this are ignored. */
export const WINDOW_MS = 45 * MINUTE;
/** Weight of a report at the very end of the window (a fresh report weighs 1). */
export const MIN_WEIGHT = 0.25;
/** Distinct people needed before a state counts as confirmed. */
export const CONFIRM_THRESHOLD = 3;
/** Minimum gap between two alerts of the same kind for one area. */
export const ALERT_COOLDOWN_MS = 30 * MINUTE;
/** Minimum gap between two reports from one person for one utility. */
export const REPORT_COOLDOWN_MS = 10 * MINUTE;
/** Server clock tolerance when filtering by age. */
const CLOCK_SKEW_MS = MINUTE;

export interface ReportInput {
  uid: string;
  state: ReportState;
  createdAtMs: number;
}

export interface Aggregate {
  /** Winning state, or null when there are no reports in the window. */
  state: ReportState | null;
  /** Distinct people whose latest report matches the winning state. */
  confirmations: number;
  /** Distinct people with a report in the window. */
  reporters: number;
  confirmed: boolean;
  lastReportAtMs: number | null;
}

export function reportWeight(ageMs: number): number {
  const age = Math.max(0, ageMs);
  if (age > WINDOW_MS) return 0;
  return 1 - (1 - MIN_WEIGHT) * (age / WINDOW_MS);
}

export function aggregate(reports: readonly ReportInput[], nowMs: number): Aggregate {
  // Only each person's latest report inside the window counts.
  const latest = new Map<string, ReportInput>();
  for (const r of reports) {
    const age = nowMs - r.createdAtMs;
    if (age < -CLOCK_SKEW_MS || age > WINDOW_MS) continue;
    const prev = latest.get(r.uid);
    if (!prev || r.createdAtMs > prev.createdAtMs) latest.set(r.uid, r);
  }

  if (latest.size === 0) {
    return { state: null, confirmations: 0, reporters: 0, confirmed: false, lastReportAtMs: null };
  }

  const weight = new Map<ReportState, number>();
  const count = new Map<ReportState, number>();
  const newest = new Map<ReportState, number>();
  let lastReportAtMs = -Infinity;

  for (const r of latest.values()) {
    weight.set(r.state, (weight.get(r.state) ?? 0) + reportWeight(nowMs - r.createdAtMs));
    count.set(r.state, (count.get(r.state) ?? 0) + 1);
    newest.set(r.state, Math.max(newest.get(r.state) ?? -Infinity, r.createdAtMs));
    lastReportAtMs = Math.max(lastReportAtMs, r.createdAtMs);
  }

  let winner: ReportState | null = null;
  for (const [state, w] of weight) {
    if (winner === null) {
      winner = state;
      continue;
    }
    const best = weight.get(winner) ?? 0;
    const tie = Math.abs(w - best) < 1e-9;
    // On an exact tie, the state reported most recently wins.
    if (w > best + 1e-9 || (tie && (newest.get(state) ?? 0) > (newest.get(winner) ?? 0))) {
      winner = state;
    }
  }

  const confirmations = winner === null ? 0 : (count.get(winner) ?? 0);
  return {
    state: winner,
    confirmations,
    reporters: latest.size,
    confirmed: confirmations >= CONFIRM_THRESHOLD,
    lastReportAtMs,
  };
}

export interface PreviousStatus {
  /** Last state that reached confirmation, kept even when the current state is unconfirmed. */
  confirmedState: ReportState | null;
  lastAlertAtMs: Partial<Record<AlertEvent, number>>;
}

/** Decides whether a confirmed change of state should notify followers. */
export function decideAlert(
  utility: Utility,
  prev: PreviousStatus,
  next: Aggregate,
  nowMs: number,
): AlertEvent | null {
  if (!next.confirmed || next.state === null) return null;
  const before = prev.confirmedState;
  if (before === null || before === next.state) return null;

  let event: AlertEvent | null = null;
  if (utility === "gas") {
    if (next.state === "ache" && (before === "low" || before === "nai")) event = "gas_back";
    else if (next.state === "nai" && before === "ache") event = "gas_gone";
  } else {
    if (next.state === "nai" && before === "ache") event = "power_cut";
    else if (next.state === "ache" && before === "nai") event = "power_back";
  }
  if (event === null) return null;

  const last = prev.lastAlertAtMs[event];
  if (last !== undefined && nowMs - last < ALERT_COOLDOWN_MS) return null;
  return event;
}

/** Seconds a person must still wait before reporting again, or 0. */
export function cooldownRemainingSec(lastReportAtMs: number | null, nowMs: number): number {
  if (lastReportAtMs === null) return 0;
  const remaining = REPORT_COOLDOWN_MS - (nowMs - lastReportAtMs);
  return remaining > 0 ? Math.ceil(remaining / 1000) : 0;
}

/** UTC hour bucket key, for example "2026120114" for 14:00 UTC on 1 Dec 2026. */
export function hourKey(nowMs: number): string {
  const d = new Date(nowMs);
  const pad = (n: number) => String(n).padStart(2, "0");
  return `${d.getUTCFullYear()}${pad(d.getUTCMonth() + 1)}${pad(d.getUTCDate())}${pad(d.getUTCHours())}`;
}

export function hourStartMs(nowMs: number): number {
  return Math.floor(nowMs / (60 * MINUTE)) * 60 * MINUTE;
}
