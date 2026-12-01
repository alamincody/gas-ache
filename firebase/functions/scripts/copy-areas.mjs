// Copies the single source of truth for the area list into the functions
// source tree, so the deployed bundle is self-contained.
import { copyFileSync, mkdirSync } from "node:fs";
import { dirname, resolve } from "node:path";
import { fileURLToPath } from "node:url";

const here = dirname(fileURLToPath(import.meta.url));
const from = resolve(here, "../../../shared/areas.json");
const to = resolve(here, "../src/generated/areas.json");
mkdirSync(dirname(to), { recursive: true });
copyFileSync(from, to);
