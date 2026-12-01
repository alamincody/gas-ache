/**
 * Strict input validation for callable functions. Anything unexpected is
 * rejected; nothing from the client is written without passing through here.
 */
import { isKnownArea } from "./areas";
import { STATES_BY_UTILITY, type ReportState, type Utility } from "./status";

export class ValidationError extends Error {}

function isPlainObject(v: unknown): v is Record<string, unknown> {
  return typeof v === "object" && v !== null && !Array.isArray(v) && Object.getPrototypeOf(v) === Object.prototype;
}

function onlyKeys(obj: Record<string, unknown>, allowed: readonly string[]): void {
  for (const key of Object.keys(obj)) {
    if (!allowed.includes(key)) throw new ValidationError(`Unexpected field: ${key.slice(0, 40)}`);
  }
}

export interface ReportRequest {
  areaId: string;
  utility: Utility;
  state: ReportState;
}

export function parseReportRequest(data: unknown): ReportRequest {
  if (!isPlainObject(data)) throw new ValidationError("Body must be an object");
  onlyKeys(data, ["areaId", "utility", "state"]);
  const { areaId, utility, state } = data;
  if (!isKnownArea(areaId)) throw new ValidationError("Unknown area");
  if (utility !== "gas" && utility !== "power") throw new ValidationError("Unknown utility");
  if (typeof state !== "string" || !(STATES_BY_UTILITY[utility] as readonly string[]).includes(state)) {
    throw new ValidationError("Invalid state for utility");
  }
  return { areaId, utility, state: state as ReportState };
}

export type Provider = "titas" | "desco" | "dpdc" | "other";
const PROVIDERS: readonly Provider[] = ["titas", "desco", "dpdc", "other"];

export interface NoticeRequest {
  provider: Provider;
  utility: Utility;
  areaIds: string[];
  startsAtMs: number;
  endsAtMs: number;
  summaryBn: string;
  summaryEn: string;
  sourceUrl: string;
}

export const NOTICE_LIMITS = {
  maxAreas: 20,
  maxSummary: 280,
  maxUrl: 500,
  maxDurationMs: 7 * 24 * 60 * 60 * 1000,
  maxPastMs: 2 * 24 * 60 * 60 * 1000,
  maxFutureMs: 30 * 24 * 60 * 60 * 1000,
} as const;

// Control characters other than newline are never allowed in stored text.
const CONTROL_CHARS = /[\u0000-\u0009\u000B-\u001F\u007F‎‏‪-‮⁦-⁩]/;

function cleanText(value: unknown, field: string, { required }: { required: boolean }): string {
  if (value === undefined || value === null || value === "") {
    if (required) throw new ValidationError(`${field} is required`);
    return "";
  }
  if (typeof value !== "string") throw new ValidationError(`${field} must be text`);
  const text = value.normalize("NFC").trim();
  if (required && text.length === 0) throw new ValidationError(`${field} is required`);
  if ([...text].length > NOTICE_LIMITS.maxSummary) throw new ValidationError(`${field} is too long`);
  if (CONTROL_CHARS.test(text)) throw new ValidationError(`${field} contains invalid characters`);
  return text;
}

export function parseHttpsUrl(value: unknown): string {
  if (typeof value !== "string" || value.length === 0 || value.length > NOTICE_LIMITS.maxUrl) {
    throw new ValidationError("sourceUrl must be a URL up to 500 characters");
  }
  let url: URL;
  try {
    url = new URL(value.trim());
  } catch {
    throw new ValidationError("sourceUrl is not a valid URL");
  }
  if (url.protocol !== "https:") throw new ValidationError("sourceUrl must use https");
  if (url.username || url.password) throw new ValidationError("sourceUrl must not contain credentials");
  return url.toString();
}

function parseTime(value: unknown, field: string): number {
  if (typeof value !== "number" || !Number.isSafeInteger(value) || value <= 0) {
    throw new ValidationError(`${field} must be a timestamp in milliseconds`);
  }
  return value;
}

export function parseNoticeRequest(data: unknown, nowMs: number): NoticeRequest {
  if (!isPlainObject(data)) throw new ValidationError("Body must be an object");
  onlyKeys(data, ["provider", "utility", "areaIds", "startsAtMs", "endsAtMs", "summaryBn", "summaryEn", "sourceUrl"]);

  const provider = data.provider;
  if (typeof provider !== "string" || !(PROVIDERS as readonly string[]).includes(provider)) {
    throw new ValidationError("Unknown provider");
  }
  const utility = data.utility;
  if (utility !== "gas" && utility !== "power") throw new ValidationError("Unknown utility");

  const rawAreas = data.areaIds;
  if (!Array.isArray(rawAreas) || rawAreas.length === 0 || rawAreas.length > NOTICE_LIMITS.maxAreas) {
    throw new ValidationError(`areaIds must list 1 to ${NOTICE_LIMITS.maxAreas} areas`);
  }
  const areaIds = [...new Set(rawAreas)];
  if (!areaIds.every(isKnownArea)) throw new ValidationError("Unknown area in areaIds");

  const startsAtMs = parseTime(data.startsAtMs, "startsAtMs");
  const endsAtMs = parseTime(data.endsAtMs, "endsAtMs");
  if (endsAtMs < startsAtMs) throw new ValidationError("endsAtMs must be after startsAtMs");
  if (endsAtMs - startsAtMs > NOTICE_LIMITS.maxDurationMs) throw new ValidationError("Notice is longer than 7 days");
  if (startsAtMs < nowMs - NOTICE_LIMITS.maxPastMs) throw new ValidationError("startsAtMs is too far in the past");
  if (startsAtMs > nowMs + NOTICE_LIMITS.maxFutureMs) throw new ValidationError("startsAtMs is too far in the future");

  return {
    provider: provider as Provider,
    utility,
    areaIds: areaIds as string[],
    startsAtMs,
    endsAtMs,
    summaryBn: cleanText(data.summaryBn, "summaryBn", { required: true }),
    summaryEn: cleanText(data.summaryEn, "summaryEn", { required: false }),
    sourceUrl: parseHttpsUrl(data.sourceUrl),
  };
}

export function parseNoticeId(data: unknown): string {
  if (!isPlainObject(data)) throw new ValidationError("Body must be an object");
  onlyKeys(data, ["id"]);
  const id = data.id;
  if (typeof id !== "string" || !/^[A-Za-z0-9]{1,40}$/.test(id)) throw new ValidationError("Invalid notice id");
  return id;
}
