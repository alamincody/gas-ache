import { describe, expect, it } from "vitest";
import { parseHttpsUrl, parseNoticeId, parseNoticeRequest, parseReportRequest, ValidationError } from "../src/validation";

const NOW = Date.UTC(2026, 11, 1, 6, 0);
const HOUR = 3_600_000;

describe("parseReportRequest", () => {
  it("accepts every valid gas and power state", () => {
    for (const state of ["ache", "low", "nai"]) {
      expect(parseReportRequest({ areaId: "mirpur-10", utility: "gas", state })).toEqual({ areaId: "mirpur-10", utility: "gas", state });
    }
    for (const state of ["ache", "nai"]) {
      expect(parseReportRequest({ areaId: "uttara", utility: "power", state }).state).toBe(state);
    }
  });

  it.each([
    [null],
    ["text"],
    [[1, 2]],
    [{ areaId: "nowhere", utility: "gas", state: "ache" }],
    [{ areaId: "mirpur-10", utility: "water", state: "ache" }],
    [{ areaId: "mirpur-10", utility: "power", state: "low" }],
    [{ areaId: "mirpur-10", utility: "gas", state: "ACHE" }],
    [{ areaId: "mirpur-10", utility: "gas", state: "ache", uid: "spoofed" }],
    [{ areaId: "mirpur-10", utility: "gas" }],
    [{ areaId: "__proto__", utility: "gas", state: "ache" }],
  ])("rejects %j", (input) => {
    expect(() => parseReportRequest(input)).toThrow(ValidationError);
  });
});

function notice(overrides: Record<string, unknown> = {}) {
  return {
    provider: "titas",
    utility: "gas",
    areaIds: ["mirpur-10", "pallabi"],
    startsAtMs: NOW + HOUR,
    endsAtMs: NOW + 9 * HOUR,
    summaryBn: "জরুরি মেরামতের জন্য গ্যাস সরবরাহ বন্ধ থাকবে।",
    summaryEn: "Gas off for emergency repair.",
    sourceUrl: "https://titasgas.org.bd/notice/123",
    ...overrides,
  };
}

describe("parseNoticeRequest", () => {
  it("accepts a well-formed notice and normalises it", () => {
    const res = parseNoticeRequest(notice({ areaIds: ["mirpur-10", "mirpur-10", "pallabi"], summaryBn: "  বন্ধ  " }), NOW);
    expect(res.areaIds).toEqual(["mirpur-10", "pallabi"]);
    expect(res.summaryBn).toBe("বন্ধ");
  });

  it("allows an empty English summary", () => {
    expect(parseNoticeRequest(notice({ summaryEn: "" }), NOW).summaryEn).toBe("");
  });

  it.each([
    ["unknown provider", { provider: "evil" }],
    ["unknown area", { areaIds: ["mirpur-10", "atlantis"] }],
    ["no areas", { areaIds: [] }],
    ["too many areas", { areaIds: Array.from({ length: 21 }, (_, i) => `a${i}`) }],
    ["end before start", { endsAtMs: NOW }],
    ["longer than 7 days", { endsAtMs: NOW + 8 * 24 * HOUR }],
    ["too far in the past", { startsAtMs: NOW - 3 * 24 * HOUR, endsAtMs: NOW }],
    ["too far ahead", { startsAtMs: NOW + 31 * 24 * HOUR, endsAtMs: NOW + 32 * 24 * HOUR }],
    ["non-integer time", { startsAtMs: 1.5 }],
    ["missing Bangla summary", { summaryBn: "   " }],
    ["summary too long", { summaryBn: "ক".repeat(281) }],
    ["control characters", { summaryBn: "hello\u0007" }],
    ["bidi override", { summaryBn: "abc‮def" }],
    ["http url", { sourceUrl: "http://titasgas.org.bd" }],
    ["javascript url", { sourceUrl: "javascript:alert(1)" }],
    ["url with credentials", { sourceUrl: "https://user:pw@example.com" }],
    ["extra field", { createdBy: "someone" }],
  ])("rejects %s", (_name, overrides) => {
    expect(() => parseNoticeRequest(notice(overrides), NOW)).toThrow(ValidationError);
  });
});

describe("parseHttpsUrl", () => {
  it("returns a normalised https URL", () => {
    expect(parseHttpsUrl("https://www.facebook.com/TitasGas/posts/1")).toBe("https://www.facebook.com/TitasGas/posts/1");
  });
  it("rejects very long URLs", () => {
    expect(() => parseHttpsUrl(`https://a.com/${"x".repeat(500)}`)).toThrow(ValidationError);
  });
});

describe("parseNoticeId", () => {
  it("accepts Firestore auto ids", () => {
    expect(parseNoticeId({ id: "AbC123xyz" })).toBe("AbC123xyz");
  });
  it.each([[{ id: "../areaStatus/x" }], [{ id: "" }], [{ id: "a/b" }], [{ id: 5 }], [{}]])("rejects %j", (input) => {
    expect(() => parseNoticeId(input)).toThrow(ValidationError);
  });
});
