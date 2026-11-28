import { defineConfig } from "kysely-ctl";
import { promises as fs } from "node:fs";
import path from "node:path";
import { pathToFileURL } from "node:url";

try {
  process.loadEnvFile();
} catch {}

const { db } = await import("./db.js");

const seedDir = path.join(import.meta.dirname, "seeds");

export default defineConfig({
  kysely: db,
  migrations: { allowJS: true },
  seeds: {
    allowJS: true,
    provider: {
      async getSeeds() {
        const seeds = {};
        for (const file of (await fs.readdir(seedDir)).sort()) {
          seeds[file.replace(/\.js$/, "")] = await import(
            pathToFileURL(path.join(seedDir, file)).href
          );
        }
        return seeds;
      },
    },
  },
});