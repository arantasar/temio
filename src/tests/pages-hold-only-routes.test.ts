import { readdirSync } from "node:fs";
import { fileURLToPath } from "node:url";
import { describe, expect, it } from "vitest";

// Astro turns every `.ts` file under `src/pages` into a route, so a test file
// left there ships to production as a public URL. Route tests live in
// `src/tests/`, mirroring the path of the route they cover.
const pagesDir = fileURLToPath(new URL("../pages", import.meta.url));

describe("src/pages", () => {
  it("holds no test files", () => {
    const files = readdirSync(pagesDir, { recursive: true, encoding: "utf8" });

    // Guards against an empty listing, which would pass the check below.
    expect(files.length).toBeGreaterThan(0);
    expect(files.filter((file) => /\.(test|spec)\.[cm]?[jt]sx?$/.test(file))).toEqual([]);
  });
});
