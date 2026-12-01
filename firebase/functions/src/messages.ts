/**
 * Builds push messages. Pure: returns plain objects that firebase-admin's
 * messaging.send() accepts, so wording and targeting are unit-testable.
 */
import { areaName } from "./areas";
import type { AlertEvent } from "./status";
import type { Provider } from "./validation";

export type Lang = "bn" | "en";
export const LANGS: readonly Lang[] = ["bn", "en"];

/** Android notification channel created by the app at start-up. */
export const ANDROID_CHANNEL_ID = "gas_alerts";

const ALERT_TTL_MS = 60 * 60 * 1000;
const NOTICE_TTL_MS = 12 * 60 * 60 * 1000;
/** FCM allows at most 5 topics in one condition. */
const MAX_TOPICS_PER_CONDITION = 5;

export type TopicEvent = AlertEvent | "notice";

export function topicName(lang: Lang, event: TopicEvent, areaId: string): string {
  return `${lang}_${event}_${areaId}`;
}

const BN_DIGITS = ["০", "১", "২", "৩", "৪", "৫", "৬", "৭", "৮", "৯"];
export function bnNumber(n: number): string {
  return String(n).replace(/[0-9]/g, (d) => BN_DIGITS[Number(d)] ?? d);
}

export function alertText(event: AlertEvent, lang: Lang, areaId: string, confirmations: number): { title: string; body: string } {
  const area = areaName(areaId, lang);
  if (lang === "bn") {
    const n = bnNumber(confirmations);
    switch (event) {
      case "gas_back":
        return { title: `গ্যাস এসেছে · ${area}`, body: `${n} জন নিশ্চিত করেছেন। এখন রান্না করতে পারেন।` };
      case "gas_gone":
        return { title: `গ্যাস নেই · ${area}`, body: `${n} জন জানিয়েছেন গ্যাস চলে গেছে।` };
      case "power_cut":
        return { title: `বিদ্যুৎ নেই · ${area}`, body: `${n} জন লোডশেডিং জানিয়েছেন।` };
      case "power_back":
        return { title: `বিদ্যুৎ এসেছে · ${area}`, body: `${n} জন নিশ্চিত করেছেন।` };
    }
  }
  const people = confirmations === 1 ? "1 person" : `${confirmations} people`;
  switch (event) {
    case "gas_back":
      return { title: `Gas is back in ${area}`, body: `${people} confirmed. You can cook now.` };
    case "gas_gone":
      return { title: `Gas is out in ${area}`, body: `${people} reported no gas.` };
    case "power_cut":
      return { title: `Power cut in ${area}`, body: `${people} reported load shedding.` };
    case "power_back":
      return { title: `Power is back in ${area}`, body: `${people} confirmed.` };
  }
}

const PROVIDER_NAMES: Record<Provider, Record<Lang, string>> = {
  titas: { bn: "তিতাস", en: "Titas" },
  desco: { bn: "ডেসকো", en: "DESCO" },
  dpdc: { bn: "ডিপিডিসি", en: "DPDC" },
  other: { bn: "সরকারি", en: "Official" },
};

export function providerName(provider: Provider, lang: Lang): string {
  return PROVIDER_NAMES[provider][lang];
}

export interface PushMessage {
  topic?: string;
  condition?: string;
  notification: { title: string; body: string };
  data: Record<string, string>;
  android: {
    priority: "high" | "normal";
    ttl: number;
    notification: { channelId: string; tag: string };
  };
  apns: {
    headers: Record<string, string>;
    payload: { aps: { sound: string; "thread-id": string } };
  };
}

function base(title: string, body: string, data: Record<string, string>, tag: string, ttlMs: number, nowMs: number): Omit<PushMessage, "topic" | "condition"> {
  return {
    notification: { title, body },
    data,
    android: { priority: "high", ttl: ttlMs, notification: { channelId: ANDROID_CHANNEL_ID, tag } },
    apns: {
      headers: { "apns-expiration": String(Math.floor((nowMs + ttlMs) / 1000)), "apns-priority": "10" },
      payload: { aps: { sound: "default", "thread-id": tag } },
    },
  };
}

export function buildAlertMessages(event: AlertEvent, areaId: string, confirmations: number, nowMs: number): PushMessage[] {
  return LANGS.map((lang) => {
    const { title, body } = alertText(event, lang, areaId, confirmations);
    return {
      topic: topicName(lang, event, areaId),
      ...base(title, body, { type: "alert", event, areaId }, `${event}_${areaId}`, ALERT_TTL_MS, nowMs),
    };
  });
}

export function chunk<T>(items: readonly T[], size: number): T[][] {
  const out: T[][] = [];
  for (let i = 0; i < items.length; i += size) out.push(items.slice(i, i + size));
  return out;
}

export function buildNoticeMessages(
  noticeId: string,
  provider: Provider,
  areaIds: readonly string[],
  summaryBn: string,
  summaryEn: string,
  nowMs: number,
): PushMessage[] {
  const messages: PushMessage[] = [];
  for (const lang of LANGS) {
    const body = lang === "en" && summaryEn ? summaryEn : summaryBn;
    for (const group of chunk(areaIds, MAX_TOPICS_PER_CONDITION)) {
      const names = group.map((id) => areaName(id, lang)).join(lang === "bn" ? ", " : ", ");
      const title = lang === "bn" ? `${providerName(provider, lang)} নোটিশ · ${names}` : `${providerName(provider, lang)} notice · ${names}`;
      const condition = group.map((id) => `'${topicName(lang, "notice", id)}' in topics`).join(" || ");
      messages.push({
        condition,
        ...base(title, body, { type: "notice", noticeId }, `notice_${noticeId}`, NOTICE_TTL_MS, nowMs),
      });
    }
  }
  return messages;
}
