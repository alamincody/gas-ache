/**
 * Plans what a single report changes. Pure: index.ts reads Firestore inside a
 * transaction, calls planReport(), and writes exactly what it returns.
 */
import {
  ALERT_EVENTS,
  aggregate,
  decideAlert,
  STATES_BY_UTILITY,
  type Aggregate,
  type AlertEvent,
  type PreviousStatus,
  type ReportInput,
  type ReportState,
  type Utility,
} from "./status";

/** Stored status for one utility, with times in milliseconds. */
export interface UtilityStatus {
  state: ReportState | null;
  confirmations: number;
  reporters: number;
  confirmed: boolean;
  lastReportAtMs: number | null;
  confirmedState: ReportState | null;
  alertsMs: Partial<Record<AlertEvent, number>>;
}

export interface ReportPlan {
  aggregate: Aggregate;
  event: AlertEvent | null;
  status: UtilityStatus;
}

function asState(utility: Utility, v: unknown): ReportState | null {
  return typeof v === "string" && (STATES_BY_UTILITY[utility] as readonly string[]).includes(v) ? (v as ReportState) : null;
}

/** Reads previous status defensively: stored data may be missing or malformed. */
export function readPrevious(utility: Utility, stored: unknown): PreviousStatus {
  const obj = typeof stored === "object" && stored !== null ? (stored as Record<string, unknown>) : {};
  const alertsRaw = typeof obj.alertsMs === "object" && obj.alertsMs !== null ? (obj.alertsMs as Record<string, unknown>) : {};
  const lastAlertAtMs: Partial<Record<AlertEvent, number>> = {};
  for (const event of ALERT_EVENTS) {
    const v = alertsRaw[event];
    if (typeof v === "number" && Number.isFinite(v)) lastAlertAtMs[event] = v;
  }
  return { confirmedState: asState(utility, obj.confirmedState), lastAlertAtMs };
}

export function planReport(params: {
  utility: Utility;
  uid: string;
  state: ReportState;
  nowMs: number;
  windowReports: readonly ReportInput[];
  storedUtilityStatus: unknown;
}): ReportPlan {
  const { utility, uid, state, nowMs, windowReports, storedUtilityStatus } = params;
  const prev = readPrevious(utility, storedUtilityStatus);
  const agg = aggregate([...windowReports, { uid, state, createdAtMs: nowMs }], nowMs);
  const event = decideAlert(utility, prev, agg, nowMs);
  const alertsMs = { ...prev.lastAlertAtMs };
  if (event) alertsMs[event] = nowMs;

  return {
    aggregate: agg,
    event,
    status: {
      state: agg.state,
      confirmations: agg.confirmations,
      reporters: agg.reporters,
      confirmed: agg.confirmed,
      lastReportAtMs: agg.lastReportAtMs,
      confirmedState: agg.confirmed ? agg.state : prev.confirmedState,
      alertsMs,
    },
  };
}
