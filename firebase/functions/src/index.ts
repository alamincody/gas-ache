import { initializeApp } from "firebase-admin/app";
import { FieldValue, getFirestore, Timestamp } from "firebase-admin/firestore";
import { getMessaging, type Message } from "firebase-admin/messaging";
import { setGlobalOptions } from "firebase-functions/v2";
import { HttpsError, onCall, type CallableRequest } from "firebase-functions/v2/https";
import { logger } from "firebase-functions";

import { buildAlertMessages, buildNoticeMessages, type PushMessage } from "./messages";
import { planReport } from "./report";
import { cooldownRemainingSec, hourKey, hourStartMs, WINDOW_MS, type ReportInput } from "./status";
import { parseNoticeId, parseNoticeRequest, parseReportRequest, ValidationError } from "./validation";

initializeApp();

/** Mumbai is the closest Google Cloud region to Dhaka. Keep Firestore there too. */
const REGION = "asia-south1";
const DAY_MS = 24 * 60 * 60 * 1000;
const REPORT_RETENTION_MS = 90 * DAY_MS;
const HISTORY_RETENTION_MS = 180 * DAY_MS;
const NOTICE_RETENTION_AFTER_END_MS = 30 * DAY_MS;

setGlobalOptions({ region: REGION, maxInstances: 10, memory: "256MiB", timeoutSeconds: 30 });

/**
 * Every callable requires a valid App Check token (Play Integrity / App Attest)
 * and a signed-in user. Debug builds use App Check debug tokens registered in
 * the Firebase console.
 */
const callableOptions = { enforceAppCheck: true, cors: false } as const;

function requireAuth(request: CallableRequest<unknown>): string {
  const uid = request.auth?.uid;
  if (!uid) throw new HttpsError("unauthenticated", "Sign-in required.");
  return uid;
}

function requireAdmin(request: CallableRequest<unknown>): string {
  const uid = requireAuth(request);
  if (request.auth?.token.admin !== true) throw new HttpsError("permission-denied", "Admins only.");
  return uid;
}

function asInvalidArgument(err: unknown): never {
  if (err instanceof ValidationError) throw new HttpsError("invalid-argument", err.message);
  throw err;
}

async function sendAll(messages: PushMessage[]): Promise<void> {
  const messaging = getMessaging();
  const results = await Promise.allSettled(messages.map((m) => messaging.send(m as Message)));
  results.forEach((r, i) => {
    if (r.status === "rejected") {
      logger.error("Push send failed", { target: messages[i]?.topic ?? messages[i]?.condition, error: String(r.reason) });
    }
  });
}

class CooldownError extends Error {
  constructor(readonly retryAfterSec: number) {
    super("cooldown");
  }
}

/** A person reports gas or power state for one area. */
export const submitReport = onCall(callableOptions, async (request) => {
  const uid = requireAuth(request);
  let input;
  try {
    input = parseReportRequest(request.data);
  } catch (err) {
    asInvalidArgument(err);
  }
  const { areaId, utility, state } = input;

  const db = getFirestore();
  const limitRef = db.doc(`rateLimits/${uid}_${utility}`);
  const statusRef = db.doc(`areaStatus/${areaId}`);

  let plan;
  try {
    plan = await db.runTransaction(async (tx) => {
      const nowMs = Date.now();
      const now = Timestamp.fromMillis(nowMs);

      const limitSnap = await tx.get(limitRef);
      const lastAt = limitSnap.get("lastAt");
      const wait = cooldownRemainingSec(lastAt instanceof Timestamp ? lastAt.toMillis() : null, nowMs);
      if (wait > 0) throw new CooldownError(wait);

      const windowQuery = db
        .collection("reports")
        .where("areaId", "==", areaId)
        .where("utility", "==", utility)
        .where("createdAt", ">=", Timestamp.fromMillis(nowMs - WINDOW_MS));
      const [windowSnap, statusSnap] = await Promise.all([tx.get(windowQuery), tx.get(statusRef)]);

      const windowReports: ReportInput[] = [];
      for (const doc of windowSnap.docs) {
        const createdAt = doc.get("createdAt");
        const reporter = doc.get("uid");
        const st = doc.get("state");
        if (createdAt instanceof Timestamp && typeof reporter === "string" && typeof st === "string") {
          windowReports.push({ uid: reporter, state: st as ReportInput["state"], createdAtMs: createdAt.toMillis() });
        }
      }

      const result = planReport({
        utility,
        uid,
        state,
        nowMs,
        windowReports,
        storedUtilityStatus: statusSnap.get(utility),
      });

      tx.create(db.collection("reports").doc(), {
        areaId,
        utility,
        state,
        uid,
        createdAt: now,
        expireAt: Timestamp.fromMillis(nowMs + REPORT_RETENTION_MS),
      });
      tx.set(limitRef, { lastAt: now, expireAt: Timestamp.fromMillis(nowMs + DAY_MS) });

      const s = result.status;
      tx.set(
        statusRef,
        {
          areaId,
          [utility]: {
            state: s.state,
            confirmations: s.confirmations,
            reporters: s.reporters,
            confirmed: s.confirmed,
            lastReportAt: s.lastReportAtMs === null ? null : Timestamp.fromMillis(s.lastReportAtMs),
            confirmedState: s.confirmedState,
            alertsMs: s.alertsMs,
            updatedAt: now,
          },
        },
        { merge: true },
      );

      tx.set(
        db.doc(`areaHistory/${areaId}_${hourKey(nowMs)}`),
        {
          areaId,
          hourStart: Timestamp.fromMillis(hourStartMs(nowMs)),
          expireAt: Timestamp.fromMillis(nowMs + HISTORY_RETENTION_MS),
          [utility]: { [state]: FieldValue.increment(1) },
        },
        { merge: true },
      );

      return { ...result, nowMs };
    });
  } catch (err) {
    if (err instanceof CooldownError) {
      throw new HttpsError("resource-exhausted", "Please wait before reporting again.", { retryAfterSec: err.retryAfterSec });
    }
    logger.error("submitReport failed", { areaId, utility, error: String(err) });
    throw new HttpsError("internal", "Could not save the report. Please try again.");
  }

  if (plan.event) {
    // Never fail the person's report because a push could not be sent.
    await sendAll(buildAlertMessages(plan.event, areaId, plan.aggregate.confirmations, plan.nowMs)).catch((e) =>
      logger.error("Alert fan-out failed", { error: String(e) }),
    );
  }

  const s = plan.status;
  return {
    state: s.state,
    confirmations: s.confirmations,
    reporters: s.reporters,
    confirmed: s.confirmed,
    lastReportAtMs: s.lastReportAtMs,
  };
});

/** Admin posts a typed-in official notice and notifies followers of its areas. */
export const publishNotice = onCall(callableOptions, async (request) => {
  const uid = requireAdmin(request);
  const nowMs = Date.now();
  let notice;
  try {
    notice = parseNoticeRequest(request.data, nowMs);
  } catch (err) {
    asInvalidArgument(err);
  }

  const ref = getFirestore().collection("notices").doc();
  await ref.create({
    provider: notice.provider,
    utility: notice.utility,
    areaIds: notice.areaIds,
    startsAt: Timestamp.fromMillis(notice.startsAtMs),
    endsAt: Timestamp.fromMillis(notice.endsAtMs),
    summaryBn: notice.summaryBn,
    summaryEn: notice.summaryEn,
    sourceUrl: notice.sourceUrl,
    createdAt: Timestamp.fromMillis(nowMs),
    createdBy: uid,
    expireAt: Timestamp.fromMillis(notice.endsAtMs + NOTICE_RETENTION_AFTER_END_MS),
  });

  await sendAll(buildNoticeMessages(ref.id, notice.provider, notice.areaIds, notice.summaryBn, notice.summaryEn, nowMs)).catch((e) =>
    logger.error("Notice fan-out failed", { error: String(e) }),
  );
  return { id: ref.id };
});

/** Admin removes a notice posted by mistake. */
export const deleteNotice = onCall(callableOptions, async (request) => {
  requireAdmin(request);
  let id: string;
  try {
    id = parseNoticeId(request.data);
  } catch (err) {
    asInvalidArgument(err);
  }
  await getFirestore().doc(`notices/${id}`).delete();
  return { ok: true };
});
