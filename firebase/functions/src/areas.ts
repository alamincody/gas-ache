import areasJson from "./generated/areas.json";

export interface Area {
  id: string;
  nameEn: string;
  nameBn: string;
  zoneId: string;
}

interface AreasFile {
  version: number;
  zones: Array<{
    id: string;
    nameEn: string;
    nameBn: string;
    areas: Array<{ id: string; nameEn: string; nameBn: string }>;
  }>;
}

const file = areasJson as AreasFile;

export const AREAS: ReadonlyMap<string, Area> = new Map(
  file.zones.flatMap((zone) =>
    zone.areas.map((a): [string, Area] => [
      a.id,
      { id: a.id, nameEn: a.nameEn, nameBn: a.nameBn, zoneId: zone.id },
    ]),
  ),
);

export function isKnownArea(areaId: unknown): areaId is string {
  return typeof areaId === "string" && AREAS.has(areaId);
}

export function areaName(areaId: string, lang: "bn" | "en"): string {
  const area = AREAS.get(areaId);
  if (!area) return areaId;
  return lang === "bn" ? area.nameBn : area.nameEn;
}
