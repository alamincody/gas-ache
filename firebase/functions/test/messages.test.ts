import { describe, expect, it } from "vitest";
import { AREAS } from "../src/areas";
import { alertText, bnNumber, buildAlertMessages, buildNoticeMessages, chunk, topicName } from "../src/messages";

const NOW = Date.UTC(2026, 11, 1, 16, 30);
const FCM_TOPIC = /^[a-zA-Z0-9-_.~%]{1,900}$/;

describe("topics", () => {
  it("builds valid FCM topic names for every area", () => {
    for (const id of AREAS.keys()) {
      expect(topicName("bn", "gas_back", id)).toMatch(FCM_TOPIC);
      expect(topicName("en", "notice", id)).toMatch(FCM_TOPIC);
    }
  });
});

describe("bnNumber", () => {
  it("converts digits to Bangla", () => {
    expect(bnNumber(1234567890)).toBe("১২৩৪৫৬৭৮৯০");
  });
});

describe("alertText", () => {
  it("names the area in each language", () => {
    expect(alertText("gas_back", "en", "mirpur-10", 4).title).toBe("Gas is back in Mirpur 10");
    expect(alertText("gas_back", "bn", "mirpur-10", 4).title).toBe("গ্যাস এসেছে · মিরপুর ১০");
    expect(alertText("gas_back", "bn", "mirpur-10", 4).body).toContain("৪ জন");
  });
});

describe("buildAlertMessages", () => {
  it("sends one message per language to the right topics with a 1-hour TTL", () => {
    const msgs = buildAlertMessages("gas_back", "pallabi", 3, NOW);
    expect(msgs.map((m) => m.topic)).toEqual(["bn_gas_back_pallabi", "en_gas_back_pallabi"]);
    for (const m of msgs) {
      expect(m.android.ttl).toBe(3_600_000);
      expect(m.android.notification.channelId).toBe("gas_alerts");
      expect(m.data).toEqual({ type: "alert", event: "gas_back", areaId: "pallabi" });
      expect(Number(m.apns.headers["apns-expiration"])).toBe(Math.floor((NOW + 3_600_000) / 1000));
    }
  });
});

describe("buildNoticeMessages", () => {
  it("groups areas into conditions of at most 5 topics", () => {
    const areas = ["mirpur-1", "mirpur-2", "mirpur-6", "mirpur-10", "mirpur-11", "mirpur-12", "mirpur-14"];
    const msgs = buildNoticeMessages("n1", "titas", areas, "বাংলা", "", NOW);
    expect(msgs).toHaveLength(4); // 2 groups x 2 languages
    for (const m of msgs) {
      const topics = m.condition?.split(" || ") ?? [];
      expect(topics.length).toBeLessThanOrEqual(5);
    }
    // English falls back to the Bangla summary when no English text was given
    expect(msgs.find((m) => m.condition?.includes("en_notice"))?.notification.body).toBe("বাংলা");
  });
});

describe("chunk", () => {
  it("splits evenly and keeps the remainder", () => {
    expect(chunk([1, 2, 3, 4, 5, 6, 7], 3)).toEqual([[1, 2, 3], [4, 5, 6], [7]]);
    expect(chunk([], 3)).toEqual([]);
  });
});
